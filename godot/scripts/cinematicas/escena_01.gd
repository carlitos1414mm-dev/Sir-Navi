# escena_01.gd
# Cinematica 1 — "La carta del abuelo" (intro de Damas RPG).
# Reproductor de guion por pasos en codigo, con los sprites y tiles
# del juego (Tiny Tileset, 32x32, nearest-neighbour). Nada de video,
# nada de arte generado.
#
# Pasos (ver ../cinematicas/escena-01-la-carta-del-abuelo.md, NO
# reescribir el guion): ESCENA, CAMARA, CAMINAR, DIALOGO, PERSONAJE,
# EFECTO, ESPERA, MUSICA, TITULO. Los dialogos avanzan con toque
# (reutiliza dialogos.gd en un CanvasLayer) y la escena se salta con
# el boton SALTAR (va a la tarjeta de titulo y termina).
#
# Uso integrado (ver NOTA-INTEGRACION.md): el menu instancia la
# escena, la anade y conecta cinematica_terminada; al terminar, el
# juego sigue al minimapa / main.tscn. En modo standalone (la escena
# se arranca desde arranque_standalone.tscn) al terminar muestra una
# tarjeta de fin con "Ver de nuevo".
#
# Sin class_name: se carga por ruta con preload().
extends Node2D

signal cinematica_terminada
signal paso_cambiado(paso: int)

const Dialogos = preload("res://scripts/dialogos.gd")
const AudioScript = preload("res://scripts/audio.gd")
const VozCinematica = preload("res://scripts/cinematicas/voz_cinematica.gd")
const MapaTiles = preload("res://scripts/mapa_tiles.gd")
const EstadoJuego = preload("res://scripts/estado_juego.gd")
const Guardado = preload("res://scripts/guardado.gd")
const Idioma = preload("res://scripts/idioma.gd")

# --- Assets (res://assets/, los mismos del juego) ---
const RUTA_IDLE := "res://assets/knight_idle_down.png"
const RUTA_CAMINAR_ABAJO := "res://assets/knight_walk_down.png"
const RUTA_CAMINAR_DERECHA := "res://assets/knight_walk_right.png"
const RUTA_ESPECIAL := "res://assets/knight_special_down.png"
const RUTA_PERGAMINO := "res://assets/scroll_common_use.png"
const RUTA_CHISPA := "res://assets/fx_status_heal_start.png"
const RUTA_COFRE := "res://assets/chest_common_idle.png"
const RETRATO_NAVI := "res://assets/knight_idle_down.png"

const COLOR_TITULO := Color(1.0, 0.85, 0.3)
const COLOR_TITULO_BORDE := Color(0.1, 0.07, 0.03)
const COLOR_SUBTITULO := Color(0.96, 0.94, 0.88)

# --- Plaza (20 x 11 casillas de 32 px, mundo 640 x 352) ---
const PLAZA_ANCHO := 20
const PLAZA_ALTO := 11
const TILE := 32
const CENTRO_PLAZA := Vector2(320, 176)
const PUNTO_CIRCULO := Vector2(336, 208) # centro de la casilla (10, 6)
const ZOOM_GENERAL := 2.0
const ZOOM_ACERCAMIENTO := 2.8

# --- Guion (20 pasos, texto exacto del guion) ---
const PASOS := [
	{"tipo": "ESCENA", "duracion": 0.6},
	{"tipo": "CAMARA", "zoom": 2.0, "centro": Vector2(320, 176), "duracion": 2.0},
	{"tipo": "CAMINAR", "ruta": [Vector2(80, 144), Vector2(336, 144), Vector2(336, 208)], "velocidad": 85.0},
	{"tipo": "DIALOGO", "nombre": "Sir Navi", "retrato": RETRATO_NAVI,
		"texto": "Las cosas del abuelo... Siempre me decía que algún día entendería el peso de lo que guardaba."},
	{"tipo": "PERSONAJE", "accion": "arrodillarse", "duracion": 1.0},
	{"tipo": "DIALOGO", "nombre": "Sir Navi", "retrato": RETRATO_NAVI,
		"texto": "Un pergamino... ¿y una carta?"},
	{"tipo": "EFECTO", "efecto": "pergamino_abrir", "duracion": 0.9},
	{"tipo": "CAMARA", "zoom": 2.8, "centro": Vector2(336, 208), "duracion": 1.0},
	{"tipo": "DIALOGO", "nombre": "Carta del abuelo", "retrato": "",
		"texto": "Las reglas se rompieron. Alguien tiene que volver a unirlas. Empieza por tu tierra: España. Y cuando llegues a la capital, recuerda: el tablero grande no perdona."},
	{"tipo": "DIALOGO", "nombre": "Sir Navi", "retrato": RETRATO_NAVI,
		"texto": "Abuelo... vos fuisteis el último guardián, y moristeis protegiendo las reglas."},
	{"tipo": "ESPERA", "duracion": 1.0},
	{"tipo": "PERSONAJE", "accion": "tocar_pergamino", "duracion": 0.6},
	{"tipo": "EFECTO", "efecto": "pergamino_uso", "duracion": 2.6},
	{"tipo": "MUSICA", "accion": "subir"},
	{"tipo": "PERSONAJE", "accion": "especial", "duracion": 1.5},
	{"tipo": "EFECTO", "efecto": "destello", "duracion": 0.25},
	{"tipo": "CAMARA", "zoom": 2.0, "centro": Vector2(320, 176), "duracion": 1.5},
	{"tipo": "DIALOGO", "nombre": "Sir Navi", "retrato": RETRATO_NAVI,
		"texto": "Entonces empiezo por España. Reuniré las reglas y devolveré la unidad al Imperio."},
	{"tipo": "TITULO", "duracion": 2.0},
	{"tipo": "ESPERA", "duracion": 2.0},
]

var modo_standalone := false

var paso_actual := -1
var total_pasos := PASOS.size()
var terminada := false

var _generacion := 0
var _dialogo_cerrado := false
var _saltado := false
# Publica (sin guion bajo): la leen el host y los tests para decidir
# el respaldo (plan §5.2). Se pone en _terminar().
var fue_saltada := false

var _camara: Camera2D
var _navi: AnimatedSprite2D
var _cofre_manos: Sprite2D
var _cofre_suelo: Sprite2D
var _pergamino: AnimatedSprite2D
var _circulo: AnimatedSprite2D
var _halo: AnimatedSprite2D
var _dialogos: Control
var _audio: Node
var _voz: Node
# Contador 1-based de pasos DIALOGO ya mostrados: es el "indice"
# con el que el manifiesto resuelve cada clip.
var _contador_dialogo := 0
var _boton_saltar: Button
var _titulo_fondo: ColorRect
var _titulo_principal: Label
var _titulo_sub: Label
var _fin_panel: PanelContainer
var _flash: ColorRect

var _f_idle: SpriteFrames
var _f_caminar_abajo: SpriteFrames
var _f_caminar_derecha: SpriteFrames
var _f_especial: SpriteFrames
var _f_pergamino_abrir: SpriteFrames
var _f_pergamino_uso: SpriteFrames
var _f_circulo: SpriteFrames
var _f_chispa: SpriteFrames


func _ready() -> void:
	Idioma.inicializar()
	_construir_frames()
	_construir_plaza()
	_construir_personajes()
	_construir_ui()
	_audio = AudioScript.new()
	_audio.name = "Audio"
	add_child(_audio)
	# Voz grabada: su propio reproductor ("Voz"), distinto de los
	# jugadores de musica y efectos de AudioScript.
	_voz = VozCinematica.new()
	_voz.name = "Voz"
	add_child(_voz)
	_audio.musica_tierra("espana")
	_reproducir()


# ------------------------------------------------------------------
# Construccion
# ------------------------------------------------------------------

func _crear_frames(ruta: String, num: int, ancho: int, alto: int,
		nombre: String, fps: float, bucle: bool) -> SpriteFrames:
	return _crear_frames_desde(ruta, 0, num, ancho, alto, nombre, fps, bucle)


func _crear_frames_desde(ruta: String, primer: int, num: int, ancho: int,
		alto: int, nombre: String, fps: float, bucle: bool) -> SpriteFrames:
	var textura: Texture2D = load(ruta)
	var frames := SpriteFrames.new()
	frames.add_animation(nombre)
	frames.set_animation_speed(nombre, fps)
	frames.set_animation_loop(nombre, bucle)
	for i in range(num):
		var atlas := AtlasTexture.new()
		atlas.atlas = textura
		atlas.region = Rect2((primer + i) * ancho, 0, ancho, alto)
		frames.add_frame(nombre, atlas)
	return frames


func _construir_frames() -> void:
	_f_idle = _crear_frames(RUTA_IDLE, 4, 32, 32, "idle", 5.0, true)
	_f_caminar_abajo = _crear_frames(RUTA_CAMINAR_ABAJO, 6, 32, 32, "caminar", 8.0, true)
	_f_caminar_derecha = _crear_frames(RUTA_CAMINAR_DERECHA, 6, 32, 32, "caminar", 8.0, true)
	_f_especial = _crear_frames(RUTA_ESPECIAL, 8, 32, 32, "especial", 12.0, false)
	# El pergamino se abre con los 6 primeros cuadros de la tira de
	# uso (desenrollado); el uso completo (12 cuadros: desenrolla,
	# runas, se quema) es el efecto del paso 13.
	_f_pergamino_abrir = _crear_frames_desde(RUTA_PERGAMINO, 0, 6, 48, 48, "abrir", 8.0, false)
	_f_pergamino_uso = _crear_frames(RUTA_PERGAMINO, 12, 48, 48, "uso", 12.0, false)
	# El circulo magico son los 4 ultimos cuadros de la misma tira
	# (igual que en animaciones.gd: circulo de invocacion de chispas).
	_f_circulo = _crear_frames_desde(RUTA_PERGAMINO, 8, 4, 48, 48, "circulo", 8.0, true)
	_f_chispa = _crear_frames(RUTA_CHISPA, 5, 32, 32, "chispa", 10.0, false)


func _centro_casilla(x: int, y: int) -> Vector2:
	return Vector2((float(x) + 0.5) * TILE, (float(y) + 0.5) * TILE)


func _construir_plaza() -> void:
	# Suelo con el TileSet del juego (pasto, camino de tierra).
	var mapa := TileMap.new()
	mapa.name = "Plaza"
	mapa.tile_set = MapaTiles.crear_tileset()
	mapa.modulate = Color(1.0, 0.85, 0.66) # atardecer calido
	add_child(mapa)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261208
	for y in range(PLAZA_ALTO):
		for x in range(PLAZA_ANCHO):
			var nombre := "pasto1"
			var r: float = rng.randf()
			if r < 0.22:
				nombre = "pasto2"
			elif r < 0.30:
				nombre = "flores_pasto"
			var celda: Array = MapaTiles.celda_de_tile(nombre)
			mapa.set_cell(0, Vector2i(x, y), celda[0], celda[1])
	# Camino de tierra: de la casita al centro y del centro al borde sur.
	for x in range(2, 11):
		var celda: Array = MapaTiles.celda_de_tile("camino")
		mapa.set_cell(0, Vector2i(x, 4), celda[0], celda[1])
	for y in range(5, 11):
		var celda: Array = MapaTiles.celda_de_tile("camino")
		mapa.set_cell(0, Vector2i(10, y), celda[0], celda[1])
	# Plazoleta de tierra en el centro (donde se enciende el circulo).
	for x in range(9, 12):
		for y in range(6, 8):
			var celda: Array = MapaTiles.celda_de_tile("tierra")
			mapa.set_cell(0, Vector2i(x, y), celda[0], celda[1])

	# Objetos (PNG sueltos del juego, mismo estilo).
	var objetos := Node2D.new()
	objetos.name = "Objetos"
	add_child(objetos)
	_poner_objeto(objetos, "casa", 1, 1)
	_poner_objeto(objetos, "roble", 17, 1)
	_poner_objeto(objetos, "flores", 5, 2)
	_poner_objeto(objetos, "flores", 14, 3)
	_poner_objeto(objetos, "flores", 3, 8)
	_poner_objeto(objetos, "flores", 16, 8)
	_poner_objeto(objetos, "flores", 7, 9)
	_poner_objeto(objetos, "arbusto", 1, 7)
	_poner_objeto(objetos, "arbusto", 18, 5)
	_poner_objeto(objetos, "barril", 13, 2)
	_poner_objeto(objetos, "poste", 11, 9)
	_poner_objeto(objetos, "cerca_h", 5, 0)
	_poner_objeto(objetos, "cerca_h", 6, 0)
	_poner_objeto(objetos, "cerca_h", 7, 0)
	_poner_objeto(objetos, "cerca_h", 12, 0)
	_poner_objeto(objetos, "cerca_h", 13, 0)
	_poner_objeto(objetos, "cerca_h", 14, 0)

	# Velo de atardecer sobre la plaza (no bloquea toques).
	var capa_atardecer := CanvasLayer.new()
	capa_atardecer.name = "CapaAtardecer"
	capa_atardecer.layer = 1
	add_child(capa_atardecer)
	var velo := ColorRect.new()
	velo.color = Color(1.0, 0.45, 0.15, 0.16)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_atardecer.add_child(velo)

	_camara = Camera2D.new()
	_camara.name = "Camara"
	_camara.position = CENTRO_PLAZA
	_camara.zoom = Vector2(ZOOM_GENERAL, ZOOM_GENERAL)
	add_child(_camara)
	_camara.make_current()


func _poner_objeto(padre: Node2D, tipo: String, x: int, y: int) -> void:
	var datos: Dictionary = MapaTiles.datos_objeto(tipo)
	var sprite := Sprite2D.new()
	sprite.texture = MapaTiles.textura_objeto(tipo)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if datos.has("modulate"):
		sprite.modulate = datos["modulate"]
	sprite.position = MapaTiles.centro_objeto(tipo, x, y)
	padre.add_child(sprite)


func _construir_personajes() -> void:
	_navi = AnimatedSprite2D.new()
	_navi.name = "SirNavi"
	_navi.sprite_frames = _f_idle
	_navi.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_navi.position = Vector2(80, 144) # puerta de la casita
	_navi.play("idle")
	add_child(_navi)
	# Cofre pequeno en las manos mientras camina.
	_cofre_manos = Sprite2D.new()
	_cofre_manos.texture = load(RUTA_COFRE)
	_cofre_manos.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_cofre_manos.region_enabled = true
	_cofre_manos.region_rect = Rect2(0, 0, 32, 32)
	_cofre_manos.scale = Vector2(0.7, 0.7)
	_cofre_manos.position = Vector2(0, 10)
	_navi.add_child(_cofre_manos)
	# Cofre en el suelo (se muestra al arrodillarse).
	_cofre_suelo = Sprite2D.new()
	_cofre_suelo.texture = load(RUTA_COFRE)
	_cofre_suelo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_cofre_suelo.region_enabled = true
	_cofre_suelo.region_rect = Rect2(0, 0, 32, 32)
	_cofre_suelo.position = PUNTO_CIRCULO + Vector2(0, 18)
	_cofre_suelo.visible = false
	add_child(_cofre_suelo)
	# Pergamino (se muestra al abrirse, sobre Navi).
	_pergamino = AnimatedSprite2D.new()
	_pergamino.name = "Pergamino"
	_pergamino.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_pergamino.scale = Vector2(2, 2)
	_pergamino.position = PUNTO_CIRCULO + Vector2(0, -30)
	_pergamino.visible = false
	add_child(_pergamino)
	# Circulo magico bajo los pies (ultimos cuadros del pergamino).
	_circulo = AnimatedSprite2D.new()
	_circulo.name = "Circulo"
	_circulo.sprite_frames = _f_circulo
	_circulo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_circulo.scale = Vector2(2.6, 2.6)
	_circulo.modulate = Color(1.0, 0.9, 0.45, 0.95)
	_circulo.position = PUNTO_CIRCULO + Vector2(0, 10)
	_circulo.visible = false
	add_child(_circulo)
	# Halo exterior del circulo: mismos cuadros, mas grande y girando
	# despacio, para que el circulo se lea bien (solo era un punteado
	# tenue a escala 2.0).
	_halo = AnimatedSprite2D.new()
	_halo.name = "Halo"
	_halo.sprite_frames = _f_circulo
	_halo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_halo.scale = Vector2(3.4, 3.4)
	_halo.modulate = Color(1.0, 0.85, 0.3, 0.5)
	_halo.position = PUNTO_CIRCULO + Vector2(0, 10)
	_halo.visible = false
	add_child(_halo)


func _construir_ui() -> void:
	var capa_ui := CanvasLayer.new()
	capa_ui.name = "CapaUI"
	capa_ui.layer = 10
	add_child(capa_ui)
	# Destello blanco (debajo del dialogo, nunca bloquea toques).
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_ui.add_child(_flash)
	# Dialogo (reutiliza dialogos.gd: caja abajo, toque para avanzar).
	_dialogos = Dialogos.new()
	_dialogos.name = "Dialogos"
	capa_ui.add_child(_dialogos)
	_dialogos.dialogo_terminado.connect(_al_dialogo_cerrado)
	# Boton SALTAR (siempre visible, arriba a la derecha).
	_boton_saltar = Button.new()
	_boton_saltar.name = "Saltar"
	_boton_saltar.text = Idioma.T("SALTAR ▸")
	_boton_saltar.add_theme_font_size_override("font_size", 22)
	_boton_saltar.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.09, 0.08, 0.12, 0.85)
	estilo.border_color = Color(0.85, 0.72, 0.35)
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(8)
	_boton_saltar.add_theme_stylebox_override("normal", estilo)
	_boton_saltar.add_theme_stylebox_override("hover", estilo)
	_boton_saltar.add_theme_stylebox_override("pressed", estilo)
	_boton_saltar.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_boton_saltar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_boton_saltar.offset_left = -180
	_boton_saltar.offset_right = -16
	_boton_saltar.offset_top = 16
	_boton_saltar.offset_bottom = 64
	_boton_saltar.pressed.connect(_al_saltar)
	capa_ui.add_child(_boton_saltar)
	# Tarjeta de titulo (oculta hasta el paso 19).
	_titulo_fondo = ColorRect.new()
	_titulo_fondo.color = Color(0.05, 0.04, 0.08, 0.0)
	_titulo_fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_titulo_fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_ui.add_child(_titulo_fondo)
	_titulo_principal = Label.new()
	_titulo_principal.text = Idioma.T("EL IMPERIO DEL TABLERO")
	_titulo_principal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_titulo_principal.add_theme_font_size_override("font_size", 64)
	_titulo_principal.add_theme_color_override("font_color", COLOR_TITULO)
	_titulo_principal.add_theme_color_override("font_outline_color", COLOR_TITULO_BORDE)
	_titulo_principal.add_theme_constant_override("outline_size", 10)
	_titulo_principal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_titulo_principal.set_anchors_preset(Control.PRESET_CENTER)
	_titulo_principal.offset_left = -560
	_titulo_principal.offset_right = 560
	_titulo_principal.offset_top = -70
	_titulo_principal.offset_bottom = 10
	_titulo_principal.modulate.a = 0.0
	capa_ui.add_child(_titulo_principal)
	_titulo_sub = Label.new()
	_titulo_sub.text = Idioma.T("La historia de Sir Navi")
	_titulo_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_titulo_sub.add_theme_font_size_override("font_size", 28)
	_titulo_sub.add_theme_color_override("font_color", COLOR_SUBTITULO)
	_titulo_sub.add_theme_color_override("font_outline_color", COLOR_TITULO_BORDE)
	_titulo_sub.add_theme_constant_override("outline_size", 6)
	_titulo_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_titulo_sub.set_anchors_preset(Control.PRESET_CENTER)
	_titulo_sub.offset_left = -560
	_titulo_sub.offset_right = 560
	_titulo_sub.offset_top = 20
	_titulo_sub.offset_bottom = 70
	_titulo_sub.modulate.a = 0.0
	capa_ui.add_child(_titulo_sub)
	# Tarjeta de fin (solo standalone, oculta hasta terminar).
	_fin_panel = PanelContainer.new()
	_fin_panel.set_anchors_preset(Control.PRESET_CENTER)
	_fin_panel.offset_left = -260
	_fin_panel.offset_right = 260
	_fin_panel.offset_top = -110
	_fin_panel.offset_bottom = 110
	_fin_panel.visible = false
	var estilo_fin := StyleBoxFlat.new()
	estilo_fin.bg_color = Color(0.09, 0.08, 0.12, 0.95)
	estilo_fin.border_color = Color(0.85, 0.72, 0.35)
	estilo_fin.set_border_width_all(3)
	estilo_fin.set_corner_radius_all(10)
	_fin_panel.add_theme_stylebox_override("panel", estilo_fin)
	capa_ui.add_child(_fin_panel)
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 12)
	_fin_panel.add_child(columna)
	var titulo_fin := Label.new()
	titulo_fin.text = Idioma.T("Fin de la escena 1")
	titulo_fin.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo_fin.add_theme_font_size_override("font_size", 28)
	titulo_fin.add_theme_color_override("font_color", COLOR_TITULO)
	columna.add_child(titulo_fin)
	var texto_fin := Label.new()
	texto_fin.text = Idioma.T("La carta del abuelo · Sir Navi")
	texto_fin.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto_fin.add_theme_font_size_override("font_size", 18)
	texto_fin.add_theme_color_override("font_color", COLOR_SUBTITULO)
	columna.add_child(texto_fin)
	var boton_repetir := Button.new()
	boton_repetir.text = Idioma.T("↻  VER DE NUEVO")
	boton_repetir.add_theme_font_size_override("font_size", 22)
	boton_repetir.add_theme_color_override("font_color", COLOR_TITULO)
	boton_repetir.custom_minimum_size = Vector2(0, 56)
	boton_repetir.add_theme_stylebox_override("normal", estilo)
	boton_repetir.add_theme_stylebox_override("hover", estilo)
	boton_repetir.add_theme_stylebox_override("pressed", estilo)
	boton_repetir.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	boton_repetir.pressed.connect(_al_ver_de_nuevo)
	columna.add_child(boton_repetir)


func _al_dialogo_cerrado() -> void:
	_dialogo_cerrado = true
	# El toque que cierra el dialogo detiene su clip.
	if _voz != null:
		_voz.detener()


func _al_saltar() -> void:
	if terminada:
		return
	_saltado = true
	# El flag es publico y vale desde el instante del salto.
	fue_saltada = true
	_generacion += 1
	if _voz != null:
		_voz.detener()
	if _dialogos != null and _dialogos.esta_activa():
		_dialogos._cerrar()
	_mostrar_titulo()
	_terminar_despues_de(1.2)


func _al_ver_de_nuevo() -> void:
	get_tree().reload_current_scene()


func _terminar_despues_de(segundos: float) -> void:
	var gen := _generacion
	await get_tree().create_timer(segundos).timeout
	if gen != _generacion:
		return
	_terminar()


# ------------------------------------------------------------------
# Reproductor del guion
# ------------------------------------------------------------------

func _reproducir() -> void:
	var gen := _generacion
	_contador_dialogo = 0
	for i in range(PASOS.size()):
		if gen != _generacion:
			return
		paso_actual = i
		paso_cambiado.emit(i)
		await _ejecutar_paso(PASOS[i], gen)
		if gen != _generacion:
			return
	_terminar()


func _esperar(segundos: float, gen: int) -> bool:
	# Espera interrumpible por el salto. Devuelve false si se salto.
	await get_tree().create_timer(segundos).timeout
	return gen == _generacion


func _ejecutar_paso(paso: Dictionary, gen: int) -> void:
	match String(paso.get("tipo", "")):
		"ESCENA":
			# Fundido de entrada: la plaza aparece poco a poco.
			modulate.a = 0.0
			var tween := create_tween()
			tween.tween_property(self, "modulate:a", 1.0, float(paso.get("duracion", 0.6)))
			await _esperar(float(paso.get("duracion", 0.6)), gen)
		"CAMARA":
			var zoom: float = float(paso.get("zoom", ZOOM_GENERAL))
			var centro: Vector2 = paso.get("centro", CENTRO_PLAZA)
			var tween := create_tween()
			tween.set_parallel(true)
			tween.tween_property(_camara, "zoom", Vector2(zoom, zoom),
				float(paso.get("duracion", 1.0))).set_trans(Tween.TRANS_SINE)
			tween.tween_property(_camara, "position", centro,
				float(paso.get("duracion", 1.0))).set_trans(Tween.TRANS_SINE)
			await _esperar(float(paso.get("duracion", 1.0)), gen)
		"CAMINAR":
			await _caminar(paso, gen)
		"DIALOGO":
			_dialogo_cerrado = false
			_contador_dialogo += 1
			if _voz != null:
				_voz.reproducir_dialogo("escena_01", _contador_dialogo)
			_dialogos.mostrar_secuencia({
				"nombre": String(paso.get("nombre", "")),
				"retrato": String(paso.get("retrato", "")),
				"paginas": [String(paso.get("texto", ""))],
			})
			while not _dialogo_cerrado and gen == _generacion:
				await get_tree().process_frame
		"PERSONAJE":
			await _accion_personaje(paso, gen)
		"EFECTO":
			await _efecto(paso, gen)
		"ESPERA":
			await _esperar(float(paso.get("duracion", 1.0)), gen)
		"MUSICA":
			if String(paso.get("accion", "")) == "subir":
				_audio.reproducir("coronacion")
		"TITULO":
			_mostrar_titulo()
			await _esperar(float(paso.get("duracion", 2.0)), gen)


func _caminar(paso: Dictionary, gen: int) -> void:
	var ruta: Array = paso.get("ruta", [])
	var velocidad: float = float(paso.get("velocidad", 85.0))
	if ruta.size() < 2:
		return
	for tramo in range(ruta.size() - 1):
		if gen != _generacion:
			return
		var desde: Vector2 = ruta[tramo]
		var hasta: Vector2 = ruta[tramo + 1]
		var direccion: Vector2 = (hasta - desde).normalized()
		var frames: SpriteFrames = _f_caminar_derecha if absf(direccion.x) >= absf(direccion.y) else _f_caminar_abajo
		_navi.sprite_frames = frames
		_navi.play("caminar")
		var distancia: float = desde.distance_to(hasta)
		var duracion: float = distancia / velocidad
		var tween := create_tween()
		tween.tween_property(_navi, "position", hasta, duracion).set_trans(Tween.TRANS_LINEAR)
		await _esperar(duracion, gen)
		if gen != _generacion:
			return
	_navi.sprite_frames = _f_idle
	_navi.play("idle")


func _accion_personaje(paso: Dictionary, gen: int) -> void:
	match String(paso.get("accion", "")):
		"arrodillarse":
			# Navi se inclina, deja el cofre en el suelo y lo abre.
			_cofre_manos.visible = false
			_cofre_suelo.visible = true
			_cofre_suelo.scale = Vector2(0.6, 0.6)
			var tween := create_tween()
			tween.set_parallel(true)
			tween.tween_property(_navi, "position:y", _navi.position.y + 4.0, 0.3)
			tween.tween_property(_cofre_suelo, "scale", Vector2(1.0, 1.0), 0.3)
			await _esperar(float(paso.get("duracion", 1.0)), gen)
		"tocar_pergamino":
			# Navi se inclina hacia el pergamino con la mano.
			var base_y: float = _navi.position.y
			var tween := create_tween()
			tween.tween_property(_navi, "position:y", base_y + 4.0, 0.3)
			tween.tween_property(_navi, "position:y", base_y, 0.3)
			await _esperar(float(paso.get("duracion", 0.6)), gen)
		"especial":
			# Levanta la espada por encima de la cabeza (tira especial).
			_navi.sprite_frames = _f_especial
			_navi.play("especial")
			var tween := create_tween()
			tween.set_parallel(true)
			tween.tween_property(_circulo, "scale", Vector2(2.85, 2.85), 0.4)
			tween.tween_property(_circulo, "scale", Vector2(2.6, 2.6), 0.4)
			await _esperar(float(paso.get("duracion", 1.5)), gen)
			if gen != _generacion:
				return
			_navi.sprite_frames = _f_idle
			_navi.play("idle")


func _efecto(paso: Dictionary, gen: int) -> void:
	match String(paso.get("efecto", "")):
		"pergamino_abrir":
			_pergamino.sprite_frames = _f_pergamino_abrir
			_pergamino.visible = true
			_pergamino.play("abrir")
			await _esperar(float(paso.get("duracion", 0.9)), gen)
		"pergamino_uso":
			# El pergamino se desenrolla, las runas se levantan y el
			# papel se quema en chispas (tira completa, 12 cuadros);
			# bajo los pies de Navi crece el circulo magico.
			_pergamino.sprite_frames = _f_pergamino_uso
			_pergamino.visible = true
			_pergamino.play("uso")
			_circulo.visible = true
			_circulo.play("circulo")
			_halo.visible = true
			_halo.play("circulo")
			var tween := create_tween()
			tween.set_parallel(true)
			tween.tween_property(_circulo, "scale", Vector2(2.6, 2.6), 1.2).from(Vector2(0.4, 0.4))
			tween.tween_property(_halo, "scale", Vector2(3.4, 3.4), 1.2).from(Vector2(0.6, 0.6))
			tween.tween_property(_halo, "rotation", TAU, 8.0)
			_chispas_alrededor()
			await _esperar(float(paso.get("duracion", 2.6)), gen)
			if gen != _generacion:
				return
			_pergamino.visible = false
		"destello":
			var tween := create_tween()
			tween.tween_property(_flash, "color:a", 0.55, 0.05)
			tween.tween_property(_flash, "color:a", 0.0, 0.18)
			await _esperar(float(paso.get("duracion", 0.25)), gen)


func _chispas_alrededor() -> void:
	# Chispas doradas subiendo desde el borde del circulo.
	var gen := _generacion
	for i in range(10):
		if gen != _generacion:
			return
		var angulo: float = TAU * float(i) / 10.0 + randf() * 0.6
		var radio := 46.0
		var pos: Vector2 = PUNTO_CIRCULO + Vector2(cos(angulo), sin(angulo)) * radio
		var chispa := AnimatedSprite2D.new()
		chispa.sprite_frames = _f_chispa
		chispa.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		chispa.scale = Vector2(1.5, 1.5)
		chispa.modulate = Color(1.0, 0.84, 0.25)
		chispa.position = pos
		add_child(chispa)
		chispa.play("chispa")
		var tween := create_tween()
		tween.set_parallel(true)
		tween.tween_property(chispa, "position:y", pos.y - 40.0, 0.9)
		tween.tween_property(chispa, "modulate:a", 0.0, 0.9)
		tween.chain().tween_callback(chispa.queue_free)
		await get_tree().create_timer(0.12).timeout


func _mostrar_titulo() -> void:
	_boton_saltar.visible = false
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(_titulo_fondo, "color:a", 0.45, 0.8)
	tween.tween_property(_titulo_principal, "modulate:a", 1.0, 0.8)
	tween.tween_property(_titulo_sub, "modulate:a", 1.0, 0.8)
	_audio.reproducir("victoria")


func _terminar() -> void:
	if terminada:
		return
	terminada = true
	fue_saltada = _saltado
	if _voz != null:
		_voz.detener()
	_audio.parar_musica()
	if modo_standalone:
		_fin_panel.visible = true
		return
	cinematica_terminada.emit()
	if not _saltado:
		# Solo verla entera marca la carta como vista. Saltar NO
		# marca: el cofre sigue activo y la intro-respaldo cubre la
		# historia (plan §5.3, escena 01).
		EstadoJuego.carta_vista = true
		var datos: Dictionary = Guardado.cargar()
		datos["carta_vista"] = true
		Guardado.guardar(datos)
	EstadoJuego.region_destino = "espana"
	get_tree().change_scene_to_file("res://escenas/mapa_region.tscn")
