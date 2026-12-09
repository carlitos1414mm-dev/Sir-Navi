# mapa_region.gd
# El mapa grande de UNA region (40 x 28 tiles): casas, vegetacion,
# objetos y NPCs colocados con los tiles reales de Tiny Tileset.
# El jugador camina con flechas / WASD, con el pad tactil o tocando
# una casilla del suelo. Agua, arboles, casas y cercas bloquean el
# paso; el estanque helado de Rusia si se puede cruzar.
#
# ESCENA RAIZ (v0.2.1): la region ya no es hija del mapa del mundo
# (que ya no existe como escena transitable). Se entra con
# change_scene_to_file("res://escenas/mapa_region.tscn") y la region
# destino viaja en EstadoJuego.region_destino. La region ES la
# anfitriona de sus dialogos y combates (antes lo era mapa_mundo.gd):
# al acercarse a un NPC aparece "!" y el boton de accion; al pulsar:
#   solicitar_dialogo(npc)  -> rol "npc" (NPC inicial y aldeanos)
#   solicitar_combate(npc)  -> rol "entrenador" o "jefe"
# Los aldeanos nuevos (caminantes y estatico) cuentan datos curiosos
# (datos_curiosos.gd) en vez de la leccion del NPC inicial.
# Al pisar la puerta sur (o pulsar "Salir al mapa") se abre el
# MINIMAPA (minimapa.gd) encima de la region; elegir otra region
# cambia de escena con region_destino, y elegir la misma solo cierra.
# La senal salir_al_mundo se conserva por compatibilidad pero ya no
# se emite en el flujo normal (no hay padre que la escuche).
extends Node2D

signal solicitar_dialogo(npc: Dictionary)
signal solicitar_combate(npc: Dictionary)
signal salir_al_mundo(id_region: String)

const Datos = preload("res://scripts/regiones_datos.gd")
const Tiles = preload("res://scripts/mapa_tiles.gd")
const JugadorMapa = preload("res://scripts/jugador_mapa.gd")
const NpcMapa = preload("res://scripts/npc_mapa.gd")
const NpcEntrenamiento = preload("res://scripts/npc_entrenamiento.gd")
const Mariposa = preload("res://scripts/mariposa.gd")
const PadTactil = preload("res://scripts/pad_tactil.gd")
const Dialogos = preload("res://scripts/dialogos.gd")
const DatosDialogos = preload("res://datos/dialogos_datos.gd")
const DatosCuriosos = preload("res://scripts/datos_curiosos.gd")
const EncuentroJefe = preload("res://scripts/encuentro_jefe.gd")
const EstadoJuego = preload("res://scripts/estado_juego.gd")
const Guardado = preload("res://scripts/guardado.gd")
const Minimapa = preload("res://scripts/minimapa.gd")

const ZOOM_CAMARA := 1.5

# Cofre de la mision "Encuentra la caja del abuelo" (v0.2.3,
# plan §4): casilla (7, 20) de Espana, pegada al muro este de la
# casita, en fila con el barril (7, 18) y la caja (7, 19).
const COFRE_CASILLA := Vector2i(7, 20)

@export var region_id := "espana"

var _datos := {}
var _solido := []
var _suelo := []
var _jugador: Node2D
var _npcs := []
var _npcs_entrenamiento := []
var _mariposas := []
var _npc_cercano: Node2D = null
var _npc_hablando: Node2D = null
var _pad: CanvasLayer
var _camara: Camera2D
var _aviso: Label
var _aviso_restante := 0.0
var _objetivo_toque := Vector2i(-1, -1)
var _activo := true
var _saliendo := false
var _estaba_en_salida := false
var _dialogos: Control = null
var _combate_pendiente_npc := {}
var _minimapa: Control = null
# Mision del cofre (solo Espana, solo si la carta no se ha visto).
var _cofre_activo := false
var _cofre_nodo: Node2D = null
var _cofre_cercano := false
var _destello: AnimatedSprite2D = null
var _tween_destello: Tween = null
var _etiqueta_mision: Label = null


func _ready() -> void:
	y_sort_enabled = true
	# Entrada con destino (desde el minimapa): el carrier manda
	# sobre el @export del .tscn.
	if EstadoJuego.region_destino != "":
		region_id = EstadoJuego.region_destino
		EstadoJuego.limpiar_region_destino()
	# Primera entrada a Internacional: la llegada a la capital
	# (escena 04) va ANTES del mapa (plan §5.6.4). El cambio es
	# diferido: _construir() no corre en esta instancia.
	if region_id == "internacional":
		var datos_cap: Dictionary = Guardado.cargar()
		if not bool(datos_cap.get("capital_vista", false)) \
				and Guardado.esta_desbloqueada(datos_cap, "internacional"):
			get_tree().change_scene_to_file("res://escenas/cinematica_escena_04.tscn")
			return
	_construir()
	# Entrar en una region escribe ultima_region: asi "ESTÁS AQUÍ"
	# del minimapa es verdad aunque no se haya ganado ningun combate.
	var datos_g: Dictionary = Guardado.cargar()
	Guardado.marcar_ultima_region(datos_g, region_id)
	Guardado.guardar(datos_g)
	if _cofre_activo:
		mostrar_aviso("Misión: encuentra la caja del abuelo", 4.0)


func _construir() -> void:
	_datos = Datos.datos_region(region_id)
	_generar_suelo()
	_pintar_suelo()
	_colocar_borde()
	_colocar_objetos()
	_colocar_npcs()
	_colocar_entrenamiento()
	_colocar_jugador()
	_colocar_camara()
	_construir_hud()
	solicitar_dialogo.connect(_al_solicitar_dialogo)
	solicitar_combate.connect(_al_solicitar_combate)
	_configurar_mision()


# Mision del cofre (plan §4): el cofre se dibuja siempre en
# Espana; la mision solo esta activa si la carta no se ha visto
# entera. No va en regiones_datos.gd (no es decoracion fija).
func _configurar_mision() -> void:
	if region_id != "espana":
		return
	_cofre_nodo = _colocar_objeto("cofre", COFRE_CASILLA.x, COFRE_CASILLA.y)
	var datos_g: Dictionary = Guardado.cargar()
	_cofre_activo = not bool(datos_g.get("carta_vista", false))
	if _etiqueta_mision != null:
		_etiqueta_mision.visible = _cofre_activo
	if not _cofre_activo:
		return
	_destello = AnimatedSprite2D.new()
	_destello.sprite_frames = _frames_desde_tira("res://assets/fx_status_heal_start.png", 5, 10.0)
	_destello.position = Tiles.centro_objeto("cofre", COFRE_CASILLA.x, COFRE_CASILLA.y) + Vector2(0, -18)
	_destello.modulate = Color(1.0, 0.84, 0.25)
	_destello.z_index = 6
	add_child(_destello)
	_destello.play("loop")
	_tween_destello = create_tween().set_loops()
	_tween_destello.tween_property(_destello, "scale", Vector2(1.35, 1.35), 0.6)
	_tween_destello.tween_property(_destello, "scale", Vector2.ONE, 0.6)


func _abrir_cofre() -> void:
	if not _cofre_activo:
		return
	_cofre_activo = false
	_cofre_cercano = false
	desactivar()
	get_tree().change_scene_to_file("res://escenas/cinematica_escena_01.tscn")


func _generar_suelo() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_datos["semilla"])
	var ancho: int = Datos.REGION_ANCHO
	var alto: int = Datos.REGION_ALTO
	var plaza: Rect2i = _datos["plaza"]
	var estanque: Dictionary = _datos["estanque"]
	for y in range(alto):
		var fila_suelo := []
		var fila_solido := []
		for x in range(ancho):
			var casilla := Vector2i(x, y)
			var tile := _elegir_suelo_base(rng)
			if plaza.has_point(casilla):
				tile = "tierra"
			if not estanque.is_empty() and estanque["rect"].has_point(casilla):
				tile = estanque["tipo"]
			if x == 19 and y >= 7 and y <= 26:
				tile = _datos["camino"]
			# Gradas de la Arena (solo Internacional): rectangulos
			# de suelo de ladrillo, transitables.
			for rect in _datos.get("gradas", []):
				if rect.has_point(casilla):
					tile = "ladrillo"
			fila_suelo.append(tile)
			fila_solido.append(tile == "agua")
		_suelo.append(fila_suelo)
		_solido.append(fila_solido)


func _elegir_suelo_base(rng: RandomNumberGenerator) -> String:
	var pesos: Array = _datos["suelo"]
	var total := 0
	for par in pesos:
		total += int(par[1])
	var tiro: int = rng.randi_range(0, total - 1)
	for par in pesos:
		tiro -= int(par[1])
		if tiro < 0:
			return par[0]
	return pesos[0][0]


func _pintar_suelo() -> void:
	var mapa := TileMap.new()
	mapa.name = "Suelo"
	mapa.tile_set = Tiles.crear_tileset()
	for y in range(Datos.REGION_ALTO):
		for x in range(Datos.REGION_ANCHO):
			var celda: Array = Tiles.celda_de_tile(_suelo[y][x])
			mapa.set_cell(0, Vector2i(x, y), celda[0], celda[1])
	add_child(mapa)


func _marcar_solido(tipo: String, x: int, y: int) -> void:
	if not Datos.OBJETOS_SOLIDOS.has(tipo):
		return
	var tam: Vector2i = Tiles.tamano_objeto(tipo)
	for dy in range(tam.y):
		for dx in range(tam.x):
			_solido[y + dy][x + dx] = true


func _frames_desde_tira(ruta: String, cuadros: int, fps: float) -> SpriteFrames:
	var textura: Texture2D = load(ruta)
	var frames := SpriteFrames.new()
	frames.add_animation("loop")
	frames.set_animation_speed("loop", fps)
	frames.set_animation_loop("loop", true)
	for i in range(cuadros):
		var atlas := AtlasTexture.new()
		atlas.atlas = textura
		atlas.region = Rect2(i * Datos.TAM_TILE, 0, Datos.TAM_TILE, Datos.TAM_TILE)
		frames.add_frame("loop", atlas)
	return frames


func _colocar_objeto(tipo: String, x: int, y: int) -> Node2D:
	# La mariposa no es un objeto estatico: vuela en circulos
	# alrededor de su centro, sin colision.
	if tipo == "mariposa":
		var mariposa: Node2D = Mariposa.new()
		add_child(mariposa)
		mariposa.configurar(Vector2i(x, y))
		_mariposas.append(mariposa)
		return mariposa
	var datos_o: Dictionary = Tiles.datos_objeto(tipo)
	if Tiles.es_animado(tipo):
		# Fogata, antorcha, cofre, moneda, pocion, humo: tira en
		# bucle (mismo patron que npc_mapa.gd::_agregar_tira).
		var anim := AnimatedSprite2D.new()
		anim.sprite_frames = _frames_desde_tira(
			String(datos_o["tira"]), int(datos_o.get("frames", 6)),
			float(datos_o.get("fps", 8.0)))
		anim.position = Tiles.centro_objeto(tipo, x, y)
		if tipo == "humo":
			# El humo sube por encima del tejado.
			anim.z_index = 5
		add_child(anim)
		anim.play("loop")
		_marcar_solido(tipo, x, y)
		return anim
	var sprite := Sprite2D.new()
	sprite.texture = Tiles.textura_objeto(tipo)
	sprite.position = Tiles.centro_objeto(tipo, x, y)
	if datos_o.has("modulate"):
		sprite.modulate = datos_o["modulate"]
	if datos_o.has("escala"):
		sprite.scale = Vector2.ONE * float(datos_o["escala"])
	add_child(sprite)
	_marcar_solido(tipo, x, y)
	return sprite


func _colocar_borde() -> void:
	var borde: String = _datos["borde"]
	if borde == "cerca":
		for x in range(Datos.REGION_ANCHO):
			_colocar_objeto("cerca_h", x, 0)
			if x != 19:
				_colocar_objeto("cerca_h", x, Datos.REGION_ALTO - 1)
		for y in range(1, Datos.REGION_ALTO - 1):
			_colocar_objeto("cerca_v", 0, y)
			_colocar_objeto("cerca_v", Datos.REGION_ANCHO - 1, y)
		_colocar_objeto("poste_cerca", 0, 0)
		_colocar_objeto("poste_cerca", Datos.REGION_ANCHO - 1, 0)
		_colocar_objeto("poste_cerca", 0, Datos.REGION_ALTO - 1)
		_colocar_objeto("poste_cerca", Datos.REGION_ANCHO - 1, Datos.REGION_ALTO - 1)
		_colocar_objeto("poste_cerca", 18, Datos.REGION_ALTO - 1)
		_colocar_objeto("poste_cerca", 20, Datos.REGION_ALTO - 1)
	else:
		# Anillo de arboles 2x2: columnas laterales, fila superior y
		# fila inferior (hueco en la puerta sur, casilla x=19).
		for y in range(0, Datos.REGION_ALTO, 2):
			_colocar_objeto(borde, 0, y)
			_colocar_objeto(borde, Datos.REGION_ANCHO - 2, y)
		for x in range(2, Datos.REGION_ANCHO - 2, 2):
			_colocar_objeto(borde, x, 0)
			if x != 18:
				_colocar_objeto(borde, x, Datos.REGION_ALTO - 2)
		_colocar_objeto("poste_cerca", 18, Datos.REGION_ALTO - 1)


func _colocar_objetos() -> void:
	for objeto in _datos["objetos"]:
		_colocar_objeto(objeto[0], objeto[1], objeto[2])


func _colocar_npcs() -> void:
	for datos_npc in _datos["npcs"]:
		var npc: Node2D = NpcMapa.new()
		add_child(npc)
		# El caminante solo pisa casillas transitables (como el
		# jugador): se le pasa es_transitable como Callable.
		npc.configurar(datos_npc, region_id, es_transitable)
		_npcs.append(npc)


# NPCs de ambiente entrenando (no hablan, no bloquean, no guardan).
func _colocar_entrenamiento() -> void:
	for datos_e in _datos.get("entrenamiento", []):
		var npc: Node2D = NpcEntrenamiento.new()
		add_child(npc)
		npc.configurar(datos_e)
		_npcs_entrenamiento.append(npc)


func _colocar_jugador() -> void:
	_jugador = JugadorMapa.new()
	_jugador.puede_pasar = es_transitable
	add_child(_jugador)
	_jugador.colocar_en(Datos.REGION_APARICION)


func _colocar_camara() -> void:
	_camara = Camera2D.new()
	_camara.zoom = Vector2(ZOOM_CAMARA, ZOOM_CAMARA)
	_camara.limit_left = 0
	_camara.limit_top = 0
	_camara.limit_right = Datos.REGION_ANCHO * Datos.TAM_TILE
	_camara.limit_bottom = Datos.REGION_ALTO * Datos.TAM_TILE
	_camara.position_smoothing_enabled = true
	_camara.position_smoothing_speed = 8.0
	add_child(_camara)
	_camara.make_current()


func _construir_hud() -> void:
	var capa := CanvasLayer.new()
	capa.name = "HUD"
	add_child(capa)

	var titulo := Label.new()
	titulo.text = "%d · %s" % [int(_datos["orden"]), _datos["nombre"]]
	titulo.add_theme_font_size_override("font_size", 30)
	titulo.add_theme_color_override("font_color", Color(1, 0.96, 0.85))
	titulo.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	titulo.add_theme_constant_override("outline_size", 8)
	titulo.position = Vector2(16, 10)
	capa.add_child(titulo)

	var subtitulo := Label.new()
	subtitulo.text = _datos["descripcion"]
	subtitulo.add_theme_font_size_override("font_size", 18)
	subtitulo.add_theme_color_override("font_color", Color(1, 0.96, 0.85))
	subtitulo.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	subtitulo.add_theme_constant_override("outline_size", 6)
	subtitulo.position = Vector2(16, 48)
	capa.add_child(subtitulo)

	# Etiqueta de mision (solo Espana con la carta pendiente):
	# la visibilidad la pone _configurar_mision().
	_etiqueta_mision = Label.new()
	_etiqueta_mision.text = "★ Misión: encuentra la caja del abuelo junto a la casita"
	_etiqueta_mision.add_theme_font_size_override("font_size", 20)
	_etiqueta_mision.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	_etiqueta_mision.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_etiqueta_mision.add_theme_constant_override("outline_size", 6)
	_etiqueta_mision.position = Vector2(16, 86)
	_etiqueta_mision.visible = false
	capa.add_child(_etiqueta_mision)

	var boton_salir := Button.new()
	boton_salir.text = "Salir al mapa"
	boton_salir.add_theme_font_size_override("font_size", 20)
	boton_salir.pressed.connect(_salir)
	capa.add_child(boton_salir)
	# Se coloca en _actualizar_layout_hud (al crear y al redimensionar).
	boton_salir.set_meta("es_boton_salir", true)

	_aviso = Label.new()
	_aviso.add_theme_font_size_override("font_size", 24)
	_aviso.add_theme_color_override("font_color", Color(1, 0.96, 0.85))
	_aviso.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_aviso.add_theme_constant_override("outline_size", 8)
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso.visible = false
	capa.add_child(_aviso)

	_pad = PadTactil.new()
	_pad.accion_pulsada.connect(interactuar)
	add_child(_pad)
	_actualizar_layout_hud()
	get_viewport().size_changed.connect(_actualizar_layout_hud)


func _actualizar_layout_hud() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var capa: CanvasLayer = get_node_or_null("HUD")
	if capa != null:
		for hijo in capa.get_children():
			if hijo.has_meta("es_boton_salir"):
				hijo.position = Vector2(vp.x - 190, 12)
				hijo.size = Vector2(174, 48)
		if _aviso != null:
			_aviso.position = Vector2(0, vp.y - 130)
			_aviso.size = Vector2(vp.x, 40)


func mostrar_aviso(texto: String, segundos: float = 3.0) -> void:
	_aviso.text = texto
	_aviso.visible = true
	_aviso_restante = segundos


func _salir() -> void:
	# "Salir al mapa" (o pisar la puerta sur) abre el minimapa
	# encima de la region: no se emite salir_al_mundo (ya no hay
	# mapa del mundo que lo escuche) y la partida no se destruye.
	if _saliendo or _minimapa != null:
		return
	if _dialogos != null and _dialogos.esta_activa():
		return
	_saliendo = true
	_abrir_minimapa()


func _abrir_minimapa() -> void:
	desactivar()
	if _pad != null:
		_pad.visible = false
	_minimapa = Minimapa.abrir_desde(self, region_id)
	_minimapa.region_elegida.connect(_al_region_elegida)
	_minimapa.cerrado.connect(_al_cerrar_minimapa)


func _al_cerrar_minimapa() -> void:
	_minimapa = null
	_saliendo = false
	reactivar()
	if _pad != null:
		_pad.visible = true


func _al_region_elegida(id_region_elegida: String) -> void:
	if id_region_elegida == region_id:
		# La misma region: solo cerrar, sin recargar nada.
		_al_cerrar_minimapa()
		return
	_cambiar_region(id_region_elegida)


func _cambiar_region(id_region_nueva: String) -> void:
	# change_scene + carrier (igual que el combate pendiente):
	# la escena nueva lee region_destino en su _ready().
	EstadoJuego.region_destino = id_region_nueva
	get_tree().change_scene_to_file("res://escenas/mapa_region.tscn")


func desactivar() -> void:
	_activo = false
	# Los caminantes, los que entrenan y las mariposas se congelan
	# tambien: si no, seguirian andando mientras se habla con ellos
	# o con el minimapa abierto.
	for npc in _npcs:
		npc.pausado = true
	for npc in _npcs_entrenamiento:
		npc.pausado = true
	for mariposa in _mariposas:
		mariposa.pausado = true


func reactivar() -> void:
	_activo = true
	for npc in _npcs:
		npc.pausado = false
	for npc in _npcs_entrenamiento:
		npc.pausado = false
	for mariposa in _mariposas:
		mariposa.pausado = false


# ------------------------------------------------------------------
# Dialogos y combate (mudados de mapa_mundo.gd, casi literales)
# ------------------------------------------------------------------

func _al_solicitar_dialogo(npc: Dictionary) -> void:
	# Los aldeanos nuevos cuentan un dato curioso (al azar entre los
	# suyos); el NPC inicial explica donde estas y las reglas.
	desactivar()
	var id_npc: String = String(npc.get("id", ""))
	if DatosCuriosos.tiene_datos(region_id, id_npc):
		_mostrar_dialogo({
			"nombre": String(npc.get("nombre", "")),
			"retrato": "",
			"paginas": [DatosCuriosos.dato_al_azar(region_id, id_npc)],
		})
		return
	if region_id == "internacional" and id_npc == "arbitra_elena":
		# Elena tras la llegada a la capital: si la escena 04 ya se
		# vio, resumen de 1 pag.; si se salto, el dialogo completo
		# es el respaldo (plan §5.3, escena 04).
		var datos_cap: Dictionary = Guardado.cargar()
		if bool(datos_cap.get("capital_vista", false)) \
				and not bool(datos_cap.get("capital_saltada", false)):
			_mostrar_dialogo(DatosDialogos.npc_inicial_resumen("internacional"))
			return
	_mostrar_dialogo(DatosDialogos.npc_inicial(region_id))


func _al_solicitar_combate(npc: Dictionary) -> void:
	# Entrenador: leccion previa; jefe: presentacion. Al cerrar el
	# dialogo se abre el tablero con ese combate.
	desactivar()
	if String(npc.get("rol", "")) == "jefe":
		if region_id == "internacional":
			# La presentacion de Solrac la cubren las cinematicas
			# 05+06: nada de dialogo aqui (plan §5.3, escena 06).
			_iniciar_combate(npc)
			return
		_combate_pendiente_npc = npc.duplicate()
		_mostrar_dialogo(EncuentroJefe.presentacion_jefe(region_id))
	else:
		var datos_e: Dictionary = DatosDialogos.entrenador(region_id, String(npc.get("id", "")))
		if datos_e.is_empty():
			_iniciar_combate(npc)
			return
		_combate_pendiente_npc = npc.duplicate()
		_mostrar_dialogo({
			"nombre": String(datos_e.get("nombre", npc.get("nombre", ""))),
			"retrato": "",
			"paginas": datos_e.get("previas", []),
		})


func _mostrar_dialogo(secuencia: Dictionary) -> void:
	if _dialogos == null:
		var capa := CanvasLayer.new()
		capa.name = "CapaDialogo"
		# Por encima del pad y del HUD (capa 1), por debajo del
		# minimapa (capa 10).
		capa.layer = 5
		add_child(capa)
		_dialogos = Dialogos.new()
		capa.add_child(_dialogos)
		_dialogos.dialogo_terminado.connect(_al_dialogo_terminado)
	_dialogos.mostrar_secuencia(secuencia)


func _al_dialogo_terminado() -> void:
	if _dialogos != null:
		_dialogos.queue_free()
		_dialogos = null
	if _npc_hablando != null:
		_npc_hablando.dejar_de_hablar()
		_npc_hablando = null
	if not _combate_pendiente_npc.is_empty():
		var npc: Dictionary = _combate_pendiente_npc
		_combate_pendiente_npc = {}
		_iniciar_combate(npc)
		return
	# Solo era una charla: se reanuda el mapa.
	reactivar()


func _iniciar_combate(npc: Dictionary) -> void:
	if String(npc.get("rol", "")) == "jefe":
		EstadoJuego.combate_pendiente = EstadoJuego.combate_jefe(region_id, npc)
	else:
		EstadoJuego.combate_pendiente = EstadoJuego.combate_entrenador(region_id, npc)
	get_tree().change_scene_to_file("res://main.tscn")


# Una casilla es transitable si esta dentro del mapa, su suelo no es
# agua, no hay un objeto solido y no hay un NPC parado en ella. La
# puerta sur (REGION_SALIDA) es transitable: pisarla es salir.
func es_transitable(casilla: Vector2i) -> bool:
	# Sin suelo construido (la instancia quedo huerfana porque _ready
	# disparo la escena 04 antes de _construir()) nada es transitable.
	if _solido.is_empty():
		return false
	if casilla.x < 0 or casilla.y < 0:
		return false
	if casilla.x >= Datos.REGION_ANCHO or casilla.y >= Datos.REGION_ALTO:
		return false
	if _solido[casilla.y][casilla.x]:
		return false
	for npc in _npcs:
		if npc.casilla == casilla:
			return false
	return true


func _direccion_entrada() -> Vector2i:
	if _pad != null and _pad.direccion != Vector2i.ZERO:
		return _pad.direccion
	var dir := Vector2i.ZERO
	if Input.is_action_pressed("ui_up") or Input.is_physical_key_pressed(KEY_W):
		dir.y -= 1
	elif Input.is_action_pressed("ui_down") or Input.is_physical_key_pressed(KEY_S):
		dir.y += 1
	if Input.is_action_pressed("ui_left") or Input.is_physical_key_pressed(KEY_A):
		dir.x -= 1
	elif Input.is_action_pressed("ui_right") or Input.is_physical_key_pressed(KEY_D):
		dir.x += 1
	return dir


func _process(delta: float) -> void:
	# Sin _jugador no hay mapa: _ready() vuelve antes de _construir()
	# cuando dispara la escena 04 (la instancia queda huerfana en el
	# arbol hasta que se libera; sin este guarda, _process erraba
	# cada frame con _jugador en Nil).
	if _jugador == null:
		return
	if _aviso_restante > 0.0:
		_aviso_restante -= delta
		if _aviso_restante <= 0.0:
			_aviso.visible = false
	if not _activo:
		return
	_camara.global_position = _jugador.position
	var dir: Vector2i = _direccion_entrada()
	if dir != Vector2i.ZERO:
		_objetivo_toque = Vector2i(-1, -1)
		_jugador.intentar_paso(dir)
	elif _objetivo_toque.x >= 0:
		_caminar_hacia_toque()
	_actualizar_npc_cercano()
	# Puerta sur: solo al ENTRAR en la casilla (no cada frame),
	# porque al cerrar el minimapa el jugador sigue parado en ella
	# y si no se reabriria solo en bucle.
	var en_salida: bool = _jugador.casilla_actual == Datos.REGION_SALIDA
	if en_salida and not _estaba_en_salida:
		_salir()
	_estaba_en_salida = en_salida


func _caminar_hacia_toque() -> void:
	var dx: int = _objetivo_toque.x - _jugador.casilla_actual.x
	var dy: int = _objetivo_toque.y - _jugador.casilla_actual.y
	if dx == 0 and dy == 0:
		_objetivo_toque = Vector2i(-1, -1)
		return
	var primer: Vector2i
	var segundo: Vector2i
	if abs(dx) >= abs(dy):
		primer = Vector2i(sign(dx), 0)
		segundo = Vector2i(0, sign(dy)) if dy != 0 else Vector2i.ZERO
	else:
		primer = Vector2i(0, sign(dy))
		segundo = Vector2i(sign(dx), 0) if dx != 0 else Vector2i.ZERO
	if not _jugador.intentar_paso(primer) and segundo != Vector2i.ZERO:
		if not _jugador.intentar_paso(segundo):
			_objetivo_toque = Vector2i(-1, -1)


func _actualizar_npc_cercano() -> void:
	var cercano: Node2D = null
	for npc in _npcs:
		var al_lado: bool = npc.jugador_al_lado(_jugador.casilla_actual)
		npc.mostrar_burbuja(al_lado)
		if al_lado:
			cercano = npc
	_npc_cercano = cercano
	_cofre_cercano = false
	if _cofre_activo:
		var dif: Vector2i = (_jugador.casilla_actual - COFRE_CASILLA).abs()
		_cofre_cercano = dif.x + dif.y == 1
	if _pad == null:
		return
	if cercano == null:
		_pad.set_accion_visible(false)
	else:
		_pad.set_accion_visible(true)
		if cercano.rol == "npc":
			_pad.set_accion_texto("Hablar")
		elif cercano.rol == "jefe":
			_pad.set_accion_texto("Retar al jefe")
		else:
			_pad.set_accion_texto("Retar")
	if _cofre_cercano:
		_pad.set_accion_visible(true)
		_pad.set_accion_texto("Abrir el cofre")
		_npc_cercano = null  # el cofre manda sobre el NPC si coinciden


# Abre el contacto con el NPC cercano: dialogo si es el NPC inicial,
# combate si es entrenador o jefe. Lo que pasa despues lo decide el
# sistema de dialogos / combate que escuche las senales.
func interactuar() -> void:
	if not _activo:
		return
	if _cofre_cercano:
		_abrir_cofre()
		return
	if _npc_cercano == null:
		return
	_npc_hablando = _npc_cercano
	var datos_npc: Dictionary = _npc_cercano.hablar()
	datos_npc = datos_npc.duplicate()
	datos_npc["region_id"] = region_id
	datos_npc["variante"] = _datos["variante"]
	if _npc_cercano.rol == "jefe":
		datos_npc["medalla"] = _datos["medalla"]
	if _npc_cercano.rol == "npc":
		solicitar_dialogo.emit(datos_npc)
	else:
		solicitar_combate.emit(datos_npc)


func _unhandled_input(evento: InputEvent) -> void:
	if not _activo or _minimapa != null:
		return
	if evento is InputEventKey:
		var tecla: InputEventKey = evento
		if tecla.pressed and not tecla.echo:
			if tecla.keycode == KEY_E or tecla.keycode == KEY_ENTER or tecla.keycode == KEY_SPACE:
				interactuar()
		return
	var pos := Vector2.ZERO
	var es_toque := false
	if evento is InputEventMouseButton:
		var raton: InputEventMouseButton = evento
		if raton.button_index == MOUSE_BUTTON_LEFT and raton.pressed:
			pos = raton.position
			es_toque = true
	elif evento is InputEventScreenTouch:
		var toque: InputEventScreenTouch = evento
		if toque.pressed:
			pos = toque.position
			es_toque = true
	if es_toque:
		_toque_en(pos)


func _toque_en(pos_pantalla: Vector2) -> void:
	# Sin _jugador no hay mapa construido (ver _process): ignorar.
	if _jugador == null:
		return
	# De coordenadas de pantalla a coordenadas del mundo (vale para
	# raton y para toque; get_global_mouse_position no sirve para el
	# toque porque sigue la ultima posicion del raton).
	var pos_mundo: Vector2 = get_canvas_transform().affine_inverse() * pos_pantalla
	var casilla := Vector2i(int(pos_mundo.x) / Datos.TAM_TILE, int(pos_mundo.y) / Datos.TAM_TILE)
	for npc in _npcs:
		if npc.casilla == casilla and npc.jugador_al_lado(_jugador.casilla_actual):
			_npc_cercano = npc
			interactuar()
			return
	if casilla == COFRE_CASILLA and _cofre_activo:
		var dif: Vector2i = (_jugador.casilla_actual - COFRE_CASILLA).abs()
		if dif.x + dif.y == 1:
			_abrir_cofre()
			return
	if es_transitable(casilla):
		_objetivo_toque = casilla
