# npc_mapa.gd
# Un NPC, entrenador o jefe parado en el mapa. Sprite del aldeano de
# Tiny Tileset (town_npcs_lite_v1): todos los personajes humanos usan
# esa tira y se distinguen por tinte y tamano; los jefes van dorados
# y mas grandes. El arte propio de cada jefe queda pendiente (ver
# INTEGRACION.md).
# Este script NO abre dialogos ni combates: solo marca el punto de
# contacto. La escena del mapa emite las senales que el sistema de
# dialogos y el de combate deben escuchar.
#
# CAMINANTES (v0.2.1): un NPC con "caminante": true en sus datos
# patrulla un segmento recto de 4-6 casillas (ida y vuelta, 2
# casillas/s, pausa en cada extremo) con las 4 tiras de caminar del
# aldeano. Solo pisa casillas transitables (Callable puede_pasar,
# como el jugador); si el destino se bloquea, espera en el extremo.
# hablar() lo congela y dejar_de_hablar() lo reanuda; la escena del
# mapa tambien lo congela con pausado = true al desactivarse.
extends Node2D

const TAM_TILE := 32

const TIRA_IDLE := "res://assets/villager_man_idle_down.png"
const TIRA_HABLAR := "res://assets/villager_man_talk_down.png"
const TIRAS_ANDAR := {
	"abajo": "res://assets/villager_man_walk_down.png",
	"arriba": "res://assets/villager_man_walk_up.png",
	"izquierda": "res://assets/villager_man_walk_left.png",
	"derecha": "res://assets/villager_man_walk_right.png",
}

var datos := {}
var id_npc := ""
var nombre := ""
var rol := "" # "npc" | "entrenador" | "jefe"
var region_id := ""
var casilla := Vector2i(0, 0)
# La escena pone aqui su es_transitable para que el caminante solo
# pise casillas libres (igual que jugador_mapa.puede_pasar).
var puede_pasar: Callable

# Patrulla (solo caminantes).
var caminante := false
var patrulla: Array = []
var velocidad := 2.0 # casillas por segundo
var pausa := 1.5 # segundos en cada extremo
# Pausa puesta por la escena (dialogo abierto, mapa desactivado,
# minimapa abierto): el caminante se queda quieto.
var pausado := false

var _sprite: AnimatedSprite2D
var _burbuja: Label
var _pausado_hablando := false
var _paso_en_curso := false
var _desde := Vector2.ZERO
var _hasta := Vector2.ZERO
var _progreso := 0.0
var _destino_indice := 1
var _pausa_restante := 0.0


func configurar(d: Dictionary, id_region: String, pasar: Callable = Callable()) -> void:
	datos = d
	id_npc = d["id"]
	nombre = d["nombre"]
	rol = d["rol"]
	region_id = id_region
	casilla = d["posicion"]
	puede_pasar = pasar
	caminante = bool(d.get("caminante", false))
	if caminante:
		patrulla = d.get("patrulla", [])
		velocidad = float(d.get("velocidad", 2.0))
		pausa = float(d.get("pausa", 1.5))
		# La patrulla arranca en el extremo A y camina hacia el B.
		_destino_indice = 1 if patrulla.size() == 2 else 0
	position = Vector2((float(casilla.x) + 0.5) * TAM_TILE,
		(float(casilla.y) + 0.5) * TAM_TILE)
	# _ready ya corrio al hacer add_child: aplicar tinte y tamano ahora.
	if _sprite != null:
		_sprite.modulate = datos.get("tinte", Color.WHITE)
		_sprite.scale = Vector2.ONE * float(datos.get("escala", 1.0))


func _ready() -> void:
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = _crear_frames()
	_sprite.play("idle")
	_sprite.modulate = datos.get("tinte", Color.WHITE)
	_sprite.scale = Vector2.ONE * float(datos.get("escala", 1.0))
	add_child(_sprite)

	# Senal "!" sobre la cabeza: se enciende cuando el jugador esta
	# al lado y puede hablar.
	_burbuja = Label.new()
	_burbuja.text = "!"
	_burbuja.add_theme_font_size_override("font_size", 28)
	_burbuja.add_theme_color_override("font_color", Color(1.0, 0.84, 0.3))
	_burbuja.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_burbuja.add_theme_constant_override("outline_size", 6)
	_burbuja.position = Vector2(-6, -44)
	_burbuja.visible = false
	add_child(_burbuja)


func _crear_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.add_animation("idle")
	frames.set_animation_speed("idle", 4.0)
	frames.set_animation_loop("idle", true)
	_agregar_tira(frames, "idle", TIRA_IDLE, 4)
	frames.add_animation("hablar")
	frames.set_animation_speed("hablar", 6.0)
	frames.set_animation_loop("hablar", true)
	_agregar_tira(frames, "hablar", TIRA_HABLAR, 6)
	for direccion in TIRAS_ANDAR:
		var nombre_anim: String = "andar_" + direccion
		frames.add_animation(nombre_anim)
		frames.set_animation_speed(nombre_anim, 8.0)
		frames.set_animation_loop(nombre_anim, true)
		_agregar_tira(frames, nombre_anim, TIRAS_ANDAR[direccion], 6)
	return frames


func _agregar_tira(frames: SpriteFrames, animacion: String, ruta: String, cantidad: int) -> void:
	var textura: Texture2D = load(ruta)
	for i in range(cantidad):
		var atlas := AtlasTexture.new()
		atlas.atlas = textura
		atlas.region = Rect2(i * TAM_TILE, 0, TAM_TILE, TAM_TILE)
		frames.add_frame(animacion, atlas)


# El jugador esta pegado a este NPC (casilla adyacente).
func jugador_al_lado(casilla_jugador: Vector2i) -> bool:
	var diferencia: Vector2i = (casilla_jugador - casilla).abs()
	return diferencia.x + diferencia.y == 1


func mostrar_burbuja(mostrar: bool) -> void:
	_burbuja.visible = mostrar


# Se llama al hablar: el NPC gesticula y devuelve sus datos para que
# la escena emita la senal al sistema de dialogos/combate. Un caminante
# se congela mientras habla (y mientras el mapa esta desactivado).
func hablar() -> Dictionary:
	_pausado_hablando = true
	_paso_en_curso = false
	_sprite.play("hablar")
	return datos


func dejar_de_hablar() -> void:
	_pausado_hablando = false
	_sprite.play("idle")


func _process(delta: float) -> void:
	if not caminante or pausado or _pausado_hablando:
		return
	if patrulla.size() != 2:
		return
	if _paso_en_curso:
		_progreso += delta * velocidad
		if _progreso >= 1.0:
			position = _hasta
			_paso_en_curso = false
			_sprite.play("idle")
		else:
			position = _desde.lerp(_hasta, _progreso)
		return
	if _pausa_restante > 0.0:
		_pausa_restante -= delta
		return
	var destino: Vector2i = patrulla[_destino_indice]
	if casilla == destino:
		# Extremo alcanzado: pausa y vuelta.
		_destino_indice = 1 - _destino_indice
		_pausa_restante = pausa
		_sprite.play("idle")
		return
	var dir := Vector2i.ZERO
	if destino.x != casilla.x:
		dir = Vector2i(sign(destino.x - casilla.x), 0)
	else:
		dir = Vector2i(0, sign(destino.y - casilla.y))
	var siguiente: Vector2i = casilla + dir
	if puede_pasar.is_valid() and not puede_pasar.call(siguiente):
		# El destino se bloqueo (otro NPC, el jugador): esperar en
		# el extremo sin forzar el paso.
		_destino_indice = 1 - _destino_indice
		_pausa_restante = pausa
		return
	# Como el jugador: la casilla se actualiza AL INICIAR el paso.
	casilla = siguiente
	_desde = position
	_hasta = Vector2((float(siguiente.x) + 0.5) * TAM_TILE,
		(float(siguiente.y) + 0.5) * TAM_TILE)
	_progreso = 0.0
	_paso_en_curso = true
	_sprite.play("andar_" + _nombre_direccion(dir))


func _nombre_direccion(direccion: Vector2i) -> String:
	if direccion == Vector2i(0, -1):
		return "arriba"
	if direccion == Vector2i(0, 1):
		return "abajo"
	if direccion == Vector2i(-1, 0):
		return "izquierda"
	return "derecha"
