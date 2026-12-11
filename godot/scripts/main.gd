# main.gd
# Tablero de damas del RPG (Godot 4.3, sin class_name).
# v0.2: tablero por tierra (Tableros), audio por tierra (Audio),
# animaciones (intro x12/x20, captura, coronacion, derrota),
# IA alfa-beta con libro (damas_ia), dialogos, guardado, medallas
# y combates contra entrenadores y jefes desde el mapa.
# El motor (damas_motor.gd) sigue siendo la fuente de verdad:
# la IA y las animaciones solo representan lo que el motor decide.
extends Node2D

const Motor = preload("res://scripts/damas_motor.gd")
const IA = preload("res://scripts/damas_ia.gd")
const Tableros = preload("res://scripts/tableros.gd")
const AudioScript = preload("res://scripts/audio.gd")
const Animaciones = preload("res://scripts/animaciones.gd")
const Dialogos = preload("res://scripts/dialogos.gd")
const DatosDialogos = preload("res://datos/dialogos_datos.gd")
const Guardado = preload("res://scripts/guardado.gd")
const EncuentroJefe = preload("res://scripts/encuentro_jefe.gd")
const EstadoJuego = preload("res://scripts/estado_juego.gd")
const Minimapa = preload("res://scripts/minimapa.gd")
const Idioma = preload("res://scripts/idioma.gd")

const COLOR_REY := Color(1.0, 0.84, 0.25)
const COLOR_MARCO_UI := Color(0.85, 0.72, 0.35)
const COLOR_TEXTO_UI := Color(1.0, 0.96, 0.85)

# Pausa breve entre golpes de una cadena de capturas (v0.2.2): que
# cada golpe se lea por separado y la triple se vea como 3 golpes.
const T_PAUSA_ENTRE_GOLPES := 0.25

# Nombres cortos de los bonus de medalla (mecanicas.md §2.3).
const NOMBRES_BONUS := {
	"olivar": "Olivar: puente",
	"lobo": "Lobo: aullido",
	"columna": "Columna: muralla",
	"cafe": "Café: tempo",
	"corona": "Corona: campeón",
}

var _estado := {}
var _variante_id := "espana"
var _oponente := {}
var _datos := {}
var _paleta := {}
var _estado_bonus := {}
var _ballot_jugadas: Array = []

var _origen := Vector2.ZERO
var _lado_tablero := 0.0
var _celda := 0.0
var _margen := 16.0

var _frames_blancas: SpriteFrames
var _frames_negras: SpriteFrames
var _piezas_nodo: Node2D

var _seleccion := Vector2i(-1, -1)
var _destinos: Array = []
var _resaltados: Array = []
var _ia_pensando := false
var _secuencia_en_curso := false
var _fin_procesado := false
var _resultado_sonado := false

var _audio: Node
var _animador: Node2D
var _dialogos: Control = null
var _tras_dialogo: Callable = Callable()
var _capa_ui: CanvasLayer
# Nueva partida desde el menu con guardado viejo: el archivo solo se
# sobrescribe al primer guardado (al cerrar la intro).
var _nueva_historia := false
# Minimapa abierto encima del tablero (overlay, la partida sigue viva).
var _minimapa: Control = null
var _minimapa_abierto := false
# Menu de pausa (overlay): el panel lateral ya no existe durante el
# combate; todo (rendirse, mapa, sonido, salir) vive aqui.
var _pausa: Control = null
var _pausa_abierta := false
var _boton_pausa: Button
var _etiqueta_pausa_estado: Label
var _etiqueta_pausa_resultado: Label
var _titulo_pausa: Label
var _boton_volver_jugar: Button
var _boton_reanudar_pausa: Button
var _boton_rendirse_pausa: Button
var _boton_mapa_pausa: Button
var _boton_sonido_pausa: Button
var _boton_salir_pausa: Button
var _fila_idioma_pausa: HBoxContainer
var _boton_es_pausa: Button
var _boton_en_pausa: Button
# Partida terminada (victoria, derrota o tablas): la pausa muestra el
# resultado y "Volver a jugar".
var _partida_terminada := false
var _resultado_final := ""
# Indicador "Pensando..." mientras el jefe calcula (tope 12 s).
var _etiqueta_pensando: Label
var _pensando_puntos := 0
var _pensando_tiempo := 0.0
# Pista de primer movimiento: se muestra al cerrar la intro y se
# apaga al jugar la primera pieza (ver _mostrar_pista_primer_movimiento).
var _etiqueta_pista: Label
var _pista_activa := false
# Tras saltar una animacion (o cerrar un dialogo), el evento de raton
# emulado que sigue a un toque no debe seleccionar una pieza ni
# volver a saltar nada: se ignoran las entradas de _unhandled_input
# hasta este instante (ms).
var _ignorar_clics_hasta := 0
# Cinematica activa como overlay (02, 03, 05, 06): hija de main,
# con su propia camara y su CanvasLayer capa 10 (queda por encima
# de _capa_ui porque se anade despues). Mientras vive, main no
# acepta entradas ni abre la pausa.
var _cinematica_activa: Node2D = null
var _tras_cinematica: Callable = Callable()

var _etiqueta_estado: Label
var _etiqueta_oponente: Label
var _etiqueta_ballot: Label
var _etiqueta_medallas: Label
var _selector_variante: OptionButton
var _contenedor_medallas: HBoxContainer
var _boton_sonido: Button


func _ready() -> void:
	Idioma.inicializar()
	_crear_frames()
	_audio = AudioScript.new()
	_audio.name = "Audio"
	add_child(_audio)
	_animador = Animaciones.new()
	_animador.name = "Animador"
	add_child(_animador)
	_piezas_nodo = Node2D.new()
	_piezas_nodo.name = "Piezas"
	add_child(_piezas_nodo)
	# La UI (dialogos, pista) vive en un CanvasLayer, no en el
	# Node2D: como hija de un Node2D la caja de dialogo quedaba con
	# tamano 0x0 y el panel salia arriba a la izquierda, tapando el
	# tablero y sin responder a los toques.
	_capa_ui = CanvasLayer.new()
	_capa_ui.name = "CapaUI"
	_capa_ui.layer = 10
	add_child(_capa_ui)
	_animador.animacion_saltada.connect(_al_animacion_saltada)
	_actualizar_layout()
	_construir_ui()
	_construir_pausa()
	get_viewport().size_changed.connect(_al_redimensionar)
	# Combate pendiente desde el mapa (entrenador o jefe).
	if not EstadoJuego.combate_pendiente.is_empty():
		_oponente = EstadoJuego.combate_pendiente
		_variante_id = String(_oponente.get("variante", "espana"))
		EstadoJuego.limpiar_combate()
	if EstadoJuego.nueva_historia:
		# Nueva partida desde el menu con un guardado viejo: el
		# archivo NO se borra ahora; la historia arranca con los
		# valores por defecto EN MEMORIA y el archivo solo se
		# sobrescribe al guardar por primera vez (al cerrar la intro).
		EstadoJuego.limpiar_nueva_historia()
		_nueva_historia = true
		_datos = Guardado.datos_por_defecto()
	else:
		_datos = Guardado.cargar()
	_estado_bonus = EncuentroJefe.nuevo_estado_bonus(_datos.get("medallas", PackedStringArray()))
	_construir_botones_medalla()
	# Primera vez: la historia antes del primer combate. La intro
	# completa solo sobrevive como RESPALDO resumido: si la carta
	# ya se vio entera, la historia ya esta contada y no hay dialogo
	# (plan §5.3, escena 01: nunca cinematica + dialogo seguidos).
	if not bool(_datos.get("intro_vista", false)) and not bool(_datos.get("carta_vista", false)):
		_mostrar_dialogo(DatosDialogos.intro_historia_resumen(), Callable(self, "_al_cerrar_intro"))
	else:
		_nueva_partida(_variante_id, _oponente)


func _al_cerrar_intro() -> void:
	_datos["intro_vista"] = true
	Guardado.guardar(_datos)
	# Al cerrar la intro, la pista del primer movimiento guia al
	# jugador hasta que mueva su primera pieza.
	_pista_activa = true
	_nueva_partida(_variante_id, _oponente)


func _crear_frames() -> void:
	# Las tiras idle son 4 cuadros de 32x32: se parten en 4 cuadros
	# (antes se usaba la tira entera como un solo cuadro y cada pieza
	# se veía como 4 caballeros en fila).
	_frames_blancas = _frames_desde_tira("res://assets/knight_idle_down.png", 4)
	_frames_negras = _frames_desde_tira("res://assets/rogue_idle_down.png", 4)


func _frames_desde_tira(ruta: String, cuadros: int) -> SpriteFrames:
	var textura: Texture2D = load(ruta)
	var ancho_cuadro: int = textura.get_width() / cuadros
	var frames := SpriteFrames.new()
	frames.add_animation("idle")
	for i in range(cuadros):
		var atlas := AtlasTexture.new()
		atlas.atlas = textura
		atlas.region = Rect2(i * ancho_cuadro, 0, ancho_cuadro, textura.get_height())
		frames.add_frame("idle", atlas)
	frames.set_animation_loop("idle", true)
	frames.set_animation_speed("idle", 6.0)
	return frames


func _nueva_partida(id_variante: String, oponente: Dictionary = {}) -> void:
	_variante_id = id_variante
	_oponente = oponente
	_paleta = Tableros.paleta(id_variante)
	_audio.musica_tierra(id_variante)
	_estado = Motor.nueva_partida(id_variante)
	_ballot_jugadas = []
	# Sorteo de 3 jugadas solo contra el Sumo Sacerdote Solrac.
	if String(_oponente.get("rol", "")) == "jefe" and id_variante == "internacional":
		var sorteo: Dictionary = IA.sorteo_ballot("internacional")
		if not sorteo.is_empty():
			_estado = sorteo["estado"]
			_ballot_jugadas = sorteo.get("jugadas", [])
	_seleccion = Vector2i(-1, -1)
	_destinos = []
	_resaltados = []
	_ia_pensando = false
	_secuencia_en_curso = false
	_fin_procesado = false
	_resultado_sonado = false
	_actualizar_layout()
	_refrescar_panel()
	queue_redraw()
	# Las piezas reales aparecen al terminar la intro (callback).
	for hijo in _piezas_nodo.get_children():
		hijo.queue_free()
	# La intro x12/x20 va precedida por su cinematica la primera
	# vez (02 contra Lucia, 05+06 ante Solrac); el resto de
	# combates va directo a la animacion (plan §5.6.2/§5.6.4).
	if _lanzar_cinematica_intro():
		return
	_lanzar_intro_x12()


func _lanzar_intro_x12() -> void:
	var cantidad: int = int(_estado["reglas"]["piezas_por_bando"])
	var opciones := {}
	if _variante_id == "rusia":
		opciones = {"color_circulo": Color(0.65, 0.9, 1.0, 0.9)}
	elif String(_oponente.get("rol", "")) == "jefe" and _variante_id == "internacional":
		opciones = {"color_circulo": Color(1.0, 0.84, 0.25, 0.95)}
	_animador.animar_intro_x12(self, _geometria(), Callable(self, "_al_terminar_intro"), cantidad, opciones)


# Decide si este combate va precedido por una cinematica de intro.
# Devuelve true si se lanzo una (la intro x12/x20 la dispara el
# handler de fin de la cinematica, no aqui).
func _lanzar_cinematica_intro() -> bool:
	if _oponente.is_empty() or bool(_oponente.get("arcade", false)):
		return false
	var es_jefe_internacional: bool = String(_oponente.get("rol", "")) == "jefe" and _variante_id == "internacional"
	if es_jefe_internacional:
		if not EstadoJuego.gran_hechizo_visto:
			_mostrar_cinematica("res://escenas/cinematica_escena_05.tscn",
				Callable(self, "_al_fin_gran_hechizo"))
			return true
		# Reintento tras derrota: sin escena 05, con escena 06
		# (como la presentacion de cualquier jefe).
		_mostrar_cinematica("res://escenas/cinematica_escena_06.tscn",
			Callable(self, "_al_fin_solrac"))
		return true
	if String(_oponente.get("oponente_id", "")) == "lucia" and not EstadoJuego.hechizo_x12_visto:
		_mostrar_cinematica("res://escenas/cinematica_escena_02.tscn",
			Callable(self, "_al_fin_primer_hechizo"))
		return true
	return false


func _activar_cinematica(cine: Node2D, tras: Callable) -> void:
	_tras_cinematica = tras
	_cinematica_activa = cine
	cine.cinematica_terminada.connect(_al_cinematica_terminada)
	add_child(cine)
	if _boton_pausa != null:
		_boton_pausa.visible = false


func _mostrar_cinematica(ruta: String, tras: Callable) -> void:
	var cine = load(ruta).instantiate()
	# El handler recibe la escena (para leer fue_saltada).
	_activar_cinematica(cine, tras.bind(cine))


func _al_cinematica_terminada() -> void:
	var cine: Node2D = _cinematica_activa
	_cinematica_activa = null
	if _boton_pausa != null:
		_boton_pausa.visible = true
	var tras: Callable = _tras_cinematica
	_tras_cinematica = Callable()
	if cine != null:
		cine.queue_free()
	if tras.is_valid():
		tras.call()


func _guardar_flag_cinematica(clave: String) -> void:
	var datos: Dictionary = Guardado.cargar()
	datos[clave] = true
	Guardado.guardar(datos)


# Escena 02 (vista o saltada): el hechizo suena igual despues,
# asi que el flag se pone en ambos casos (plan §3.4).
func _al_fin_primer_hechizo(_cine: Node2D) -> void:
	EstadoJuego.hechizo_x12_visto = true
	_guardar_flag_cinematica("hechizo_x12_visto")
	_lanzar_intro_x12()


# Escena 05 (vista o saltada): el Gran Hechizo no se repite; la
# escena 06 sigue sonando despues (plan §5.6.4).
func _al_fin_gran_hechizo(_cine: Node2D) -> void:
	EstadoJuego.gran_hechizo_visto = true
	_guardar_flag_cinematica("gran_hechizo_visto")
	_mostrar_cinematica("res://escenas/cinematica_escena_06.tscn",
		Callable(self, "_al_fin_solrac"))


# Escena 06: vista entera -> combate directo; saltada -> respaldo
# corto de 1 pagina y, al cerrarse, el x20 (plan §5.6.4).
func _al_fin_solrac(cine: Node2D) -> void:
	if cine != null and bool(cine.get("fue_saltada")):
		_mostrar_dialogo(DatosDialogos.presentacion_solrac_resumen(),
			Callable(self, "_lanzar_intro_x12"))
		return
	_lanzar_intro_x12()


# Ceremonia de medalla (escena 03, plan §5.6.3): la instancia la
# configura main con la region antes de anadirla.
func _mostrar_cinematica_medalla(region_id: String) -> void:
	var cine = load("res://escenas/cinematica_escena_03.tscn").instantiate()
	cine.configurar(region_id)
	_activar_cinematica(cine, Callable(self, "_al_fin_ceremonia").bind(cine, region_id))


# Escena 03: vista entera -> pausa directa, sin dialogo; saltada
# -> texto corto de la medalla (1 pag.) y al cerrarse la pausa
# (la abre _al_dialogo_terminado, porque _partida_terminada ya
# esta en true).
func _al_fin_ceremonia(cine: Node2D, region_id: String) -> void:
	if cine != null and bool(cine.get("fue_saltada")):
		_mostrar_dialogo(DatosDialogos.ceremonia_resumen(region_id))
		return
	_abrir_pausa()


func _al_terminar_intro() -> void:
	_refrescar_piezas()
	queue_redraw()
	if _pista_activa and int(_estado["turno"]) == Motor.BLANCAS:
		_mostrar_pista_primer_movimiento()
	if int(_estado["turno"]) == Motor.NEGRAS:
		_jugar_rival_si_toca()


# Pista del primer movimiento: texto sobre el tablero y todas las
# piezas blancas resaltadas en dorado hasta que el jugador mueva.
func _mostrar_pista_primer_movimiento() -> void:
	if _etiqueta_pista != null:
		_etiqueta_pista.visible = true
	_resaltados = []
	var tablero: Array = _estado["tablero"]
	var n: int = int(_estado["reglas"]["tamano"])
	for fila in range(n):
		for columna in range(n):
			var pieza: int = tablero[Motor.indice(fila, columna, n)]
			if pieza != Motor.VACIA and Motor.jugador_de_pieza(pieza) == Motor.BLANCAS:
				_resaltados.append(Vector2i(fila, columna))
	queue_redraw()


func _al_animacion_saltada() -> void:
	# Un toque salta la animacion; el evento de raton emulado que
	# sigue al toque no debe seleccionar una pieza.
	# 600 ms (antes 250): el toque y su raton emulado llegan en
	# iteraciones separadas y en headless la diferencia medida es de
	# ~210 ms; con 250 la ventana a veces no cubria y el raton
	# emulado saltaba la animacion x12 o seleccionaba una pieza.
	# En el telefono la diferencia es de un frame, asi que 600 ms
	# no se nota al jugar.
	_ignorar_clics_hasta = Time.get_ticks_msec() + 600


func _al_cambiar_variante(indice: int) -> void:
	var id: String = _selector_variante.get_item_metadata(indice)
	_nueva_partida(id)


func _al_nueva_partida() -> void:
	# "Volver a jugar" (pausa, solo al terminar): misma variante y
	# mismo oponente, con la partida reseteada.
	_partida_terminada = false
	_resultado_final = ""
	_cerrar_pausa(false)
	_nueva_partida(_variante_id, _oponente)


func _al_rendirse() -> void:
	# Rendirse es perder: se marca derrota sin animacion de derrota
	# y se abre la pausa con el resultado (el tablero queda como
	# estaba, no se reinicia).
	if _estado.is_empty() or _fin_procesado:
		return
	_fin_procesado = true
	_partida_terminada = true
	_resultado_final = Idioma.T("Te has rendido. Ganan las negras.")
	_audio.reproducir("derrota")
	_etiqueta_estado.text = _resultado_final
	_refrescar_panel()
	_etiqueta_estado.text = _resultado_final
	queue_redraw()
	_abrir_pausa()


func _al_mapa() -> void:
	# El boton "Mapa del mundo" ya no destruye el tablero: abre el
	# minimapa encima y la partida sigue viva al cerrarlo.
	if _minimapa != null:
		return
	if _dialogos != null and _dialogos.esta_activa():
		return
	_minimapa = Minimapa.abrir_desde(self, String(_oponente.get("region_id", _variante_id)))
	_minimapa_abierto = true
	_minimapa.region_elegida.connect(_al_region_elegida_desde_combate)
	_minimapa.cerrado.connect(_al_cerrar_minimapa)


func _al_region_elegida_desde_combate(id_region: String) -> void:
	# Entrar en una region abandona la partida libre en curso, igual
	# que antes al ir al mundo; el destino viaja en el carrier.
	EstadoJuego.region_destino = id_region
	get_tree().change_scene_to_file("res://escenas/mapa_region.tscn")


func _al_cerrar_minimapa() -> void:
	_minimapa = null
	_minimapa_abierto = false
	if not _estado.is_empty() and Motor.estado_partida(_estado) == Motor.EN_CURSO and int(_estado["turno"]) == Motor.NEGRAS:
		_jugar_rival_si_toca()


func _texto_sonido() -> String:
	return Idioma.T("Sonido: no") if _audio.esta_silenciado() else Idioma.T("Sonido: sí")


func _al_sonido() -> void:
	_audio.silenciar(not _audio.esta_silenciado())
	var texto: String = _texto_sonido()
	_boton_sonido.text = texto
	if _boton_sonido_pausa != null:
		_boton_sonido_pausa.text = texto


func _actualizar_layout() -> void:
	var vp: Vector2 = get_viewport_rect().size
	# Tablero limpio y centrado: franja superior de 44 px para el
	# texto flotante "¡×12!" / la pista / "Pensando...", y franja
	# inferior de 64 px para las medallas. Sin panel lateral durante
	# el combate: nada de texto ni botones encima del tablero.
	_lado_tablero = min(vp.y - 44.0 - 64.0 - 2.0 * _margen, vp.x - 2.0 * _margen)
	_origen = Vector2((vp.x - _lado_tablero) * 0.5,
		44.0 + (vp.y - 44.0 - 64.0 - _lado_tablero) * 0.5)
	var n: int = 8
	if not _estado.is_empty():
		n = int(_estado["reglas"]["tamano"])
	_celda = _lado_tablero / float(n)
	_colocar_panel()


func _geometria() -> Dictionary:
	var n: int = 8
	if not _estado.is_empty():
		n = int(_estado["reglas"]["tamano"])
	return {"origen": _origen, "celda": _celda, "tamano": n}


func _centro_casilla(fila: int, columna: int) -> Vector2:
	return _origen + Vector2((float(columna) + 0.5) * _celda, (float(fila) + 0.5) * _celda)


# Numeracion clasica 1-32 (8x8) o 1-50 (10x10) para los textos.
func _casilla_clasica(fila: int, columna: int) -> int:
	var n: int = int(_estado["reglas"]["tamano"])
	return fila * int(n / 2.0) + int(columna / 2.0) + 1


func _sprite_en(casilla: Vector2i) -> AnimatedSprite2D:
	var centro: Vector2 = _centro_casilla(casilla.x, casilla.y)
	for hijo in _piezas_nodo.get_children():
		# Sin el filtro, tras _refrescar_piezas() el primer hijo en
		# esa casilla podia ser el sprite VIEJO (queue_free lo borra
		# al final del frame) y quien lo usaba animaba un nodo
		# condenado: desde v0.2.2 el atacante termina el golpe en la
		# casilla de aterrizaje, asi que el viejo y el nuevo coinciden
		# en posicion y el viejo salia primero (crash en coronacion).
		if hijo is AnimatedSprite2D and not hijo.is_queued_for_deletion() \
				and hijo.position == centro:
			return hijo
	return null


func _sprites_del(jugador: int) -> Array:
	var sprites: Array = []
	var tablero: Array = _estado["tablero"]
	var n: int = int(_estado["reglas"]["tamano"])
	for fila in range(n):
		for columna in range(n):
			var pieza: int = tablero[Motor.indice(fila, columna, n)]
			if pieza != Motor.VACIA and Motor.jugador_de_pieza(pieza) == jugador:
				var s: AnimatedSprite2D = _sprite_en(Vector2i(fila, columna))
				if s != null:
					sprites.append(s)
	return sprites


# ------------------------------------------------------------------
# Interfaz
# ------------------------------------------------------------------

func _construir_ui() -> void:
	_etiqueta_estado = Label.new()
	_etiqueta_estado.add_theme_font_size_override("font_size", 26)
	_etiqueta_estado.add_theme_color_override("font_color", COLOR_TEXTO_UI)
	_etiqueta_estado.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_etiqueta_estado.add_theme_constant_override("outline_size", 6)
	_etiqueta_estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_etiqueta_estado.visible = false
	add_child(_etiqueta_estado)

	_etiqueta_oponente = Label.new()
	_etiqueta_oponente.add_theme_font_size_override("font_size", 22)
	_etiqueta_oponente.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	_etiqueta_oponente.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_etiqueta_oponente.add_theme_constant_override("outline_size", 6)
	_etiqueta_oponente.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_etiqueta_oponente.visible = false
	add_child(_etiqueta_oponente)

	_etiqueta_ballot = Label.new()
	_etiqueta_ballot.add_theme_font_size_override("font_size", 20)
	_etiqueta_ballot.add_theme_color_override("font_color", Color(0.8, 0.9, 1.0))
	_etiqueta_ballot.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_etiqueta_ballot.add_theme_constant_override("outline_size", 6)
	_etiqueta_ballot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_etiqueta_ballot.visible = false
	add_child(_etiqueta_ballot)

	# Panel lateral OCULTO durante el combate (v0.2.1): el tablero
	# ocupa la pantalla, limpio, sin texto ni botones encima. Los
	# nodos se conservan (ocultos) porque _refrescar_panel escribe
	# en ellos y la pausa copia el estado desde ahi; las acciones
	# (rendirse, mapa, sonido) viven en el menu de pausa. El boton
	# "Nueva partida" ya no existe: una partida nueva se empieza
	# desde el menu principal (o con "Volver a jugar" en la pausa,
	# solo al terminar). Las medallas si se usan en combate: van en
	# una fila abajo del tablero, fuera de el.
	_etiqueta_medallas = Label.new()
	_etiqueta_medallas.add_theme_font_size_override("font_size", 20)
	_etiqueta_medallas.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	_etiqueta_medallas.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_etiqueta_medallas.add_theme_constant_override("outline_size", 6)
	_etiqueta_medallas.text = Idioma.T("Medallas (un uso por combate):")
	_etiqueta_medallas.visible = false
	add_child(_etiqueta_medallas)

	_contenedor_medallas = HBoxContainer.new()
	_contenedor_medallas.add_theme_constant_override("separation", 12)
	_contenedor_medallas.visible = false
	add_child(_contenedor_medallas)

	_selector_variante = OptionButton.new()
	_selector_variante.add_theme_font_size_override("font_size", 22)
	for id in ["espana", "rusia", "italia", "brasil", "internacional"]:
		var nombre: String = Idioma.T(DatosDialogos.nombre_region(id))
		var indice: int = _selector_variante.item_count
		_selector_variante.add_item(nombre, indice)
		_selector_variante.set_item_metadata(indice, id)
	_selector_variante.selected = 0
	_selector_variante.item_selected.connect(_al_cambiar_variante)
	_selector_variante.visible = false
	add_child(_selector_variante)

	# Botones del panel lateral: existen (ocultos) para que el codigo
	# que los busca por meta no rompa, pero no se ven ni se pulsan
	# durante el combate; sus acciones viven en el menu de pausa.
	var boton_rendirse := Button.new()
	boton_rendirse.text = Idioma.T("Rendirse")
	boton_rendirse.add_theme_font_size_override("font_size", 22)
	boton_rendirse.pressed.connect(_al_rendirse)
	boton_rendirse.visible = false
	add_child(boton_rendirse)
	boton_rendirse.set_meta("es_boton_rendirse", true)

	var boton_mapa := Button.new()
	boton_mapa.text = Idioma.T("Mapa del mundo")
	boton_mapa.add_theme_font_size_override("font_size", 22)
	boton_mapa.pressed.connect(_al_mapa)
	boton_mapa.visible = false
	add_child(boton_mapa)
	boton_mapa.set_meta("es_boton_mapa", true)

	_boton_sonido = Button.new()
	_boton_sonido.text = Idioma.T("Sonido: sí")
	_boton_sonido.add_theme_font_size_override("font_size", 22)
	_boton_sonido.pressed.connect(_al_sonido)
	_boton_sonido.visible = false
	add_child(_boton_sonido)
	_boton_sonido.set_meta("es_boton_sonido", true)

	# Boton de pausa (el unico boton sobre el tablero): esquina
	# superior derecha, en la franja de 44 px, fuera del tablero.
	_boton_pausa = Button.new()
	_boton_pausa.text = "⏸"
	_boton_pausa.add_theme_font_size_override("font_size", 26)
	_boton_pausa.pressed.connect(_abrir_pausa)
	_boton_pausa.set_meta("es_boton_pausa", true)
	_capa_ui.add_child(_boton_pausa)

	# Indicador "Pensando..." (con puntos animados): en la franja
	# superior, centrado; solo mientras el jefe calcula su jugada.
	_etiqueta_pensando = Label.new()
	_etiqueta_pensando.text = Idioma.T("Pensando")
	_etiqueta_pensando.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_etiqueta_pensando.add_theme_font_size_override("font_size", 24)
	_etiqueta_pensando.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	_etiqueta_pensando.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_etiqueta_pensando.add_theme_constant_override("outline_size", 8)
	_etiqueta_pensando.visible = false
	_capa_ui.add_child(_etiqueta_pensando)

	# Pista del primer movimiento: vive en la capa de UI, en la
	# franja superior del tablero (reservada para "¡×12!" solo
	# durante la intro), para no tapar ninguna pieza.
	_etiqueta_pista = Label.new()
	_etiqueta_pista.text = Idioma.T("Toca una de tus piezas blancas")
	_etiqueta_pista.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_etiqueta_pista.add_theme_font_size_override("font_size", 28)
	_etiqueta_pista.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	_etiqueta_pista.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_etiqueta_pista.add_theme_constant_override("outline_size", 8)
	_etiqueta_pista.visible = false
	_capa_ui.add_child(_etiqueta_pista)


func _colocar_panel() -> void:
	# El panel lateral ya no se coloca: sus nodos estan ocultos.
	# Solo se colocan lo que se ve durante el combate: la fila de
	# medallas (abajo del tablero), la pista del primer movimiento
	# (franja superior), el boton de pausa y el "Pensando...".
	var vp: Vector2 = get_viewport_rect().size
	if _contenedor_medallas != null:
		var n_medallas: int = _contenedor_medallas.get_child_count()
		_contenedor_medallas.visible = n_medallas > 0
		if n_medallas > 0:
			var ancho: float = min(vp.x - 32.0, n_medallas * 216.0)
			_contenedor_medallas.position = Vector2((vp.x - ancho) * 0.5, vp.y - 58.0)
			_contenedor_medallas.size = Vector2(ancho, 48.0)
	if _boton_pausa != null:
		_boton_pausa.position = Vector2(vp.x - 60.0, 4.0)
		_boton_pausa.size = Vector2(48, 40)
	if _etiqueta_pensando != null:
		_etiqueta_pensando.position = Vector2(0, 6.0)
		_etiqueta_pensando.size = Vector2(vp.x - 140.0, 36.0)
	if _etiqueta_pista != null:
		# Franja superior del tablero: durante la intro la ocupa el
		# texto "¡×12!"; al terminar, la pista del primer movimiento.
		_etiqueta_pista.position = Vector2(_origen.x, 6.0)
		_etiqueta_pista.size = Vector2(_lado_tablero, 36.0)
	if _pausa != null and _pausa.visible:
		_actualizar_layout_pausa()


func _actualizar_layout_pausa() -> void:
	var vp: Vector2 = get_viewport_rect().size
	var panel: PanelContainer = _pausa.get_node_or_null("PanelPausa")
	if panel != null:
		panel.position = Vector2((vp.x - 480.0) / 2.0, (vp.y - 560.0) / 2.0)
		panel.size = Vector2(480, 560)


func _construir_botones_medalla() -> void:
	if _contenedor_medallas == null:
		return
	for hijo in _contenedor_medallas.get_children():
		hijo.queue_free()
	var medallas: PackedStringArray = _datos.get("medallas", PackedStringArray())
	for id_medalla in medallas:
		var boton := Button.new()
		boton.text = Idioma.T(String(NOMBRES_BONUS.get(id_medalla, id_medalla)))
		boton.add_theme_font_size_override("font_size", 20)
		boton.custom_minimum_size = Vector2(200, 44)
		boton.pressed.connect(_al_bonus.bind(id_medalla))
		_contenedor_medallas.add_child(boton)
	_colocar_panel()


func _al_bonus(id_medalla: String) -> void:
	if _estado.is_empty() or Motor.estado_partida(_estado) != Motor.EN_CURSO:
		return
	if _secuencia_en_curso or _ia_pensando or _animador.esta_animando():
		return
	if not EncuentroJefe.bonus_disponible(_estado_bonus, id_medalla):
		_etiqueta_estado.text = Idioma.T("Esa medalla ya se usó en este combate.")
		return
	EncuentroJefe.gastar_bonus(_estado_bonus, id_medalla)
	_aplicar_bonus(id_medalla)
	_construir_botones_medalla()
	queue_redraw()


# Bonus de medalla: solo ayudas de informacion (mecanicas.md §2.3).
# Nunca dan jugadas ilegales ni informacion oculta.
func _aplicar_bonus(id_medalla: String) -> void:
	match id_medalla:
		"olivar":
			# Puente firme: resalta las dos casillas del puente.
			var n: int = int(_estado["reglas"]["tamano"])
			var fila: int = n - 1
			var oscuras: Array = []
			for col in range(n):
				if Motor.es_oscura(fila, col):
					oscuras.append(col)
			_resaltados = [Vector2i(fila, oscuras[1]), Vector2i(fila, oscuras[3])]
			_etiqueta_estado.text = Idioma.T("Puente firme: tu puente está en %d y %d. No lo rompas sin pensar.", [
				_casilla_clasica(fila, oscuras[1]), _casilla_clasica(fila, oscuras[3])])
		"lobo":
			# Aullido: avisa de las capturas que el rival TIENE ahora.
			var clon: Dictionary = Motor.clonar_estado(_estado)
			clon["turno"] = Motor.NEGRAS
			var caps: Array = []
			for j in Motor.jugadas_legales(clon):
				if not (j["capturadas"] as Array).is_empty():
					caps.append("%d-%d" % [
						_casilla_clasica(j["desde"].x, j["desde"].y),
						_casilla_clasica(j["hasta"].x, j["hasta"].y)])
			if caps.is_empty():
				_etiqueta_estado.text = Idioma.T("Aullido: el rival no tiene capturas forzadas ahora.")
			else:
				_etiqueta_estado.text = Idioma.T("Aullido: el rival deberá capturar: %s.", [", ".join(caps)])
		"columna":
			# Muralla: resalta los destinos seguros (donde la ficha
			# que llega no puede ser capturada en la siguiente jugada).
			_resaltados = []
			for j in Motor.jugadas_legales(_estado):
				if not (j["capturadas"] as Array).is_empty():
					continue
				var tras: Dictionary = Motor.aplicar_jugada(Motor.clonar_estado(_estado), j)
				tras["turno"] = Motor.NEGRAS
				var segura := true
				for rj in Motor.jugadas_legales(tras):
					if (rj["capturadas"] as Array).has(j["hasta"]):
						segura = false
						break
				if segura:
					_resaltados.append(j["hasta"])
			_etiqueta_estado.text = Idioma.T("Muralla: %d destinos seguros marcados en dorado.", [_resaltados.size()])
		"cafe":
			# Tempo: busca una jugada de espera (tranquila, sin coronar
			# y sin mover una ficha de la última fila).
			_resaltados = []
			var n2: int = int(_estado["reglas"]["tamano"])
			for j in Motor.jugadas_legales(_estado):
				if not (j["capturadas"] as Array).is_empty():
					continue
				if bool(j["corona"]):
					continue
				if int(j["desde"].x) == n2 - 1:
					continue
				_resaltados = [j["hasta"]]
				_etiqueta_estado.text = Idioma.T("Tempo: jugada de espera marcada en %d.", [_casilla_clasica(j["hasta"].x, j["hasta"].y)])
				return
			_etiqueta_estado.text = Idioma.T("Tempo: no hay jugada de espera clara ahora.")
		"corona":
			_etiqueta_estado.text = Idioma.T("¡Campeón del Mundo! La corona brilla sobre el tablero.")
		_:
			_etiqueta_estado.text = Idioma.T("Bonus usado.")


# ------------------------------------------------------------------
# Menu de pausa (v0.2.1)
# ------------------------------------------------------------------
# El panel lateral ya no existe durante el combate: un solo boton
# pequeno de pausa (arriba a la derecha) abre este menu, que es el
# unico sitio con Rendirse / Mapa del mundo / Sonido / Salir. El
# menu solo aparece en pausa, nunca durante la batalla: mientras
# esta abierto no se mueve pieza ni juega la IA.

func _construir_pausa() -> void:
	_pausa = Control.new()
	_pausa.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pausa.visible = false
	_capa_ui.add_child(_pausa)

	var fondo := ColorRect.new()
	fondo.color = Color(0, 0, 0, 0.6)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	_pausa.add_child(fondo)

	var panel := PanelContainer.new()
	panel.name = "PanelPausa"
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.09, 0.08, 0.12, 0.97)
	estilo.border_color = COLOR_MARCO_UI
	estilo.set_border_width_all(3)
	estilo.set_corner_radius_all(10)
	estilo.content_margin_left = 24
	estilo.content_margin_right = 24
	estilo.content_margin_top = 20
	estilo.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", estilo)
	_pausa.add_child(panel)

	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 12)
	panel.add_child(columna)

	var titulo := Label.new()
	_titulo_pausa = titulo
	titulo.text = Idioma.T("Pausa")
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 32)
	titulo.add_theme_color_override("font_color", COLOR_TEXTO_UI)
	columna.add_child(titulo)

	_etiqueta_pausa_estado = Label.new()
	_etiqueta_pausa_estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_etiqueta_pausa_estado.add_theme_font_size_override("font_size", 20)
	_etiqueta_pausa_estado.add_theme_color_override("font_color", COLOR_TEXTO_UI)
	columna.add_child(_etiqueta_pausa_estado)

	_etiqueta_pausa_resultado = Label.new()
	_etiqueta_pausa_resultado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_etiqueta_pausa_resultado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_etiqueta_pausa_resultado.add_theme_font_size_override("font_size", 24)
	_etiqueta_pausa_resultado.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	_etiqueta_pausa_resultado.visible = false
	columna.add_child(_etiqueta_pausa_resultado)

	_boton_volver_jugar = _boton_pausa_opcion(columna, Idioma.T("Volver a jugar"))
	_boton_volver_jugar.pressed.connect(_al_nueva_partida)
	_boton_volver_jugar.visible = false

	_boton_reanudar_pausa = _boton_pausa_opcion(columna, Idioma.T("Reanudar"))
	_boton_reanudar_pausa.pressed.connect(_cerrar_pausa)

	_boton_rendirse_pausa = _boton_pausa_opcion(columna, Idioma.T("Rendirse"))
	_boton_rendirse_pausa.pressed.connect(_al_rendirse)

	_boton_mapa_pausa = _boton_pausa_opcion(columna, Idioma.T("Mapa del mundo"))
	_boton_mapa_pausa.pressed.connect(_al_mapa_desde_pausa)

	_boton_sonido_pausa = _boton_pausa_opcion(columna, Idioma.T("Sonido: sí"))
	_boton_sonido_pausa.pressed.connect(_al_sonido)

	_boton_salir_pausa = _boton_pausa_opcion(columna, Idioma.T("Salir al menú"))
	_boton_salir_pausa.pressed.connect(_al_salir_menu)

	# Selector de idioma en la pausa: cambia sin salir de la partida.
	# Dos botones con el nombre de cada idioma; el activo va deshabilitado.
	_fila_idioma_pausa = HBoxContainer.new()
	_fila_idioma_pausa.add_theme_constant_override("separation", 16)
	columna.add_child(_fila_idioma_pausa)
	_boton_es_pausa = Button.new()
	_boton_es_pausa.text = Idioma.T("Español")
	_boton_es_pausa.add_theme_font_size_override("font_size", 22)
	_boton_es_pausa.custom_minimum_size = Vector2(0, 52)
	_boton_es_pausa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boton_es_pausa.pressed.connect(_al_idioma_es_pausa)
	_fila_idioma_pausa.add_child(_boton_es_pausa)
	_boton_en_pausa = Button.new()
	_boton_en_pausa.text = Idioma.T("English")
	_boton_en_pausa.add_theme_font_size_override("font_size", 22)
	_boton_en_pausa.custom_minimum_size = Vector2(0, 52)
	_boton_en_pausa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boton_en_pausa.pressed.connect(_al_idioma_en_pausa)
	_fila_idioma_pausa.add_child(_boton_en_pausa)
	_actualizar_botones_idioma_pausa()


func _al_idioma_es_pausa() -> void:
	Idioma.cambiar("es")
	_refrescar_textos()


func _al_idioma_en_pausa() -> void:
	Idioma.cambiar("en")
	_refrescar_textos()


func _actualizar_botones_idioma_pausa() -> void:
	if _boton_es_pausa != null:
		_boton_es_pausa.disabled = Idioma.idioma() == "es"
	if _boton_en_pausa != null:
		_boton_en_pausa.disabled = Idioma.idioma() == "en"


# Redibuja todos los textos visibles del combate en el idioma actual
# (se llama al cambiar el idioma desde la pausa).
func _refrescar_textos() -> void:
	_etiqueta_medallas.text = Idioma.T("Medallas (un uso por combate):")
	if _etiqueta_pista != null:
		_etiqueta_pista.text = Idioma.T("Toca una de tus piezas blancas")
	if _etiqueta_pensando != null and _etiqueta_pensando.visible:
		_etiqueta_pensando.text = Idioma.T("Pensando") + ".".repeat(_pensando_puntos)
	if _boton_sonido != null:
		_boton_sonido.text = _texto_sonido()
	if _titulo_pausa != null:
		_titulo_pausa.text = Idioma.T("Pausa")
	if _boton_volver_jugar != null:
		_boton_volver_jugar.text = Idioma.T("Volver a jugar")
	if _boton_reanudar_pausa != null:
		_boton_reanudar_pausa.text = Idioma.T("Reanudar")
	if _boton_rendirse_pausa != null:
		_boton_rendirse_pausa.text = Idioma.T("Rendirse")
	if _boton_mapa_pausa != null:
		_boton_mapa_pausa.text = Idioma.T("Mapa del mundo")
	if _boton_sonido_pausa != null:
		_boton_sonido_pausa.text = _texto_sonido()
	if _boton_salir_pausa != null:
		_boton_salir_pausa.text = Idioma.T("Salir al menú")
	_actualizar_botones_idioma_pausa()
	_construir_botones_medalla()
	_refrescar_panel()
	_refrescar_pausa()


func _boton_pausa_opcion(padre: Control, texto: String) -> Button:
	var boton := Button.new()
	boton.text = texto
	boton.add_theme_font_size_override("font_size", 22)
	boton.custom_minimum_size = Vector2(0, 52)
	padre.add_child(boton)
	return boton


func _abrir_pausa() -> void:
	if _pausa_abierta:
		_refrescar_pausa()
		return
	if _cinematica_activa != null:
		return
	if _dialogos != null and _dialogos.esta_activa():
		return
	_pausa_abierta = true
	_refrescar_pausa()
	_pausa.visible = true
	_actualizar_layout_pausa()


func _refrescar_pausa() -> void:
	_refrescar_panel()
	_etiqueta_pausa_estado.text = _etiqueta_estado.text
	if _partida_terminada:
		_etiqueta_pausa_resultado.text = _resultado_final
		_etiqueta_pausa_resultado.visible = true
		_boton_volver_jugar.visible = true
		_boton_rendirse_pausa.visible = false
	else:
		_etiqueta_pausa_resultado.visible = false
		_boton_volver_jugar.visible = false
		_boton_rendirse_pausa.visible = true


func _cerrar_pausa(redisparar_rival: bool = true) -> void:
	if not _pausa_abierta:
		return
	_pausa.visible = false
	_pausa_abierta = false
	if redisparar_rival and not _estado.is_empty() and Motor.estado_partida(_estado) == Motor.EN_CURSO and int(_estado["turno"]) == Motor.NEGRAS:
		_jugar_rival_si_toca()


func _al_mapa_desde_pausa() -> void:
	_cerrar_pausa(false)
	_al_mapa()


func _al_salir_menu() -> void:
	get_tree().change_scene_to_file("res://escenas/menu_principal.tscn")


# ------------------------------------------------------------------
# Indicador "Pensando..."
# ------------------------------------------------------------------

func _mostrar_pensando() -> void:
	if _etiqueta_pensando == null:
		return
	_pensando_puntos = 0
	_pensando_tiempo = 0.0
	_etiqueta_pensando.text = Idioma.T("Pensando")
	_etiqueta_pensando.visible = true


func _ocultar_pensando() -> void:
	if _etiqueta_pensando != null:
		_etiqueta_pensando.visible = false


func _process(delta: float) -> void:
	if _etiqueta_pensando != null and _etiqueta_pensando.visible:
		_pensando_tiempo += delta
		if _pensando_tiempo >= 0.4:
			_pensando_tiempo = 0.0
			_pensando_puntos = (_pensando_puntos + 1) % 4
			_etiqueta_pensando.text = Idioma.T("Pensando") + ".".repeat(_pensando_puntos)


func _refrescar_panel() -> void:
	if _estado.is_empty():
		return
	var resultado: String = Motor.estado_partida(_estado)
	var blancas: int = Motor.contar_piezas(_estado, Motor.BLANCAS)
	var negras: int = Motor.contar_piezas(_estado, Motor.NEGRAS)
	var turno: String = Idioma.T("Tú (blancas)") if int(_estado["turno"]) == Motor.BLANCAS else Idioma.T("Rival (negras)")
	if not _oponente.is_empty():
		_etiqueta_oponente.text = Idioma.T("Rival: %s", [Idioma.T(String(_oponente.get("oponente_nombre", "")))])
		_selector_variante.disabled = true
	else:
		_etiqueta_oponente.text = Idioma.T("Partida libre: rival entrenador")
		_selector_variante.disabled = false
	if not _ballot_jugadas.is_empty():
		var textos: Array = []
		for j in _ballot_jugadas:
			textos.append("%d-%d" % [
				_casilla_clasica(j["desde"].x, j["desde"].y),
				_casilla_clasica(j["hasta"].x, j["hasta"].y)])
		_etiqueta_ballot.text = Idioma.T("Sorteo del Sumo Sacerdote: %s", [", ".join(textos)])
	else:
		_etiqueta_ballot.text = ""
	match resultado:
		Motor.EN_CURSO:
			_etiqueta_estado.text = Idioma.T("Turno: %s · Tú %d · Rival %d", [turno, blancas, negras])
		Motor.GANA_BLANCAS:
			_etiqueta_estado.text = Idioma.T("¡Victoria! Ganan las blancas.")
			if not _resultado_sonado:
				_resultado_sonado = true
				_audio.reproducir("victoria")
		Motor.GANA_NEGRAS:
			_etiqueta_estado.text = Idioma.T("Derrota. Ganan las negras.")
			if not _resultado_sonado:
				_resultado_sonado = true
				_audio.reproducir("derrota")
		Motor.TABLAS:
			_etiqueta_estado.text = Idioma.T("Tablas. Nadie gana.")
			if not _resultado_sonado:
				_resultado_sonado = true
				_audio.reproducir("derrota")


func _refrescar_piezas() -> void:
	for hijo in _piezas_nodo.get_children():
		hijo.queue_free()
	if _estado.is_empty():
		return
	var tablero: Array = _estado["tablero"]
	var n: int = int(_estado["reglas"]["tamano"])
	for fila in range(n):
		for columna in range(n):
			var pieza: int = tablero[Motor.indice(fila, columna, n)]
			if pieza == Motor.VACIA:
				continue
			var sprite := AnimatedSprite2D.new()
			if Motor.es_blanca_pieza(pieza):
				sprite.sprite_frames = _frames_blancas
			else:
				sprite.sprite_frames = _frames_negras
			sprite.play("idle")
			sprite.position = _centro_casilla(fila, columna)
			sprite.scale = Vector2(_celda * 0.8 / 32.0, _celda * 0.8 / 32.0)
			if Motor.es_rey_pieza(pieza):
				sprite.modulate = COLOR_REY
			_piezas_nodo.add_child(sprite)


func _draw() -> void:
	if _estado.is_empty() or _celda <= 0.0:
		return
	Tableros.dibujar_tablero(self, _paleta, _origen, _celda, get_viewport_rect().size)
	if _estado.has("ultima_jugada"):
		var ultima: Dictionary = _estado["ultima_jugada"]
		_marcar_casilla(ultima["desde"], _paleta["ultima"])
		_marcar_casilla(ultima["hasta"], _paleta["ultima"])
	if _seleccion.x >= 0:
		_marcar_casilla(_seleccion, _paleta["seleccion"])
		for destino in _destinos:
			var centro: Vector2 = _centro_casilla(destino.x, destino.y)
			draw_circle(centro, _celda * 0.18, _paleta["destino"])
	for r in _resaltados:
		var centro_r: Vector2 = _centro_casilla(r.x, r.y)
		draw_arc(centro_r, _celda * 0.32, 0.0, TAU, 48, Color(1.0, 0.84, 0.25), 4.0)


func _marcar_casilla(casilla: Vector2i, tinte: Color) -> void:
	var rect := Rect2(_origen + Vector2(casilla.y * _celda, casilla.x * _celda), Vector2(_celda, _celda))
	draw_rect(rect, tinte)


func _unhandled_input(evento: InputEvent) -> void:
	# Ventana anti-doble-evento: tras saltar una animacion o cerrar
	# un dialogo, el raton emulado del toque no debe actuar.
	if Time.get_ticks_msec() < _ignorar_clics_hasta:
		return
	# Mientras hay una cinematica activa, main no recibe entradas.
	if _cinematica_activa != null:
		return
	if evento is InputEventMouseButton:
		var raton: InputEventMouseButton = evento
		if raton.button_index == MOUSE_BUTTON_LEFT and raton.pressed:
			_clic_en(raton.position)
	elif evento is InputEventScreenTouch:
		var toque: InputEventScreenTouch = evento
		if toque.pressed:
			_clic_en(toque.position)


func _clic_en(pos: Vector2) -> void:
	if _estado.is_empty():
		return
	if _cinematica_activa != null:
		return
	if _minimapa != null or _pausa_abierta:
		return
	if _animador.esta_animando():
		_animador.saltar()
		return
	if _dialogos != null and _dialogos.esta_activa():
		return
	if _secuencia_en_curso or _ia_pensando:
		return
	if Motor.estado_partida(_estado) != Motor.EN_CURSO:
		return
	if int(_estado["turno"]) != Motor.BLANCAS:
		return
	if _dialogos != null and _dialogos.esta_activa():
		return
	if _secuencia_en_curso or _ia_pensando:
		return
	if Motor.estado_partida(_estado) != Motor.EN_CURSO:
		return
	if int(_estado["turno"]) != Motor.BLANCAS:
		return
	var n: int = int(_estado["reglas"]["tamano"])
	var casilla := Vector2i(
		int((pos.y - _origen.y) / _celda),
		int((pos.x - _origen.x) / _celda))
	if casilla.x < 0 or casilla.y < 0 or casilla.x >= n or casilla.y >= n:
		return
	var pieza: int = _estado["tablero"][Motor.indice(casilla.x, casilla.y, n)]
	if _seleccion.x >= 0 and _destinos.has(casilla):
		for jugada in Motor.jugadas_legales(_estado):
			if jugada["desde"] == _seleccion and jugada["hasta"] == casilla:
				_jugar_movimiento(jugada)
				return
		return
	if pieza != Motor.VACIA and Motor.jugador_de_pieza(pieza) == Motor.BLANCAS:
		_seleccion = casilla
		_audio.reproducir("clic")
		_destinos = []
		for jugada in Motor.jugadas_legales(_estado):
			if jugada["desde"] == casilla and not _destinos.has(jugada["hasta"]):
				_destinos.append(jugada["hasta"])
		queue_redraw()
	else:
		_seleccion = Vector2i(-1, -1)
		_destinos = []
		queue_redraw()


func _jugar_movimiento(jugada: Dictionary) -> void:
	# Primer movimiento del jugador: se apaga la pista.
	_pista_activa = false
	if _etiqueta_pista != null:
		_etiqueta_pista.visible = false
	_tras_jugada(jugada)


func _texto_cadena(golpe: int, total: int) -> String:
	# Contador de cadena (v0.2.2): acompaña cada golpe de una cadena
	# sin tapar el tablero (el texto va arriba, ver
	# animaciones._texto_flotante). En captura simple no hay texto.
	if total < 2:
		return ""
	match golpe:
		1:
			return Idioma.T("¡PRIMER GOLPE!")
		2:
			return Idioma.T("¡DOBLE CORTE!")
		3:
			return Idioma.T("¡TRIPLE CORTE!")
		_:
			return Idioma.T("¡GOLPE ×%d!", [golpe])


func _tras_jugada(jugada: Dictionary) -> void:
	_secuencia_en_curso = true
	var capturadas: Array = jugada["capturadas"]
	var ruta: Array = jugada.get("ruta", [])
	var atacante: AnimatedSprite2D = _sprite_en(jugada["desde"])
	var es_blanca_atacante: bool = int(_estado["turno"]) == Motor.BLANCAS
	_estado = Motor.aplicar_jugada(_estado, jugada)
	if not capturadas.is_empty():
		if capturadas.size() > 1:
			_audio.reproducir("multisalto")
		else:
			_audio.reproducir("captura")
		# Cada captura de la cadena es su propio golpe completo
		# (v0.2.2): el atacante embiste desde su casilla actual y
		# aterriza en la casilla de la ruta; entre golpe y golpe hay
		# una pausa breve para que la cadena se lea golpe a golpe.
		var desde: Vector2i = jugada["desde"]
		var hasta: Vector2i = jugada["hasta"]
		var pos_origen: Vector2 = _centro_casilla(desde.x, desde.y)
		for i in range(capturadas.size()):
			var cap: Vector2i = capturadas[i]
			var s: AnimatedSprite2D = _sprite_en(cap)
			var destino: Vector2 = _centro_casilla(hasta.x, hasta.y)
			if i < ruta.size():
				var casilla_ruta: Vector2i = ruta[i]
				destino = _centro_casilla(casilla_ruta.x, casilla_ruta.y)
			if s != null and atacante != null:
				_animador.animar_captura(self, s, atacante, Callable(), {
					"origen": pos_origen, "destino": destino,
					"es_blanca": es_blanca_atacante,
					"texto": _texto_cadena(i + 1, capturadas.size()),
					"geometria": _geometria()})
				await _animador.captura_terminada
			pos_origen = destino
			if i < capturadas.size() - 1:
				await get_tree().create_timer(T_PAUSA_ENTRE_GOLPES).timeout
	elif bool(jugada["corona"]):
		_audio.reproducir("coronacion")
	else:
		_audio.reproducir("mover")
	_refrescar_piezas()
	if bool(jugada["corona"]):
		var s2: AnimatedSprite2D = _sprite_en(jugada["hasta"])
		if s2 != null:
			_animador.animar_coronacion(self, s2, _geometria(), Callable(), false)
			await _animador.coronacion_terminada
	_seleccion = Vector2i(-1, -1)
	_destinos = []
	_resaltados = []
	_refrescar_panel()
	queue_redraw()
	_secuencia_en_curso = false
	var resultado: String = Motor.estado_partida(_estado)
	if resultado != Motor.EN_CURSO and not _fin_procesado:
		_fin_procesado = true
		await _al_terminar_partida(resultado)
	elif resultado == Motor.EN_CURSO and int(_estado["turno"]) == Motor.NEGRAS:
		_jugar_rival_si_toca()


func _jugar_rival_si_toca() -> void:
	if _estado.is_empty() or _ia_pensando:
		return
	if Motor.estado_partida(_estado) != Motor.EN_CURSO:
		return
	if int(_estado["turno"]) != Motor.NEGRAS:
		return
	# La IA no mueve con el minimapa o la pausa abiertos: se vuelve
	# a intentar al cerrarlos (_al_cerrar_minimapa / _cerrar_pausa).
	if _minimapa_abierto or _pausa_abierta:
		return
	_ia_pensando = true
	# Con el tope de 12 s el jefe puede tardar hasta 12 s pensando:
	# se avisa con "Pensando..." (puntos animados en _process).
	if String(_oponente.get("nivel", "entrenador")) == "jefe":
		_mostrar_pensando()
	await get_tree().create_timer(0.5).timeout
	if _minimapa_abierto or _pausa_abierta:
		_ia_pensando = false
		_ocultar_pensando()
		return
	if _estado.is_empty() or Motor.estado_partida(_estado) != Motor.EN_CURSO:
		_ia_pensando = false
		_ocultar_pensando()
		return
	var nivel: String = String(_oponente.get("nivel", "entrenador"))
	var estilo: String = String(_oponente.get("estilo", "bookkeeper"))
	var jugada: Dictionary = IA.jugada_rival(_estado, nivel, estilo)
	_ia_pensando = false
	_ocultar_pensando()
	if jugada.is_empty():
		return
	_tras_jugada(jugada)


func _al_terminar_partida(resultado: String) -> void:
	# Derrota: las copias del perdedor se desvanecen en orden inverso.
	if resultado != Motor.TABLAS:
		var perdedor: int = Motor.BLANCAS if resultado == Motor.GANA_NEGRAS else Motor.NEGRAS
		var sprites: Array = _sprites_del(perdedor)
		if not sprites.is_empty():
			_animador.animar_derrota(self, sprites, Callable())
			await _animador.derrota_terminada
	if resultado != Motor.GANA_BLANCAS or _oponente.is_empty() or bool(_oponente.get("arcade", false)):
		# Derrota, tablas, partida libre o arcade: sin progreso ni
		# ceremonia. El resultado se muestra en el menu de pausa.
		_partida_terminada = true
		match resultado:
			Motor.GANA_BLANCAS:
				_resultado_final = Idioma.T("¡Victoria! Ganan las blancas.")
			Motor.GANA_NEGRAS:
				_resultado_final = Idioma.T("Derrota. Ganan las negras.")
			_:
				_resultado_final = Idioma.T("Tablas. Nadie gana.")
		_refrescar_panel()
		_etiqueta_estado.text = _resultado_final
		_abrir_pausa()
		return
	var region_id: String = String(_oponente.get("region_id", _variante_id))
	var rol: String = String(_oponente.get("rol", ""))
	_datos = Guardado.cargar()
	if rol == "jefe":
		Guardado.marcar_jefe_vencido(_datos, region_id)
		Guardado.marcar_ultima_region(_datos, region_id)
		Guardado.guardar(_datos)
		_estado_bonus = EncuentroJefe.nuevo_estado_bonus(_datos.get("medallas", PackedStringArray()))
		_construir_botones_medalla()
		if region_id == "internacional":
			# La Corona Mundial sigue siendo dialogo (plan §5.4):
			# ninguna cinematica la cubre todavia.
			_mostrar_dialogo(EncuentroJefe.ceremonia_medalla(region_id))
		else:
			# Ceremonia en escena (03): la pausa se abre al
			# terminar la escena (o al cerrar su respaldo).
			_mostrar_cinematica_medalla(region_id)
	else:
		var id_entrenador: String = String(_oponente.get("oponente_id", ""))
		Guardado.marcar_entrenador_vencido(_datos, region_id, id_entrenador)
		Guardado.marcar_ultima_region(_datos, region_id)
		Guardado.guardar(_datos)
		var datos_e: Dictionary = DatosDialogos.entrenador(region_id, id_entrenador)
		if not datos_e.is_empty():
			_mostrar_dialogo({
				"nombre": String(datos_e.get("nombre", "")),
				"retrato": "",
				"paginas": datos_e.get("victoria", []),
			})
	# Victoria con historia: la pausa con el resultado se abre al
	# cerrar el dialogo de ceremonia/victoria (_al_dialogo_terminado).
	_partida_terminada = true
	_resultado_final = Idioma.T("¡Victoria! Ganan las blancas.")
	_refrescar_panel()
	_etiqueta_estado.text = _resultado_final
	if _cinematica_activa == null and (_dialogos == null or not _dialogos.esta_activa()):
		_abrir_pausa()


# ------------------------------------------------------------------
# Dialogos
# ------------------------------------------------------------------

func _mostrar_dialogo(secuencia: Dictionary, tras: Callable = Callable()) -> void:
	if _dialogos == null:
		_dialogos = Dialogos.new()
		# UI de verdad: en un CanvasLayer, no como hija del Node2D.
		_capa_ui.add_child(_dialogos)
		_dialogos.dialogo_terminado.connect(_al_dialogo_terminado)
	_tras_dialogo = tras
	_dialogos.mostrar_secuencia(secuencia)


func _al_dialogo_terminado() -> void:
	if _dialogos != null:
		_dialogos.queue_free()
		_dialogos = null
	# El raton emulado del toque que cerro el dialogo no debe saltar
	# la animacion x12 que arranca ahora (600 ms: ver
	# _al_animacion_saltada; el toque y su raton emulado llegan en
	# iteraciones separadas).
	_ignorar_clics_hasta = Time.get_ticks_msec() + 600
	var tras: Callable = _tras_dialogo
	_tras_dialogo = Callable()
	if tras.is_valid():
		tras.call()
	# Victoria con historia: al cerrar la ceremonia o el dialogo de
	# victoria se abre la pausa con el resultado.
	if _partida_terminada and _resultado_final != "":
		_abrir_pausa()


func _al_redimensionar() -> void:
	_actualizar_layout()
	queue_redraw()
