# animaciones.gd
# Animador reutilizable de "Damas RPG" (Godot 4.3, sin class_name).
#
# Representa con sprites reales de Tiny Tileset las animaciones de
# combate: intro del hechizo x12 / x20, captura, coronacion y derrota.
# La animacion NUNCA bloquea la logica: el motor sigue siendo la
# fuente de verdad y la animacion solo representa lo que el motor ya
# decidio. Cuando termina (o se salta), se llama al Callable recibido
# y se emite la senal correspondiente; quien llama refresca entonces
# las piezas reales desde el estado del motor.
#
# Uso (ver INTEGRACION.md):
#   var animador = preload("res://scripts/animaciones.gd").new()
#   add_child(animador)
#   animador.animar_intro_x12(self, geometria, Callable(self, "_al_terminar_intro"))
#
# Todo con filtro nearest-neighbour y escalado entero (2x/3x segun la
# celda), Tween de Godot y AnimatedSprite2D con SpriteFrames
# construidos por codigo desde las tiras. Sin video, sin audio.
extends Node2D

const Idioma = preload("res://scripts/idioma.gd")

signal intro_terminada
signal captura_terminada
signal coronacion_terminada
signal derrota_terminada
signal animacion_saltada

# --- Rutas de los assets (res://assets/, mismas que en el proyecto) ---
const RUTA_IDLE_CABALLERO := "res://assets/knight_idle_down.png"
const RUTA_IDLE_PICARO := "res://assets/rogue_idle_down.png"
const RUTA_ESPECIAL_CABALLERO := "res://assets/knight_special_down.png"
const RUTA_ESPECIAL_PICARO := "res://assets/rogue_special_down.png"
const RUTA_PERGAMINO := "res://assets/scroll_common_use.png"
const RUTA_CHISPA := "res://assets/fx_status_heal_start.png"

# --- Colores ---
const COLOR_REY := Color(1.0, 0.84, 0.25)
const COLOR_CHISPA_DORADA := Color(1.0, 0.84, 0.25)
const COLOR_CIRCULO_ARCANO := Color(0.55, 0.75, 1.0, 0.9)
const COLOR_CIRCULO_DORADO := Color(1.0, 0.84, 0.25, 0.95)
const COLOR_CIRCULO_HIELO := Color(0.65, 0.9, 1.0, 0.9)
const COLOR_TEXTO := Color(1.0, 0.85, 0.3)
const COLOR_TEXTO_BORDE := Color(0.1, 0.07, 0.03)

# --- Tiempos de la intro (segundos, segun investigacion-animacion-x12.md) ---
const T_POSE := 0.6          # Pose especial + pergamino desenrollandose.
const T_CARGA := 0.6         # Circulo magico cargando bajo los pies.
const T_DESTELLO := 0.18     # Destello blanco.
const T_ESCALON := 0.09      # Tiempo entre la aparicion de cada copia.
const T_VUELO := 0.35        # Vuelo con arco de cada copia.
const T_DESLIZAMIENTO := 0.4 # Deslizamiento final a las casillas iniciales.
const T_TEXTO := 1.2         # Duracion del texto flotante ("¡×12!").

# --- Tiempos de captura / coronacion / derrota (v0.2.2) ---
# Captura lenta y con peso: ~1 s por golpe (embestida 0,20 +
# pose ~0,44 caballero / ~0,39 picaro + impacto 0,12 + caida 0,30).
const T_EMBESTIDA := 0.20    # Avance del atacante hacia el enemigo.
const T_POSE_VELOCIDAD := 1.5 # La pose especial se reproduce a 1,5x (tira a 12 fps).
const T_IMPACTO := 0.12      # Flash + temblor del enemigo al recibir el golpe.
const T_CAIDA := 0.30        # Caida y desvanecimiento.
const T_CORONACION := 1.0    # Coronacion normal (circulo + destello + pop).
const T_CORONACION_RAPIDA := 0.6 # Coronacion rusa en mitad de salto (antes 0,35: no se veia).
const T_DERROTA_ESCALON := 0.12   # Tiempo entre desvanecimientos.

# --- Estado interno ---
var _activa := false
var _generacion := 0
var _tweens: Array = []
var _temporales: Array[Node] = []
var _al_terminar: Callable = Callable()
var _senal_terminar: StringName = &""
var _saltada := false

# SpriteFrames construidos una vez (perezoso, por si se usa antes de _ready).
var _frames_listos := false
var _f_idle_blancas: SpriteFrames
var _f_idle_negras: SpriteFrames
var _f_especial_blancas: SpriteFrames
var _f_especial_negras: SpriteFrames
var _f_pergamino: SpriteFrames
var _f_circulo: SpriteFrames
var _f_chispa: SpriteFrames


func _ready() -> void:
	_asegurar_frames()


# NOTA (bug del dialogo atascado, 2026-12-08): el animador YA NO
# escucha _unhandled_input para saltar. Antes lo hacia, y el evento
# de raton emulado del toque que cerraba el dialogo llegaba a el
# ANTES que a main.gd y saltaba la intro x12 sin que el jugador
# tocara nada. La unica puerta de salto es main.gd::_clic_en (que
# comprueba esta_animando() y aplica su ventana anti-doble-evento):
# asi un toque salta la animacion solo cuando el jugador lo pide.


# ------------------------------------------------------------------
# API publica
# ------------------------------------------------------------------

func esta_animando() -> bool:
	return _activa


func saltar() -> void:
	# Termina la animacion en curso de inmediato: las piezas quedan
	# como las dejo el motor (quien llamo refresca en el callback).
	# La senal animacion_saltada se emite DESPUES de la senal de fin,
	# dentro de _terminar: si se emitiera aqui, un oyente podria
	# encadenar otra animacion y _terminar la mataria al limpiar.
	if not _activa:
		return
	_generacion += 1
	_matar_tweens()
	_saltada = true
	_terminar()


func animar_intro_x12(nodo_tablero: Node2D, geometria: Dictionary,
		al_terminar: Callable, cantidad: int = 12,
		opciones: Dictionary = {}) -> void:
	# Intro del hechizo: pose especial + pergamino + circulo + destello
	# + (cantidad - 1) copias escalonadas cada ~90 ms volando con arco
	# desde el original + pop + deslizamiento a las casillas iniciales
	# + texto "¡×N!" ARRIBA del tablero. Ambos bandos a la vez, en
	# espejo, con un solo temporizador. Saltable con toque/clic.
	#   geometria: {"origen": Vector2, "celda": float, "tamano": int}
	#   cantidad: 12 (8x8) o 20 (10x10, Internacional).
	#   opciones: {"color_circulo": Color, "color_circulo_negras": Color,
	#              "titulo": String} (titulo por defecto "¡×12!"/"¡×20!").
	if _activa:
		push_warning("animaciones: ya hay una animacion en curso; intro ignorada.")
		return
	if not _geometria_valida(geometria):
		push_error("animaciones: geometria invalida para la intro.")
		return
	if cantidad < 2:
		push_error("animaciones: cantidad debe ser >= 2.")
		return
	_asegurar_frames()
	_empezar(nodo_tablero, al_terminar, &"intro_terminada")
	var gen := _generacion
	var tamano: int = geometria["tamano"]
	var color_circulo: Color = opciones.get("color_circulo", COLOR_CIRCULO_ARCANO)
	var color_circulo_negras: Color = opciones.get("color_circulo_negras", color_circulo)
	var titulo: String = opciones.get("titulo", Idioma.T("¡×%d!", [cantidad]))

	# Casillas iniciales de cada bando (filas de casillas oscuras).
	var casillas_blancas: Array = _casillas_iniciales(tamano, true, cantidad)
	var casillas_negras: Array = _casillas_iniciales(tamano, false, cantidad)
	# El original se coloca en el centro de su lado y luego se desliza
	# a la casilla inicial mas cercana a su posicion.
	var pos_original_blancas: Vector2 = _pos_original(geometria, true)
	var pos_original_negras: Vector2 = _pos_original(geometria, false)

	# --- 0,0-0,6 s: pose especial + pergamino sobre cada original. ---
	var lado_blancas: Dictionary = _preparar_lado(nodo_tablero, geometria,
		_f_especial_blancas, _f_idle_blancas, pos_original_blancas, color_circulo)
	var lado_negras: Dictionary = _preparar_lado(nodo_tablero, geometria,
		_f_especial_negras, _f_idle_negras, pos_original_negras, color_circulo_negras)
	await get_tree().create_timer(T_POSE).timeout
	if gen != _generacion:
		return

	# --- 0,6-1,2 s: el circulo carga (pulsa) bajo los pies. ---
	_pulsar_circulo(lado_blancas["circulo"])
	_pulsar_circulo(lado_negras["circulo"])
	await get_tree().create_timer(T_CARGA).timeout
	if gen != _generacion:
		return

	# --- 1,2 s: destello blanco. ---
	_destello(nodo_tablero)
	await get_tree().create_timer(T_DESTELLO).timeout
	if gen != _generacion:
		return

	# --- Copias escalonadas: una cada ~90 ms, ambos lados a la vez. ---
	var copias_blancas: Array = _repartir_copias(lado_blancas, geometria,
		casillas_blancas, pos_original_blancas)
	var copias_negras: Array = _repartir_copias(lado_negras, geometria,
		casillas_negras, pos_original_negras)
	var total_copias: int = cantidad - 1
	for i in range(total_copias):
		if gen != _generacion:
			return
		# Las copias son los elementos 1..N del reparto; el elemento
		# 0 es el destino del original, que ya esta en escena.
		_lanzar_copia(nodo_tablero, geometria, copias_blancas[i + 1], true, gen)
		_lanzar_copia(nodo_tablero, geometria, copias_negras[i + 1], false, gen)
		await get_tree().create_timer(T_ESCALON).timeout
	# La ultima copia tarda T_VUELO en aterrizar.
	await get_tree().create_timer(T_VUELO + 0.1).timeout
	if gen != _generacion:
		return

	# --- El circulo se desvanece y el pergamino se apaga. ---
	_desvanecer_circulo(lado_blancas["circulo"])
	_desvanecer_circulo(lado_negras["circulo"])
	_desvanecer_nodo(lado_blancas["pergamino"])
	_desvanecer_nodo(lado_negras["pergamino"])

	# --- Deslizamiento final a las casillas iniciales (0,4 s). ---
	_deslizar_a_pos(lado_blancas["original"], copias_blancas[0]["destino_pos"], T_DESLIZAMIENTO)
	_deslizar_a_pos(lado_negras["original"], copias_negras[0]["destino_pos"], T_DESLIZAMIENTO)
	for copia in copias_blancas:
		_deslizar_a_pos(copia["sprite"], copia["destino_pos"], T_DESLIZAMIENTO)
	for copia in copias_negras:
		_deslizar_a_pos(copia["sprite"], copia["destino_pos"], T_DESLIZAMIENTO)
	# Texto flotante ARRIBA del tablero (nunca sobre el).
	_texto_flotante(nodo_tablero, geometria, titulo)
	await get_tree().create_timer(T_DESLIZAMIENTO).timeout
	if gen != _generacion:
		return
	_terminar()


func animar_captura(nodo_tablero: Node2D, sprite_capturada: AnimatedSprite2D,
		sprite_atacante: AnimatedSprite2D,
		al_terminar: Callable = Callable(), opciones: Dictionary = {}) -> void:
	# Golpe lento y con peso (v0.2.2, ~1 s por captura):
	#   1) embestida: el atacante avanza hacia el enemigo (0,20 s).
	#   2) pose de ataque: el atacante hace su pose especial con la
	#      espada, tira completa (caballero 8 f, picaro 7 f, a 1,5x:
	#      ~0,44 / ~0,39 s).
	#   3) impacto: flash + temblor del enemigo (0,12 s).
	#   4) caida: el enemigo cae y se desvanece mientras el atacante
	#      avanza a su casilla de aterrizaje (0,30 s).
	#   La pieza capturada queda invisible; quien llama la elimina al
	#   refrescar las piezas desde el motor. En multi-salto se llama
	#   una vez por captura, en orden, esperando a captura_terminada
	#   entre saltos; main.gd deja una pausa breve entre golpes.
	#   opciones: {"origen": Vector2 (centro de la casilla desde la
	#   que embiste el atacante), "destino": Vector2 (centro de la
	#   casilla de aterrizaje tras este salto), "es_blanca": bool,
	#   "texto": String (contador de cadena, p. ej. "¡DOBLE CORTE!"),
	#   "geometria": Dictionary (para el texto, arriba del tablero)}.
	#   Sin opciones, el golpe se hace en el sitio (llamadas antiguas).
	if _activa:
		push_warning("animaciones: ya hay una animacion en curso; captura ignorada.")
		return
	if sprite_capturada == null or sprite_atacante == null:
		push_error("animaciones: captura sin sprites.")
		return
	_asegurar_frames()
	_empezar(nodo_tablero, al_terminar, &"captura_terminada")
	var gen := _generacion
	var es_blanca: bool = bool(opciones.get("es_blanca", true))
	var escala_base: float = sprite_capturada.scale.x
	var pos_base: Vector2 = sprite_capturada.position
	var pos_atacante: Vector2 = sprite_atacante.position
	if opciones.has("origen"):
		pos_atacante = opciones["origen"]
		sprite_atacante.position = pos_atacante
	# El atacante empieza limpio: frames idle de su bando y velocidad
	# normal (si la animacion anterior se salto en mitad de la pose,
	# quedaba con la tira especial y a mitad de embestida).
	var frames_idle: SpriteFrames = _f_idle_blancas if es_blanca else _f_idle_negras
	sprite_atacante.sprite_frames = frames_idle
	sprite_atacante.speed_scale = 1.0
	sprite_atacante.play("idle")
	# Contador de cadena, arriba del tablero (nunca sobre el).
	if String(opciones.get("texto", "")) != "" and opciones.has("geometria"):
		var geo: Dictionary = opciones["geometria"]
		if _geometria_valida(geo):
			_texto_flotante(nodo_tablero, geo, String(opciones["texto"]))

	# 1) Embestida: avance con peso hacia el enemigo, parando a
	#    media casilla de su centro (la espada hace el resto).
	var celda: float = escala_base * 32.0 / 0.8
	var dir: Vector2 = (pos_base - pos_atacante).normalized()
	var pos_golpe: Vector2 = pos_base - dir * celda * 0.45
	if pos_atacante.distance_to(pos_golpe) > 1.0:
		var tween_embestida := create_tween()
		_registrar_tween(tween_embestida)
		tween_embestida.tween_property(sprite_atacante, "position",
			pos_golpe, T_EMBESTIDA).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await get_tree().create_timer(T_EMBESTIDA).timeout
		if gen != _generacion:
			return

	# 2) Pose de ataque con la espada: tira especial completa.
	var frames_especial: SpriteFrames = _f_especial_blancas if es_blanca else _f_especial_negras
	sprite_atacante.sprite_frames = frames_especial
	sprite_atacante.speed_scale = T_POSE_VELOCIDAD
	sprite_atacante.play("especial")
	var dur_pose: float = float(frames_especial.get_frame_count("especial")) \
		/ frames_especial.get_animation_speed("especial") / T_POSE_VELOCIDAD
	await get_tree().create_timer(dur_pose).timeout
	if gen != _generacion:
		return
	sprite_atacante.sprite_frames = frames_idle
	sprite_atacante.speed_scale = 1.0
	sprite_atacante.play("idle")

	# 3) Impacto: flash + temblor del enemigo.
	var tween_golpe := create_tween()
	_registrar_tween(tween_golpe)
	tween_golpe.tween_property(sprite_capturada, "modulate",
		Color(1.0, 0.35, 0.35), 0.05)
	tween_golpe.tween_property(sprite_capturada, "modulate", Color.WHITE, 0.07)
	_temblor(sprite_capturada, pos_base, 2.0 * escala_base, T_IMPACTO)
	await get_tree().create_timer(T_IMPACTO).timeout
	if gen != _generacion:
		return

	# 4) Caida y desvanecimiento del enemigo; en paralelo, el
	#    atacante avanza a su casilla de aterrizaje.
	var tween_caida := create_tween()
	_registrar_tween(tween_caida)
	tween_caida.set_parallel(true)
	tween_caida.tween_property(sprite_capturada, "rotation", 0.35, T_CAIDA)
	tween_caida.tween_property(sprite_capturada, "scale:y",
		sprite_capturada.scale.y * 0.6, T_CAIDA)
	tween_caida.tween_property(sprite_capturada, "modulate:a", 0.0, T_CAIDA)
	tween_caida.tween_property(sprite_capturada, "position:y",
		pos_base.y + 6.0 * escala_base, T_CAIDA)
	_chispa(nodo_tablero, pos_base, escala_base, Color(0.7, 0.7, 0.7))
	if opciones.has("destino"):
		var destino: Vector2 = opciones["destino"]
		if sprite_atacante.position.distance_to(destino) > 1.0:
			var tween_avance := create_tween()
			_registrar_tween(tween_avance)
			tween_avance.tween_property(sprite_atacante, "position",
				destino, T_CAIDA).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(T_CAIDA).timeout
	if gen != _generacion:
		return
	sprite_capturada.visible = false
	_terminar()


func animar_coronacion(nodo_tablero: Node2D, sprite_pieza: AnimatedSprite2D,
		geometria: Dictionary, al_terminar: Callable = Callable(),
		rapida: bool = false) -> void:
	# Coronacion (mecanicas.md §4.4): la ficha llega a la ultima fila,
	# aparece el circulo dorado bajo sus pies, hay un destello, la
	# ficha cambia a rey dorado (modulate, igual que en main.gd) con
	# chispas doradas subiendo y mini pop, y un texto flotante "¡Rey!"
	# ARRIBA del tablero. Dura ~1 s.
	#   rapida = true: coronacion rusa en mitad de salto (destello +
	#   cambio de sprite, sin pausa ni texto): ~0,35 s y la cadena
	#   de capturas continua inmediatamente.
	if _activa:
		push_warning("animaciones: ya hay una animacion en curso; coronacion ignorada.")
		return
	if sprite_pieza == null or not _geometria_valida(geometria):
		push_error("animaciones: coronacion sin sprite o sin geometria.")
		return
	_asegurar_frames()
	_empezar(nodo_tablero, al_terminar, &"coronacion_terminada")
	var gen := _generacion
	var escala_base: float = sprite_pieza.scale.x
	var pos: Vector2 = sprite_pieza.position

	if not rapida:
		var circulo := _crear_circulo(nodo_tablero, pos, escala_base, COLOR_CIRCULO_DORADO)
		_pulsar_circulo(circulo)
		await get_tree().create_timer(0.25).timeout
		if gen != _generacion:
			return
		_desvanecer_circulo(circulo)

	_destello(nodo_tablero)
	_chispa(nodo_tablero, pos, escala_base, COLOR_CHISPA_DORADA)
	var tween_rey := create_tween()
	_registrar_tween(tween_rey)
	tween_rey.tween_property(sprite_pieza, "modulate", COLOR_REY,
		T_CORONACION_RAPIDA if rapida else 0.3)
	_pop(sprite_pieza, 1.15)
	if not rapida:
		_texto_flotante(nodo_tablero, geometria, Idioma.T("¡Rey!"))
	await get_tree().create_timer(T_CORONACION_RAPIDA if rapida else T_CORONACION).timeout
	if gen != _generacion:
		return
	sprite_pieza.modulate = COLOR_REY
	_terminar()


func animar_derrota(nodo_tablero: Node2D, sprites: Array,
		al_terminar: Callable = Callable()) -> void:
	# Derrota (mecanicas.md §4.2): las copias se desvanecen en orden
	# INVERSO al de su aparicion (de la ultima a la primera), cada una
	# con un pequeno destello y hundiendose, hasta quedar solo el
	# original, que hace su pose de derrota (se hunde un poco y se
	# apaga). Los sprites se pasan en orden de aparicion: [original,
	# copia 1, copia 2, ...]; el original queda visible al final.
	if _activa:
		push_warning("animaciones: ya hay una animacion en curso; derrota ignorada.")
		return
	if sprites.is_empty():
		push_error("animaciones: derrota sin sprites.")
		return
	_asegurar_frames()
	_empezar(nodo_tablero, al_terminar, &"derrota_terminada")
	var gen := _generacion
	var original: AnimatedSprite2D = sprites[0]
	# Copias en orden inverso.
	for i in range(sprites.size() - 1, 0, -1):
		if gen != _generacion:
			return
		var copia: AnimatedSprite2D = sprites[i]
		var tween_fuera := create_tween()
		_registrar_tween(tween_fuera)
		tween_fuera.set_parallel(true)
		tween_fuera.tween_property(copia, "modulate:a", 0.0, 0.18)
		tween_fuera.tween_property(copia, "position:y",
			copia.position.y + 8.0, 0.18)
		tween_fuera.tween_property(copia, "scale",
			copia.scale * 0.7, 0.18)
		await get_tree().create_timer(T_DERROTA_ESCALON).timeout
	# El original queda solo: pose de derrota.
	var tween_derrota := create_tween()
	_registrar_tween(tween_derrota)
	tween_derrota.set_parallel(true)
	tween_derrota.tween_property(original, "rotation", 0.15, 0.3)
	tween_derrota.tween_property(original, "position:y",
		original.position.y + 6.0, 0.3)
	tween_derrota.tween_property(original, "modulate",
		Color(0.55, 0.55, 0.6), 0.3)
	await get_tree().create_timer(0.35).timeout
	if gen != _generacion:
		return
	_terminar()


# ------------------------------------------------------------------
# Ciclo de vida interno
# ------------------------------------------------------------------

func _empezar(nodo_tablero: Node2D, al_terminar: Callable, senal: StringName) -> void:
	_activa = true
	_generacion += 1
	_tweens.clear()
	_temporales.clear()
	_al_terminar = al_terminar
	_senal_terminar = senal
	# La capa de la animacion vive dentro de la escena de combate para
	# compartir sus coordenadas; se libera al terminar.
	var capa := Node2D.new()
	capa.name = "CapaAnimaciones"
	nodo_tablero.add_child(capa)
	_temporales.append(capa)


func _terminar() -> void:
	# ORDEN IMPORTANTE (bug encontrado en la prueba headless):
	# la limpieza va ANTES del callback y de la senal. Al emitir la
	# senal, quien la espera con await se reanuda EN EL ACTO, dentro
	# de la emision: si main encadena otra animacion en el callback o
	# en la senal, esa animacion ya esta en marcha cuando _terminar
	# sigue. Si la limpieza fuera despues, liberaria los nodos de la
	# animacion NUEVA (eso mataba el circulo de la coronacion cuando
	# venia despues de una captura). Limpiar primero es seguro: el
	# callback refresca las piezas reales de forma sincrona en la
	# misma pila de llamadas, asi que no hay ningun frame con el
	# tablero vacio entre la animacion y las piezas reales.
	_activa = false
	_matar_tweens()
	_limpiar_temporales()
	# Primero el callback y luego la senal: quien espera la senal con
	# await se reanuda en el momento de la emision, asi que el callback
	# ya tiene que haber corrido cuando la escucha.
	# El callback y el nombre de la senal se copian a locales ANTES de
	# avisar: al emitir, quien escucha puede encadenar otra animacion
	# en el acto (captura -> coronacion) y esa animacion escribe sus
	# propios valores en _al_terminar / _senal_terminar. Si _terminar
	# tocara los miembros despues de emitir, borraria los de la
	# animacion nueva (eso hacia que coronacion_terminada no se
	# emitiera nunca cuando venia encadenada tras una captura).
	var cb: Callable = _al_terminar
	_al_terminar = Callable()
	var senal: StringName = _senal_terminar
	_senal_terminar = &""
	var fue_saltada: bool = _saltada
	_saltada = false
	if cb.is_valid():
		cb.call()
	if senal != &"":
		emit_signal(senal)
	if fue_saltada:
		emit_signal("animacion_saltada")


func _matar_tweens() -> void:
	for t in _tweens:
		if t != null and t.is_valid():
			t.kill()
	_tweens.clear()


func _limpiar_temporales() -> void:
	for nodo in _temporales:
		if is_instance_valid(nodo):
			nodo.queue_free()
	_temporales.clear()


func _registrar_tween(t: Tween) -> void:
	_tweens.append(t)


func _registrar_temporal(nodo: Node) -> void:
	_temporales.append(nodo)


func _capa() -> Node2D:
	# La capa es el primer temporal registrado por _empezar().
	for nodo in _temporales:
		if nodo is Node2D:
			return nodo
	return self


# ------------------------------------------------------------------
# Construccion de SpriteFrames (igual que main.gd::_crear_frames)
# ------------------------------------------------------------------

func _asegurar_frames() -> void:
	if _frames_listos:
		return
	_f_idle_blancas = _crear_frames(RUTA_IDLE_CABALLERO, 4, 32, 32, "idle", 5.0, true)
	_f_idle_negras = _crear_frames(RUTA_IDLE_PICARO, 4, 32, 32, "idle", 5.0, true)
	_f_especial_blancas = _crear_frames(RUTA_ESPECIAL_CABALLERO, 8, 32, 32, "especial", 12.0, false)
	_f_especial_negras = _crear_frames(RUTA_ESPECIAL_PICARO, 7, 32, 32, "especial", 12.0, false)
	_f_pergamino = _crear_frames(RUTA_PERGAMINO, 12, 48, 48, "uso", 12.0, false)
	_f_circulo = _crear_frames_desde(RUTA_PERGAMINO, 8, 4, 48, 48, "circulo", 8.0, true)
	_f_chispa = _crear_frames(RUTA_CHISPA, 5, 32, 32, "chispa", 10.0, false)
	_frames_listos = true


func _crear_frames(ruta_png: String, num_frames: int, ancho: int, alto: int,
		nombre_anim: String, fps: float, en_bucle: bool) -> SpriteFrames:
	return _crear_frames_desde(ruta_png, 0, num_frames, ancho, alto, nombre_anim, fps, en_bucle)


func _crear_frames_desde(ruta_png: String, primer_frame: int, num_frames: int,
		ancho: int, alto: int, nombre_anim: String, fps: float,
		en_bucle: bool) -> SpriteFrames:
	var textura: Texture2D = load(ruta_png)
	var frames := SpriteFrames.new()
	frames.add_animation(nombre_anim)
	frames.set_animation_speed(nombre_anim, fps)
	frames.set_animation_loop(nombre_anim, en_bucle)
	for i in range(num_frames):
		var atlas := AtlasTexture.new()
		atlas.atlas = textura
		atlas.region = Rect2((primer_frame + i) * ancho, 0, ancho, alto)
		frames.add_frame(nombre_anim, atlas)
	return frames


# ------------------------------------------------------------------
# Geometria del tablero
# ------------------------------------------------------------------

func _geometria_valida(geometria: Dictionary) -> bool:
	return geometria.has("origen") and geometria.has("celda") and geometria.has("tamano") \
		and geometria["celda"] > 0.0 and geometria["tamano"] >= 8


func _escala_entera(celda: float) -> int:
	# Escalado entero para pixel art nitido (igual criterio que
	# main.gd: el sprite ocupa el 80% de la casilla).
	return maxi(1, int(celda * 0.8 / 32.0))


func _centro_casilla(geometria: Dictionary, fila: int, columna: int) -> Vector2:
	var origen: Vector2 = geometria["origen"]
	var celda: float = geometria["celda"]
	return Vector2(origen.x + (float(columna) + 0.5) * celda,
		origen.y + (float(fila) + 0.5) * celda)


func _es_oscura(fila: int, columna: int) -> bool:
	# Misma convencion que el motor: solo casillas (fila+columna) impar.
	return (fila + columna) % 2 == 1


func _casillas_iniciales(tamano: int, blancas: bool, cantidad: int) -> Array:
	# Casillas oscuras de las filas iniciales de cada bando, en el
	# mismo orden que el motor las coloca (nueva_partida): blancas en
	# las ultimas filas, negras en las primeras.
	var filas_por_bando: int = int(cantidad / (tamano / 2.0))
	var casillas: Array = []
	if blancas:
		for fila in range(tamano - filas_por_bando, tamano):
			for columna in range(tamano):
				if _es_oscura(fila, columna):
					casillas.append(Vector2i(fila, columna))
	else:
		for fila in range(0, filas_por_bando):
			for columna in range(tamano):
				if _es_oscura(fila, columna):
					casillas.append(Vector2i(fila, columna))
	return casillas


func _pos_original(geometria: Dictionary, blancas: bool) -> Vector2:
	# El original aparece en el centro de su lado del tablero.
	var tamano: int = geometria["tamano"]
	var fila: int = tamano - 1 if blancas else 0
	var columna: int = int(tamano / 2.0)
	while not _es_oscura(fila, columna) and columna > 0:
		columna -= 1
	return _centro_casilla(geometria, fila, columna)



# ------------------------------------------------------------------
# Piezas de la intro
# ------------------------------------------------------------------

func _preparar_lado(nodo_tablero: Node2D, geometria: Dictionary,
		frames_especial: SpriteFrames, frames_idle: SpriteFrames,
		pos_original: Vector2, color_circulo: Color) -> Dictionary:
	var escala: int = _escala_entera(geometria["celda"])
	# El original hace su pose especial (espada arriba).
	var original := AnimatedSprite2D.new()
	original.sprite_frames = frames_especial
	original.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	original.scale = Vector2(escala, escala)
	original.position = pos_original
	original.play("especial")
	_capa().add_child(original)
	_registrar_temporal(original)
	# El pergamino se desenrolla sobre el.
	var pergamino := AnimatedSprite2D.new()
	pergamino.sprite_frames = _f_pergamino
	pergamino.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pergamino.scale = Vector2(escala, escala)
	pergamino.position = pos_original + Vector2(0, -20.0 * escala)
	pergamino.play("uso")
	_capa().add_child(pergamino)
	_registrar_temporal(pergamino)
	# El circulo magico bajo sus pies (ultimos frames del pergamino:
	# ya dibujan un circulo de invocacion de chispas).
	var circulo := _crear_circulo(nodo_tablero, pos_original, escala, color_circulo)
	return {"original": original, "pergamino": pergamino, "circulo": circulo}


func _repartir_copias(lado: Dictionary, geometria: Dictionary,
		casillas: Array, pos_original: Vector2) -> Array:
	# El original se queda con la casilla inicial mas cercana a su
	# posicion; las demas copias se ordenan por distancia al original
	# (la multiplicacion se extiende como una onda). El primer
	# elemento del resultado es el destino del original.
	var resto: Array = casillas.duplicate()
	var mas_cercana: Vector2i = resto[0]
	var mejor: float = INF
	for c in resto:
		var d: float = _centro_casilla(geometria, c.x, c.y).distance_to(pos_original)
		if d < mejor:
			mejor = d
			mas_cercana = c
	resto.erase(mas_cercana)
	var resultado: Array = [{
		"sprite": lado["original"],
		"destino": mas_cercana,
		"destino_pos": _centro_casilla(geometria, mas_cercana.x, mas_cercana.y),
		"origen": pos_original,
	}]
	resto.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a).distance_to(Vector2(mas_cercana)) \
			< Vector2(b).distance_to(Vector2(mas_cercana)))
	for c in resto:
		resultado.append({
			"sprite": null,
			"destino": c,
			"destino_pos": _centro_casilla(geometria, c.x, c.y),
			"origen": pos_original,
		})
	return resultado


func _lanzar_copia(nodo_tablero: Node2D, geometria: Dictionary,
		copia: Dictionary, es_blanca: bool, gen: int) -> void:
	var escala: int = _escala_entera(geometria["celda"])
	var destino_pos: Vector2 = copia["destino_pos"]
	var origen: Vector2 = copia["origen"]
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = _f_idle_blancas if es_blanca else _f_idle_negras
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2(escala * 0.5, escala * 0.5)
	sprite.modulate.a = 0.0
	sprite.position = origen
	sprite.play("idle")
	_capa().add_child(sprite)
	_registrar_temporal(sprite)
	copia["sprite"] = sprite
	# Vuelo con arco hacia un punto cercano a su casilla; el
	# deslizamiento final la deja exacta. Altura del arco: media celda.
	var cerca: Vector2 = destino_pos.lerp(origen, 0.25)
	var tween_vuelo := create_tween()
	_registrar_tween(tween_vuelo)
	tween_vuelo.tween_method(Callable(self, "_interp_arco").bind(
		sprite, origen, cerca, geometria["celda"] * 0.5), 0.0, 1.0, T_VUELO)
	tween_vuelo.parallel().tween_property(sprite, "scale",
		Vector2(escala, escala), T_VUELO)
	tween_vuelo.parallel().tween_property(sprite, "modulate:a", 1.0, T_VUELO)
	tween_vuelo.tween_callback(Callable(self, "_al_aterrizar_copia").bind(
		nodo_tablero, sprite, escala, gen))


func _al_aterrizar_copia(nodo_tablero: Node2D, sprite: AnimatedSprite2D,
		escala: int, gen: int) -> void:
	if gen != _generacion or not is_instance_valid(sprite):
		return
	_chispa(nodo_tablero, sprite.position, float(escala), COLOR_CHISPA_DORADA)
	_pop(sprite, 1.15)


func _interp_arco(t: float, sprite: AnimatedSprite2D, desde: Vector2,
		hasta: Vector2, altura: float) -> void:
	var p: Vector2 = desde.lerp(hasta, t)
	p.y -= sin(t * PI) * altura
	sprite.position = p


func _deslizar_a_pos(sprite: AnimatedSprite2D, destino_pos: Vector2,
		duracion: float) -> void:
	var tween := create_tween()
	_registrar_tween(tween)
	tween.tween_property(sprite, "position", destino_pos, duracion) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# ------------------------------------------------------------------
# Efectos pequenos reutilizables
# ------------------------------------------------------------------

func _crear_circulo(_nodo_tablero: Node2D, pos: Vector2, escala: int,
		tinte: Color) -> AnimatedSprite2D:
	# Circulo magico bajo los pies: los ultimos frames del pergamino
	# ya dibujan un circulo de invocacion de chispas que crece. Si el
	# circulo de Mira Forge se descarga algun dia, se cambia aqui por
	# sus frames y nada mas cambia (ver INTEGRACION.md).
	var circulo := AnimatedSprite2D.new()
	circulo.sprite_frames = _f_circulo
	circulo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	circulo.scale = Vector2(escala * 2, escala * 2)
	circulo.modulate = tinte
	circulo.position = pos + Vector2(0, 10.0 * escala)
	circulo.play("circulo")
	_capa().add_child(circulo)
	_registrar_temporal(circulo)
	return circulo


func _pulsar_circulo(circulo: AnimatedSprite2D, ciclos: int = 4) -> void:
	# El circulo carga: pulsa (escala 0,9 <-> 1,1) mientras espera.
	# Ciclos finitos (no set_loops() infinito): la carga dura como
	# mucho 0,6 s y cada ciclo son 0,6 s; el tween se mata al terminar
	# la animacion en cualquier caso.
	var tween := create_tween()
	_registrar_tween(tween)
	tween.set_loops(ciclos)
	tween.tween_property(circulo, "scale",
		circulo.scale * 1.1, 0.3).set_trans(Tween.TRANS_SINE)
	tween.tween_property(circulo, "scale",
		circulo.scale * 0.9, 0.3).set_trans(Tween.TRANS_SINE)


func _desvanecer_circulo(circulo: AnimatedSprite2D) -> void:
	if not is_instance_valid(circulo):
		return
	var tween := create_tween()
	_registrar_tween(tween)
	tween.tween_property(circulo, "modulate:a", 0.0, 0.3)


func _desvanecer_nodo(nodo: Node2D) -> void:
	if not is_instance_valid(nodo):
		return
	var tween := create_tween()
	_registrar_tween(tween)
	tween.tween_property(nodo, "modulate:a", 0.0, 0.3)


func _destello(_nodo_tablero: Node2D) -> void:
	# Destello blanco de 2-3 frames sobre toda la escena de combate.
	var capa_flash := CanvasLayer.new()
	capa_flash.layer = 5
	_capa().add_child(capa_flash)
	_registrar_temporal(capa_flash)
	var rect := ColorRect.new()
	rect.color = Color(1, 1, 1, 0)
	rect.position = Vector2.ZERO
	rect.size = get_viewport_rect().size
	# Solo visual: con MOUSE_FILTER_STOP (el valor por defecto) este
	# rectangulo invisible a pantalla completa se tragaba todos los
	# toques desde el destello (~1,2 s de la intro) hasta el final y
	# la animacion ya no se podia saltar.
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_flash.add_child(rect)
	var tween := create_tween()
	_registrar_tween(tween)
	tween.tween_property(rect, "color:a", 0.55, 0.05)
	tween.tween_property(rect, "color:a", 0.0, 0.13)


func _chispa(_nodo_tablero: Node2D, pos: Vector2, escala: float,
		tinte: Color) -> void:
	# Chispa al aterrizar cada copia (fx_status_heal tintado: el verde
	# es de curacion, asi que aqui va dorado o gris segun el momento).
	var chispa := AnimatedSprite2D.new()
	chispa.sprite_frames = _f_chispa
	chispa.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	chispa.scale = Vector2(escala, escala)
	chispa.modulate = tinte
	chispa.position = pos
	chispa.play("chispa")
	_capa().add_child(chispa)
	_registrar_temporal(chispa)
	chispa.animation_finished.connect(chispa.queue_free)


func _pop(sprite: AnimatedSprite2D, factor: float) -> void:
	# Mini pop al aterrizar: escala 1,15 -> 1,0.
	var base: Vector2 = sprite.scale
	var tween := create_tween()
	_registrar_tween(tween)
	tween.tween_property(sprite, "scale", base * factor, 0.07)
	tween.tween_property(sprite, "scale", base, 0.1)


func _temblor(sprite: AnimatedSprite2D, pos_base: Vector2,
		amplitud: float, duracion: float) -> void:
	# Temblor de 1-2 px a los lados durante el golpe.
	var tween := create_tween()
	_registrar_tween(tween)
	tween.tween_property(sprite, "position:x", pos_base.x + amplitud, 0.04)
	tween.tween_property(sprite, "position:x", pos_base.x - amplitud, 0.04)
	tween.tween_property(sprite, "position:x", pos_base.x + amplitud * 0.5, 0.04)
	tween.tween_property(sprite, "position:x", pos_base.x, maxf(duracion - 0.12, 0.01))


func _texto_flotante(_nodo_tablero: Node2D, geometria: Dictionary,
		texto: String) -> void:
	# Texto breve ARRIBA del tablero, nunca sobre el. Si la escena no
	# reserva ~40 px sobre el tablero, el texto se apoya en el borde
	# superior de la ventana (ver INTEGRACION.md).
	var capa_texto := CanvasLayer.new()
	capa_texto.layer = 6
	_capa().add_child(capa_texto)
	_registrar_temporal(capa_texto)
	var origen: Vector2 = geometria["origen"]
	var celda: float = geometria["celda"]
	var tamano: int = geometria["tamano"]
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiqueta.add_theme_font_size_override("font_size", 30)
	etiqueta.add_theme_color_override("font_color", COLOR_TEXTO)
	etiqueta.add_theme_color_override("font_outline_color", COLOR_TEXTO_BORDE)
	etiqueta.add_theme_constant_override("outline_size", 6)
	# Solo visual: no debe comerse los toques del tablero.
	etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	etiqueta.position = Vector2(origen.x, max(0.0, origen.y - 40.0))
	etiqueta.size = Vector2(tamano * celda, 38.0)
	capa_texto.add_child(etiqueta)
	var tween := create_tween()
	_registrar_tween(tween)
	tween.tween_interval(T_TEXTO * 0.6)
	tween.tween_property(etiqueta, "modulate:a", 0.0, T_TEXTO * 0.4)
