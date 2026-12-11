# base_cinematica.gd
# Reproductor comun de las cinematicas del RPG de damas (v0.2.3).
# Las escenas 00 y 02-06 extienden este script; la escena 01
# conserva su propio reproductor (verificado aparte) con el mismo
# contrato. Sin class_name: se carga por ruta con preload() y cada
# escena lo extiende por ruta ("extends res://...").
#
# Contrato (plan §5.2, igual que la escena 01):
# - var modo_standalone := false; senales cinematica_terminada y
#   paso_cambiado(paso: int); vars paso_actual, total_pasos,
#   terminada; var fue_saltada := false (publica: la leen el host
#   y los tests); boton SALTAR arriba a la derecha con _al_saltar().
# - _terminar() con rama standalone (tarjeta de fin) y rama
#   integrada (emite la senal y llama a _al_terminar_integrado()).
#
# Cada escena implementa los ganchos virtuales:
# - _guion() -> Array de pasos (ESCENA, CAMARA, CAMINAR, DIALOGO,
#   PERSONAJE, EFECTO, ESPERA, MUSICA, TITULO).
# - _titulo_textos() -> [titulo, subtitulo] de la tarjeta.
# - _nombre_fin() -> "Fin de la escena N" (tarjeta standalone).
# - _musica_id() -> tierra de la musica.
# - _primera_subescena() -> nombre de la primera sub-escena.
# - _construir_mundo(nombre) -> tiles, objetos y personajes de
#   esa sub-escena (se llama al arrancar y en cada paso ESCENA
#   que cambia de sub-escena).
# - _al_terminar_integrado() -> navegacion (escenas con
#   change_scene) o nada (overlays: el host decide).
# - _accion_personaje_propia(paso, gen) -> acciones PERSONAJE
#   que no esten en la lista generica (especial, defender,
#   inclinarse, hablar, idle, caminar_hasta).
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

const TILE := 32
const COLOR_TITULO := Color(1.0, 0.85, 0.3)
const COLOR_TITULO_BORDE := Color(0.1, 0.07, 0.03)
const COLOR_SUBTITULO := Color(0.96, 0.94, 0.88)
const COLOR_DORADO := Color(1.0, 0.84, 0.25)

const RUTA_PERGAMINO := "res://assets/scroll_common_use.png"
const RUTA_CHISPA := "res://assets/fx_status_heal_start.png"
const RUTA_ANTORCHA := "res://assets/torch_wall_loop.png"
const RUTA_MONEDA := "res://assets/coin_spin.png"

var modo_standalone := false

var paso_actual := -1
var total_pasos := 0
var terminada := false

var _generacion := 0
var _dialogo_cerrado := false
var _saltado := false
# Publica (sin guion bajo): la leen el host y los tests para
# decidir el respaldo (plan §5.2). Se pone en _terminar().
var fue_saltada := false

var _pasos: Array = []
var _camara: Camera2D
var _mundo: Node2D
var _subescena_actual := ""
var _personajes := {}
var _frames_pj := {}
var _copias: Array = []
var _dialogos: Control
var _audio: Node
var _voz: Node
# Contador 1-based de pasos DIALOGO ya mostrados en esta escena:
# es el "indice" con el que el manifiesto resuelve cada clip.
var _contador_dialogo := 0
var _boton_saltar: Button
var _titulo_fondo: ColorRect
var _titulo_principal: Label
var _titulo_sub: Label
var _fin_panel: PanelContainer
var _flash: ColorRect
var _velo_negro: ColorRect
var _resplandor: ColorRect
var _pergamino: AnimatedSprite2D
var _pergamino2: AnimatedSprite2D
var _circulo: AnimatedSprite2D
var _halo: AnimatedSprite2D
var _circulo2: AnimatedSprite2D
var _halo2: AnimatedSprite2D
var _circulo_centro: AnimatedSprite2D
var _halo_centro: AnimatedSprite2D
var _moneda: AnimatedSprite2D

var _f_pergamino_abrir: SpriteFrames
var _f_pergamino_uso: SpriteFrames
var _f_circulo: SpriteFrames
var _f_chispa: SpriteFrames
var _f_antorcha: SpriteFrames
var _f_moneda: SpriteFrames


# ------------------------------------------------------------------
# Ganchos virtuales (cada escena los implementa)
# ------------------------------------------------------------------

func _guion() -> Array:
	return []


func _titulo_textos() -> Array:
	return ["EL IMPERIO DEL TABLERO", ""]


func _nombre_fin() -> String:
	return "Fin de la escena"


func _musica_id() -> String:
	return "espana"


# Id de esta escena en el manifiesto de voces ("escena_00".."escena_06").
# Cada escena lo sobrescribe; la base devuelve "" (sin voz) para que
# una escena sin id no suene con el clip de otra.
func _id_escena() -> String:
	return ""


# Tierra de la ceremonia en curso (solo escena_03 la sobrescribe
# con su region_id: las entradas de jefe llevan "tierra").
func _tierra_voz() -> String:
	return ""


# Overlays (02, 03, 05, 06) devuelven false: main ya suena su
# musica y un segundo reproductor la duplicaria. Las escenas con
# change_scene (00, 01, 04) usan la musica propia.
func _con_musica() -> bool:
	return true


func _primera_subescena() -> String:
	return "inicial"


func _construir_mundo(_nombre: String) -> void:
	pass


func _al_terminar_integrado() -> void:
	pass


func _accion_personaje_propia(_paso: Dictionary, _gen: int) -> void:
	pass


# ------------------------------------------------------------------
# Arranque
# ------------------------------------------------------------------

func _ready() -> void:
	Idioma.inicializar()
	_pasos = _guion()
	total_pasos = _pasos.size()
	_construir_frames_comunes()
	_mundo = Node2D.new()
	_mundo.name = "Mundo"
	add_child(_mundo)
	_subescena_actual = _primera_subescena()
	_construir_mundo(_subescena_actual)
	_camara = Camera2D.new()
	_camara.name = "Camara"
	_camara.position = Vector2(320, 176)
	_camara.zoom = Vector2(2.0, 2.0)
	add_child(_camara)
	_camara.make_current()
	_construir_ui()
	_audio = AudioScript.new()
	_audio.name = "Audio"
	add_child(_audio)
	# Voz grabada: su propio reproductor ("Voz"), distinto de los
	# jugadores de musica y efectos de AudioScript.
	_voz = VozCinematica.new()
	_voz.name = "Voz"
	add_child(_voz)
	if _con_musica():
		_audio.musica_tierra(_musica_id())
	_reproducir()


func _centro_casilla(x: int, y: int) -> Vector2:
	return Vector2((float(x) + 0.5) * TILE, (float(y) + 0.5) * TILE)


# ------------------------------------------------------------------
# Frames comunes (pergamino, circulo, chispa, antorcha, moneda)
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


func _construir_frames_comunes() -> void:
	# El pergamino se abre con los 6 primeros cuadros de la tira de
	# uso (desenrollado); el uso completo (12 cuadros) es el efecto
	# de quemarse; el circulo son los 4 ultimos cuadros (igual que
	# en animaciones.gd y en la escena 01).
	_f_pergamino_abrir = _crear_frames_desde(RUTA_PERGAMINO, 0, 6, 48, 48, "abrir", 8.0, false)
	_f_pergamino_uso = _crear_frames(RUTA_PERGAMINO, 12, 48, 48, "uso", 12.0, false)
	_f_circulo = _crear_frames_desde(RUTA_PERGAMINO, 8, 4, 48, 48, "circulo", 8.0, true)
	_f_chispa = _crear_frames(RUTA_CHISPA, 5, 32, 32, "chispa", 10.0, false)
	_f_antorcha = _crear_frames(RUTA_ANTORCHA, 6, 32, 32, "antorcha", 8.0, true)
	_f_moneda = _crear_frames(RUTA_MONEDA, 6, 32, 32, "moneda", 8.0, true)


# ------------------------------------------------------------------
# Construccion del mundo (tiles, objetos, personajes)
# ------------------------------------------------------------------

func _limpiar_mundo() -> void:
	for hijo in _mundo.get_children():
		hijo.queue_free()
	_personajes.clear()
	_frames_pj.clear()
	_copias.clear()
	_pergamino = null
	_pergamino2 = null
	_circulo = null
	_halo = null
	_circulo2 = null
	_halo2 = null
	_circulo_centro = null
	_halo_centro = null
	_moneda = null


func _nuevo_tilemap() -> TileMap:
	var mapa := TileMap.new()
	mapa.tile_set = MapaTiles.crear_tileset()
	_mundo.add_child(mapa)
	return mapa


func _pintar_suelo(mapa: TileMap, ancho: int, alto: int, nombres: Array, semilla: int = 20261208) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	for y in range(alto):
		for x in range(ancho):
			var nombre: String = nombres[rng.randi_range(0, nombres.size() - 1)]
			var celda: Array = MapaTiles.celda_de_tile(nombre)
			mapa.set_cell(0, Vector2i(x, y), celda[0], celda[1])


func _pintar_damero(mapa: TileMap, x0: int, y0: int, n: int, claro: String, oscuro: String) -> void:
	for y in range(n):
		for x in range(n):
			var nombre: String = claro if (x + y) % 2 == 0 else oscuro
			var celda: Array = MapaTiles.celda_de_tile(nombre)
			mapa.set_cell(0, Vector2i(x0 + x, y0 + y), celda[0], celda[1])


func _poner_objeto(tipo: String, x: int, y: int, z: int = 0) -> Node2D:
	var datos: Dictionary = MapaTiles.datos_objeto(tipo)
	var nodo: Node2D
	if MapaTiles.es_animado(tipo):
		var anim := AnimatedSprite2D.new()
		var textura: Texture2D = load(String(datos["tira"]))
		var frames := SpriteFrames.new()
		frames.add_animation("loop")
		frames.set_animation_speed("loop", float(datos.get("fps", 8.0)))
		frames.set_animation_loop("loop", true)
		for i in range(int(datos.get("frames", 6))):
			var atlas := AtlasTexture.new()
			atlas.atlas = textura
			atlas.region = Rect2(i * TILE, 0, TILE, TILE)
			frames.add_frame("loop", atlas)
		anim.sprite_frames = frames
		anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		anim.position = MapaTiles.centro_objeto(tipo, x, y)
		anim.z_index = z
		anim.play("loop")
		nodo = anim
	else:
		var sprite := Sprite2D.new()
		sprite.texture = MapaTiles.textura_objeto(tipo)
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if datos.has("modulate"):
			sprite.modulate = datos["modulate"]
		if datos.has("escala"):
			sprite.scale = Vector2.ONE * float(datos["escala"])
		sprite.position = MapaTiles.centro_objeto(tipo, x, y)
		sprite.z_index = z
		nodo = sprite
	_mundo.add_child(nodo)
	return nodo


func _poner_antorcha(x: int, y: int) -> AnimatedSprite2D:
	var antorcha := AnimatedSprite2D.new()
	antorcha.sprite_frames = _f_antorcha
	antorcha.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	antorcha.position = _centro_casilla(x, y)
	antorcha.z_index = 2
	_mundo.add_child(antorcha)
	antorcha.play("antorcha")
	return antorcha


# Plaza de la aldea (la misma de la escena 01: 20x11, casita,
# roble, flores). El velo cambia el momento del dia: atardecer
# calido (escena 01) o amanecer claro (prologo).
func _construir_plaza(velo: Color) -> void:
	var mapa := _nuevo_tilemap()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261208
	for y in range(11):
		for x in range(20):
			var nombre := "pasto1"
			var r: float = rng.randf()
			if r < 0.22:
				nombre = "pasto2"
			elif r < 0.30:
				nombre = "flores_pasto"
			var celda: Array = MapaTiles.celda_de_tile(nombre)
			mapa.set_cell(0, Vector2i(x, y), celda[0], celda[1])
	for x in range(2, 11):
		var celda: Array = MapaTiles.celda_de_tile("camino")
		mapa.set_cell(0, Vector2i(x, 4), celda[0], celda[1])
	for y in range(5, 11):
		var celda: Array = MapaTiles.celda_de_tile("camino")
		mapa.set_cell(0, Vector2i(10, y), celda[0], celda[1])
	for x in range(9, 12):
		for y in range(6, 8):
			var celda: Array = MapaTiles.celda_de_tile("tierra")
			mapa.set_cell(0, Vector2i(x, y), celda[0], celda[1])
	_poner_objeto("casa", 1, 1)
	_poner_objeto("roble", 17, 1)
	_poner_objeto("flores", 5, 2)
	_poner_objeto("flores", 14, 3)
	_poner_objeto("flores", 3, 8)
	_poner_objeto("flores", 16, 8)
	_poner_objeto("flores", 7, 9)
	_poner_objeto("arbusto", 1, 7)
	_poner_objeto("arbusto", 18, 5)
	_poner_objeto("barril", 13, 2)
	_poner_objeto("poste", 11, 9)
	_poner_objeto("cerca_h", 5, 0)
	_poner_objeto("cerca_h", 6, 0)
	_poner_objeto("cerca_h", 7, 0)
	_poner_objeto("cerca_h", 12, 0)
	_poner_objeto("cerca_h", 13, 0)
	_poner_objeto("cerca_h", 14, 0)
	# Velo de luz sobre la plaza (no bloquea toques). Vive en el
	# mundo para que el cambio de sub-escena lo limpie con todo.
	var capa_velo := CanvasLayer.new()
	capa_velo.layer = 1
	_mundo.add_child(capa_velo)
	var rect := ColorRect.new()
	rect.color = velo
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_velo.add_child(rect)


# Gran salon / arena de piedra: suelo de piedra, muros de
# ladrillo en los laterales y arriba, Gran Tablero de 10x10 en
# damero de piedra clara y oscura en el centro. Devuelve el rect
# del tablero en casillas (x0, y0, 10, 10).
func _construir_salon(ancho: int = 24, alto: int = 13, tablero_y0: int = 2, con_tablero: bool = true) -> Rect2i:
	var mapa := _nuevo_tilemap()
	_pintar_suelo(mapa, ancho, alto, ["piedra1", "piedra2"], 20261208)
	var x_tablero: int = (ancho - 10) / 2
	for x in range(ancho):
		var celda: Array = MapaTiles.celda_de_tile("ladrillo")
		mapa.set_cell(0, Vector2i(x, 0), celda[0], celda[1])
	for y in range(alto):
		var celda: Array = MapaTiles.celda_de_tile("ladrillo")
		mapa.set_cell(0, Vector2i(0, y), celda[0], celda[1])
		mapa.set_cell(0, Vector2i(ancho - 1, y), celda[0], celda[1])
	if con_tablero:
		_pintar_damero(mapa, x_tablero, tablero_y0, 10, "piedra1", "piedra_oscura")
		return Rect2i(x_tablero, tablero_y0, 10, 10)
	return Rect2i(x_tablero, tablero_y0, 10, 10)


# ------------------------------------------------------------------
# Personajes
# ------------------------------------------------------------------

# frames: {"idle": SpriteFrames, "caminar": {"abajo":..,"arriba":..,
# "izquierda":..,"derecha":..} (cada direccion opcional),
# "especial": .., "defender": .., "inclinarse": .., "hablar": ..}.
# Solo "idle" es obligatorio; las demas se usan si existen.
func _registrar_personaje(nombre: String, frames: Dictionary, pos: Vector2,
		escala: float = 1.0, tinte: Color = Color.WHITE, z: int = 0) -> AnimatedSprite2D:
	var sprite := AnimatedSprite2D.new()
	sprite.name = nombre
	sprite.sprite_frames = frames["idle"]
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = pos
	sprite.scale = Vector2(escala, escala)
	sprite.modulate = tinte
	sprite.z_index = z
	_mundo.add_child(sprite)
	sprite.play("idle")
	_personajes[nombre] = sprite
	_frames_pj[nombre] = frames
	return sprite


func _frames_caminar(nombre: String, direccion: Vector2) -> SpriteFrames:
	var conjunto: Dictionary = _frames_pj.get(nombre, {})
	var caminar = conjunto.get("caminar", {})
	if caminar is Dictionary:
		if absf(direccion.x) >= absf(direccion.y):
			var f = caminar.get("derecha" if direccion.x >= 0.0 else "izquierda")
			if f != null:
				return f
		else:
			var f2 = caminar.get("abajo" if direccion.y >= 0.0 else "arriba")
			if f2 != null:
				return f2
		# Caida: cualquier direccion que exista.
		for clave in ["abajo", "derecha", "izquierda", "arriba"]:
			if caminar.has(clave) and caminar[clave] != null:
				return caminar[clave]
	return conjunto.get("idle")


func _poner_frames(nombre: String, rol: String) -> void:
	var sprite: AnimatedSprite2D = _personajes.get(nombre)
	var conjunto: Dictionary = _frames_pj.get(nombre, {})
	if sprite == null or not conjunto.has(rol):
		return
	sprite.sprite_frames = conjunto[rol]
	sprite.play(rol)


# Casillas iniciales de un bando en un tablero n x n, como las
# pone el motor (ver animaciones.gd::_casillas_iniciales): las
# filas mas cercanas al jugador, solo casillas oscuras.
func _casillas_iniciales(n: int, blancas: bool, cantidad: int) -> Array:
	# Misma formula que animaciones.gd::_casillas_iniciales.
	var filas_por_bando: int = int(cantidad / (n / 2.0))
	var casillas: Array = []
	if blancas:
		for fila in range(n - filas_por_bando, n):
			for columna in range(n):
				if (fila + columna) % 2 == 1:
					casillas.append(Vector2i(fila, columna))
	else:
		for fila in range(0, filas_por_bando):
			for columna in range(n):
				if (fila + columna) % 2 == 1:
					casillas.append(Vector2i(fila, columna))
	return casillas


# Destinos de una formacion en coordenadas de MUNDO (fila, columna):
# las casillas iniciales del tablero n x n desplazadas por el
# origen del tablero en el mundo (fila0, col0).
func _destinos_formacion(n: int, blancas: bool, cantidad: int, fila0: int, col0: int) -> Array:
	var destinos: Array = []
	for c in _casillas_iniciales(n, blancas, cantidad):
		destinos.append(Vector2i(c.x + fila0, c.y + col0))
	return destinos


# Formacion instantanea (sin vuelo): los originales ya estan en
# su sitio. Las copias aparecen de golpe, en idle.
func _formacion_instantanea(nombre: String, destinos: Array, color_tinte: Color = Color(-1, -1, -1, -1)) -> void:
	var sprite: AnimatedSprite2D = _personajes.get(nombre)
	if sprite == null:
		return
	var tinte: Color = color_tinte if color_tinte.r >= 0.0 else sprite.modulate
	for destino in destinos:
		# El original ya esta en su casilla: no se duplica.
		if sprite.position.distance_to(_centro_casilla(destino.y, destino.x)) < 20.0:
			continue
		var copia := AnimatedSprite2D.new()
		copia.sprite_frames = _frames_pj[nombre]["idle"]
		copia.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		copia.position = _centro_casilla(destino.y, destino.x)
		copia.scale = sprite.scale
		copia.modulate = tinte
		_mundo.add_child(copia)
		copia.play("idle")
		_copias.append(copia)


# ------------------------------------------------------------------
# UI (igual que la escena 01: dialogo, SALTAR, titulo, fin)
# ------------------------------------------------------------------

func _construir_ui() -> void:
	var capa_ui := CanvasLayer.new()
	capa_ui.name = "CapaUI"
	capa_ui.layer = 10
	add_child(capa_ui)
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_ui.add_child(_flash)
	_velo_negro = ColorRect.new()
	_velo_negro.color = Color(0, 0, 0, 0)
	_velo_negro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_velo_negro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_ui.add_child(_velo_negro)
	_resplandor = ColorRect.new()
	_resplandor.color = Color(1.0, 0.8, 0.4, 0)
	_resplandor.set_anchors_preset(Control.PRESET_FULL_RECT)
	_resplandor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_ui.add_child(_resplandor)
	_dialogos = Dialogos.new()
	_dialogos.name = "Dialogos"
	capa_ui.add_child(_dialogos)
	_dialogos.dialogo_terminado.connect(_al_dialogo_cerrado)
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
	var textos: Array = _titulo_textos()
	_titulo_fondo = ColorRect.new()
	_titulo_fondo.color = Color(0.05, 0.04, 0.08, 0.0)
	_titulo_fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_titulo_fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_ui.add_child(_titulo_fondo)
	_titulo_principal = Label.new()
	_titulo_principal.text = Idioma.T(String(textos[0]))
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
	_titulo_sub.text = Idioma.T(String(textos[1])) if textos.size() > 1 else ""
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
	titulo_fin.text = Idioma.T(_nombre_fin())
	titulo_fin.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo_fin.add_theme_font_size_override("font_size", 28)
	titulo_fin.add_theme_color_override("font_color", COLOR_TITULO)
	columna.add_child(titulo_fin)
	var texto_fin := Label.new()
	texto_fin.text = "Sir Navi"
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
	# El toque que cierra el dialogo detiene su clip: la voz no
	# sigue sonando sobre el paso siguiente.
	if _voz != null:
		_voz.detener()


func _al_saltar() -> void:
	if terminada:
		return
	_saltado = true
	# El flag es publico y vale desde el instante del salto (el host
	# lo lee al terminar, pero tambien vale leerlo antes).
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
	for i in range(_pasos.size()):
		if gen != _generacion:
			return
		paso_actual = i
		paso_cambiado.emit(i)
		await _ejecutar_paso(_pasos[i], gen)
		if gen != _generacion:
			return
	_terminar()


func _esperar(segundos: float, gen: int) -> bool:
	await get_tree().create_timer(segundos).timeout
	return gen == _generacion


func _ejecutar_paso(paso: Dictionary, gen: int) -> void:
	match String(paso.get("tipo", "")):
		"ESCENA":
			var nombre: String = String(paso.get("escena", _subescena_actual))
			if paso_actual == 0 or nombre == _subescena_actual:
				# Primera escena (o la misma): fundido de entrada.
				modulate.a = 0.0
				var tween := create_tween()
				tween.tween_property(self, "modulate:a", 1.0, float(paso.get("duracion", 0.6)))
				await _esperar(float(paso.get("duracion", 0.6)), gen)
			else:
				# Cambio de sub-escena: fundido a negro, reconstruir,
				# fundido de vuelta. El velo se deja en 0.
				var t1 := create_tween()
				t1.tween_property(_velo_negro, "color:a", 1.0, 0.5)
				await _esperar(0.5, gen)
				if gen != _generacion:
					return
				_limpiar_mundo()
				_subescena_actual = nombre
				_construir_mundo(nombre)
				var t2 := create_tween()
				t2.tween_property(_velo_negro, "color:a", 0.0, 0.5)
				await _esperar(float(paso.get("duracion", 0.6)), gen)
		"CAMARA":
			var zoom: float = float(paso.get("zoom", 2.0))
			var centro: Vector2 = paso.get("centro", Vector2(320, 176))
			var tween := create_tween()
			tween.set_parallel(true)
			tween.tween_property(_camara, "zoom", Vector2(zoom, zoom),
				float(paso.get("duracion", 1.0))).set_trans(Tween.TRANS_SINE)
			tween.tween_property(_camara, "position", centro,
				float(paso.get("duracion", 1.0))).set_trans(Tween.TRANS_SINE)
			await _esperar(float(paso.get("duracion", 1.0)), gen)
		"CAMINAR":
			await _caminar_paso(paso, gen)
		"DIALOGO":
			_dialogo_cerrado = false
			# El contador es 1-based entre los DIALOGO de esta
			# escena, en orden de guion: asi lo pide el manifiesto.
			_contador_dialogo += 1
			if _voz != null:
				# Detiene el clip anterior antes de reproducir
				# este (lo hace reproducir_dialogo por dentro).
				_voz.reproducir_dialogo(_id_escena(), _contador_dialogo, _tierra_voz())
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
			match String(paso.get("accion", "")):
				"subir":
					_audio.reproducir("coronacion")
				"victoria":
					_audio.reproducir("victoria")
				"parar":
					_audio.parar_musica()
			# La musica es un compas, no un instante: medio segundo.
			await _esperar(0.5, gen)
		"TITULO":
			_mostrar_titulo()
			await _esperar(float(paso.get("duracion", 2.0)), gen)


func _caminar_paso(paso: Dictionary, gen: int) -> void:
	var quien: String = String(paso.get("quien", ""))
	var sprite: AnimatedSprite2D = _personajes.get(quien)
	if sprite == null:
		return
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
		sprite.sprite_frames = _frames_caminar(quien, direccion)
		sprite.play("caminar")
		var duracion: float = desde.distance_to(hasta) / velocidad
		var tween := create_tween()
		tween.tween_property(sprite, "position", hasta, duracion).set_trans(Tween.TRANS_LINEAR)
		await _esperar(duracion, gen)
		if gen != _generacion:
			return
	_poner_frames(quien, "idle")


func _accion_personaje(paso: Dictionary, gen: int) -> void:
	var quien: String = String(paso.get("quien", ""))
	var accion: String = String(paso.get("accion", ""))
	var duracion: float = float(paso.get("duracion", 1.0))
	match accion:
		"especial", "defender", "inclinarse", "hablar":
			_poner_frames(quien, accion)
			await _esperar(duracion, gen)
			if gen != _generacion:
				return
			_poner_frames(quien, "idle")
		"idle":
			_poner_frames(quien, "idle")
			await _esperar(duracion, gen)
		"caminar_hasta":
			var hasta: Vector2 = paso.get("hasta", Vector2.ZERO)
			var velocidad: float = float(paso.get("velocidad", 85.0))
			var sprite: AnimatedSprite2D = _personajes.get(quien)
			if sprite != null:
				var direccion: Vector2 = (hasta - sprite.position).normalized()
				sprite.sprite_frames = _frames_caminar(quien, direccion)
				sprite.play("caminar")
				var dur: float = sprite.position.distance_to(hasta) / velocidad
				var tween := create_tween()
				tween.tween_property(sprite, "position", hasta, dur).set_trans(Tween.TRANS_LINEAR)
				await _esperar(dur, gen)
				if gen != _generacion:
					return
				_poner_frames(quien, "idle")
		_:
			_accion_personaje_propia(paso, gen)
			await _esperar(duracion, gen)


func _efecto(paso: Dictionary, gen: int) -> void:
	var efecto: String = String(paso.get("efecto", ""))
	var duracion: float = float(paso.get("duracion", 1.0))
	match efecto:
		"pergamino_abrir":
			_asegurar_pergamino(paso.get("pos", Vector2(336, 178)))
			_pergamino.sprite_frames = _f_pergamino_abrir
			_pergamino.visible = true
			_pergamino.play("abrir")
			await _esperar(duracion, gen)
		"pergamino_uso":
			_asegurar_pergamino(paso.get("pos", Vector2(336, 178)))
			_pergamino.sprite_frames = _f_pergamino_uso
			_pergamino.visible = true
			_pergamino.play("uso")
			_mostrar_circulo(paso.get("circulo_pos", paso.get("pos", Vector2(336, 208))),
				float(paso.get("circulo_escala", 2.6)))
			await _esperar(duracion, gen)
			if gen != _generacion:
				return
			_pergamino.visible = false
		"circulo":
			_mostrar_circulo(paso.get("pos", Vector2(336, 208)),
				float(paso.get("escala", 2.6)))
			await _esperar(duracion, gen)
		"circulo_apagar":
			_apagar_circulo()
			await _esperar(duracion, gen)
		"destello":
			var tween := create_tween()
			tween.tween_property(_flash, "color:a", float(paso.get("alfa", 0.55)), 0.05)
			tween.tween_property(_flash, "color:a", 0.0, 0.18)
			await _esperar(duracion, gen)
		"chispas":
			_chispas_en(paso.get("pos", Vector2(336, 208)),
				int(paso.get("n", 10)), float(paso.get("radio", 46.0)))
			await _esperar(duracion, gen)
		"atenuar_luz":
			# Las runas se apagan: el pergamino deja de verse.
			if _pergamino != null:
				_pergamino.visible = false
			var t1 := create_tween()
			t1.tween_property(_velo_negro, "color:a", float(paso.get("a", 0.45)), duracion)
			await _esperar(duracion, gen)
		"avivar_luz":
			var t2 := create_tween()
			t2.tween_property(_velo_negro, "color:a", 0.0, duracion)
			var t3 := create_tween()
			t3.tween_property(_resplandor, "color:a", 0.22, duracion * 0.5)
			t3.tween_property(_resplandor, "color:a", 0.0, duracion * 0.5)
			await _esperar(duracion, gen)
		"medalla_brillo":
			_asegurar_moneda(paso.get("pos", Vector2(336, 176)))
			_moneda.visible = true
			_moneda.play("moneda")
			_chispas_en(paso.get("pos", Vector2(336, 176)), 8, 30.0)
			await _esperar(duracion, gen)
			if gen != _generacion:
				return
			_moneda.visible = false
		"formacion":
			# Las copias aparecen escalonadas con un pop (sin el
			# vuelo de la animacion de combate: esa la ejecuta el
			# host despues, plan §5.6.2/§5.6.4).
			var quien: String = String(paso.get("quien", ""))
			var destinos: Array = paso.get("destinos", [])
			var escalon: float = float(paso.get("escalon", 0.09))
			var tinte: Color = paso.get("modulate", Color(-1, -1, -1, -1))
			await _formacion_pop(quien, destinos, escalon, gen, tinte)
			await _esperar(duracion, gen)
		"pergamino_abrir_doble":
			# Los dos pergaminos a la vez (escena 06, paso 13).
			_asegurar_pergamino(paso.get("pos", Vector2(368, 324)))
			_asegurar_pergamino2(paso.get("pos2", Vector2(400, 36)))
			_pergamino.sprite_frames = _f_pergamino_abrir
			_pergamino.visible = true
			_pergamino.play("abrir")
			_pergamino2.sprite_frames = _f_pergamino_abrir
			_pergamino2.visible = true
			_pergamino2.play("abrir")
			await _esperar(duracion, gen)
		"pergamino_uso_doble":
			# Los dos pergaminos arden a la vez + circulo bajo cada
			# luchador + circulo mayor en el centro (escena 06, 14).
			_asegurar_pergamino(paso.get("pos", Vector2(368, 324)))
			_asegurar_pergamino2(paso.get("pos2", Vector2(400, 36)))
			_pergamino.sprite_frames = _f_pergamino_uso
			_pergamino.visible = true
			_pergamino.play("uso")
			_pergamino2.sprite_frames = _f_pergamino_uso
			_pergamino2.visible = true
			_pergamino2.play("uso")
			_mostrar_circulo(paso.get("circulo_pos", Vector2(368, 368)),
				float(paso.get("circulo_escala", 2.6)))
			_mostrar_circulo2(paso.get("circulo_pos2", Vector2(400, 80)),
				float(paso.get("circulo_escala", 2.6)))
			_mostrar_circulo_centro(paso.get("centro_pos", Vector2(384, 224)),
				float(paso.get("centro_escala", 4.0)))
			await _esperar(duracion, gen)
			if gen != _generacion:
				return
			_pergamino.visible = false
			_pergamino2.visible = false
		"tablero_iluminado":
			# El Gran Tablero se ilumina entero y el circulo del
			# centro se apaga despacio (escena 06, paso 21).
			var t4 := create_tween()
			t4.tween_property(_resplandor, "color:a", 0.3, duracion * 0.4)
			t4.tween_property(_resplandor, "color:a", 0.0, duracion * 0.6)
			_apagar_circulo()
			await _esperar(duracion, gen)
		"formacion_doble":
			# Los dos bandos a la vez (paso 10 de la escena 02):
			# se lanzan las dos formaciones en paralelo y se
			# espera a que termine la mas larga.
			var q1: String = String(paso.get("quien", ""))
			var q2: String = String(paso.get("quien2", ""))
			var d1: Array = paso.get("destinos", [])
			var d2: Array = paso.get("destinos2", [])
			var esc: float = float(paso.get("escalon", 0.09))
			_formacion_pop(q1, d1, esc, gen)
			_formacion_pop(q2, d2, esc, gen)
			await _esperar(float(maxi(d1.size(), d2.size())) * esc + 0.3, gen)
			await _esperar(duracion, gen)
		_:
			await _esperar(duracion, gen)


func _asegurar_pergamino(pos: Vector2) -> void:
	if _pergamino == null:
		_pergamino = AnimatedSprite2D.new()
		_pergamino.name = "Pergamino"
		_pergamino.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_pergamino.scale = Vector2(2, 2)
		_mundo.add_child(_pergamino)
	_pergamino.position = pos


func _asegurar_pergamino2(pos: Vector2) -> void:
	if _pergamino2 == null:
		_pergamino2 = AnimatedSprite2D.new()
		_pergamino2.name = "Pergamino2"
		_pergamino2.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_pergamino2.scale = Vector2(2, 2)
		_mundo.add_child(_pergamino2)
	_pergamino2.position = pos


func _crear_circulo(nombre: String, escala: float) -> Array:
	var circulo := AnimatedSprite2D.new()
	circulo.name = nombre
	circulo.sprite_frames = _f_circulo
	circulo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	circulo.modulate = Color(1.0, 0.9, 0.45, 0.95)
	circulo.scale = Vector2(escala, escala)
	_mundo.add_child(circulo)
	var halo := AnimatedSprite2D.new()
	halo.name = nombre + "Halo"
	halo.sprite_frames = _f_circulo
	halo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	halo.modulate = Color(1.0, 0.85, 0.3, 0.5)
	halo.scale = Vector2(escala * 1.3, escala * 1.3)
	_mundo.add_child(halo)
	return [circulo, halo]


func _mostrar_circulo(pos: Vector2, escala: float) -> void:
	if _circulo == null:
		var par: Array = _crear_circulo("Circulo", escala)
		_circulo = par[0]
		_halo = par[1]
	_mostrar_circulo_par(_circulo, _halo, pos, escala)


func _mostrar_circulo2(pos: Vector2, escala: float) -> void:
	if _circulo2 == null:
		var par: Array = _crear_circulo("Circulo2", escala)
		_circulo2 = par[0]
		_halo2 = par[1]
	_mostrar_circulo_par(_circulo2, _halo2, pos, escala)


func _mostrar_circulo_centro(pos: Vector2, escala: float) -> void:
	if _circulo_centro == null:
		var par: Array = _crear_circulo("CirculoCentro", escala)
		_circulo_centro = par[0]
		_halo_centro = par[1]
	_mostrar_circulo_par(_circulo_centro, _halo_centro, pos, escala)


func _mostrar_circulo_par(circulo: AnimatedSprite2D, halo: AnimatedSprite2D, pos: Vector2, escala: float) -> void:
	circulo.position = pos + Vector2(0, 10)
	circulo.scale = Vector2(escala, escala)
	circulo.visible = true
	circulo.play("circulo")
	halo.position = pos + Vector2(0, 10)
	halo.scale = Vector2(escala * 1.3, escala * 1.3)
	halo.visible = true
	halo.play("circulo")
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(circulo, "scale", Vector2(escala, escala), 1.2).from(Vector2(0.4, 0.4))
	tween.tween_property(halo, "scale", Vector2(escala * 1.3, escala * 1.3), 1.2).from(Vector2(0.6, 0.6))
	tween.tween_property(halo, "rotation", TAU, 8.0)


func _apagar_circulo() -> void:
	for par in [[_circulo, _halo], [_circulo2, _halo2], [_circulo_centro, _halo_centro]]:
		var circulo: AnimatedSprite2D = par[0]
		var halo: AnimatedSprite2D = par[1]
		if circulo == null:
			continue
		var tween := create_tween()
		tween.set_parallel(true)
		tween.tween_property(circulo, "modulate:a", 0.0, 0.8)
		tween.tween_property(halo, "modulate:a", 0.0, 0.8)
		tween.chain().tween_callback(_ocultar_circulos)


func _ocultar_circulos() -> void:
	for par in [[_circulo, _halo], [_circulo2, _halo2], [_circulo_centro, _halo_centro]]:
		var circulo: AnimatedSprite2D = par[0]
		var halo: AnimatedSprite2D = par[1]
		if circulo != null:
			circulo.visible = false
			circulo.modulate.a = 0.95
		if halo != null:
			halo.visible = false
			halo.modulate.a = 0.5


func _asegurar_moneda(pos: Vector2) -> void:
	if _moneda == null:
		_moneda = AnimatedSprite2D.new()
		_moneda.name = "Moneda"
		_moneda.sprite_frames = _f_moneda
		_moneda.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_moneda.scale = Vector2(2.0, 2.0)
		_moneda.z_index = 3
		_mundo.add_child(_moneda)
	_moneda.position = pos


func _chispas_en(pos: Vector2, n: int, radio: float) -> void:
	var gen := _generacion
	for i in range(n):
		if gen != _generacion:
			return
		var angulo: float = TAU * float(i) / float(n) + randf() * 0.6
		var p: Vector2 = pos + Vector2(cos(angulo), sin(angulo)) * radio
		var chispa := AnimatedSprite2D.new()
		chispa.sprite_frames = _f_chispa
		chispa.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		chispa.scale = Vector2(1.5, 1.5)
		chispa.modulate = Color(1.0, 0.84, 0.25)
		chispa.position = p
		_mundo.add_child(chispa)
		chispa.play("chispa")
		var tween := create_tween()
		tween.set_parallel(true)
		tween.tween_property(chispa, "position:y", p.y - 40.0, 0.9)
		tween.tween_property(chispa, "modulate:a", 0.0, 0.9)
		tween.chain().tween_callback(chispa.queue_free)
		await get_tree().create_timer(0.12).timeout


func _formacion_pop(quien: String, destinos: Array, escalon: float, gen: int, color_tinte: Color = Color(-1, -1, -1, -1)) -> void:
	var sprite: AnimatedSprite2D = _personajes.get(quien)
	if sprite == null:
		return
	var tinte: Color = color_tinte if color_tinte.r >= 0.0 else sprite.modulate
	for destino in destinos:
		if gen != _generacion:
			return
		# El original ya esta en su casilla: no se duplica.
		if sprite.position.distance_to(_centro_casilla(destino.y, destino.x)) < 20.0:
			continue
		var copia := AnimatedSprite2D.new()
		copia.sprite_frames = _frames_pj[quien]["idle"]
		copia.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		copia.position = _centro_casilla(destino.y, destino.x)
		copia.scale = Vector2(0.01, 0.01)
		copia.modulate = tinte
		_mundo.add_child(copia)
		copia.play("idle")
		_copias.append(copia)
		var tween := create_tween()
		tween.tween_property(copia, "scale", sprite.scale, 0.25).set_trans(Tween.TRANS_BACK)
		_chispa_simple(copia.position)
		await get_tree().create_timer(escalon).timeout


func _chispa_simple(pos: Vector2) -> void:
	var chispa := AnimatedSprite2D.new()
	chispa.sprite_frames = _f_chispa
	chispa.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	chispa.scale = Vector2(1.5, 1.5)
	chispa.modulate = Color(1.0, 0.84, 0.25)
	chispa.position = pos
	_mundo.add_child(chispa)
	chispa.play("chispa")
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(chispa, "position:y", pos.y - 30.0, 0.7)
	tween.tween_property(chispa, "modulate:a", 0.0, 0.7)
	tween.chain().tween_callback(chispa.queue_free)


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
	_al_terminar_integrado()
