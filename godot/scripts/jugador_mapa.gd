# jugador_mapa.gd
# El jugador caminando por el mapa (vista cenital, movimiento por
# casillas como en los RPG clasicos). El sprite es el caballero de
# Tiny Tileset (top_down_heroes_lite), el mismo de las piezas blancas
# del tablero en main.gd.
# La escena que lo usa pone en "puede_pasar" un Callable que responde
# si una casilla es transitable; este script no conoce el mapa.
extends Node2D

const TAM_TILE := 32
const VELOCIDAD := 6.0 # casillas por segundo

# Tiras del caballero: 4 frames idle (32x32), 6 frames andar (32x32).
const TIRA_IDLE_ABAJO := "res://assets/knight_idle_down.png"
const TIRAS_ANDAR := {
	"abajo": "res://assets/knight_walk_down.png",
	"arriba": "res://assets/knight_walk_up.png",
	"izquierda": "res://assets/knight_walk_left.png",
	"derecha": "res://assets/knight_walk_right.png",
}

var puede_pasar: Callable

var casilla_actual := Vector2i(0, 0)
var moviendose := false

var _desde := Vector2.ZERO
var _hasta := Vector2.ZERO
var _progreso := 0.0
var _direccion := Vector2i(0, 1)
var _sprite: AnimatedSprite2D


func _ready() -> void:
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = _crear_frames()
	_sprite.play("idle_abajo")
	add_child(_sprite)


func _crear_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.add_animation("idle_abajo")
	frames.set_animation_speed("idle_abajo", 5.0)
	frames.set_animation_loop("idle_abajo", true)
	_agregar_tira(frames, "idle_abajo", TIRA_IDLE_ABAJO, 4)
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


# Coloca al jugador en una casilla (centro de la casilla).
func colocar_en(casilla: Vector2i) -> void:
	casilla_actual = casilla
	moviendose = false
	position = _centro_casilla(casilla)
	_sprite.play("idle_abajo")


func centro_casilla(casilla: Vector2i) -> Vector2:
	return _centro_casilla(casilla)


func _centro_casilla(casilla: Vector2i) -> Vector2:
	return Vector2((float(casilla.x) + 0.5) * TAM_TILE,
		(float(casilla.y) + 0.5) * TAM_TILE)


# Intenta dar un paso en una direccion. Devuelve false si ya se esta
# moviendo o si la casilla destino no es transitable.
func intentar_paso(direccion: Vector2i) -> bool:
	if moviendose:
		return false
	if direccion == Vector2i.ZERO:
		return false
	var destino: Vector2i = casilla_actual + direccion
	if puede_pasar.is_valid() and not puede_pasar.call(destino):
		return false
	_direccion = direccion
	_desde = position
	_hasta = _centro_casilla(destino)
	_progreso = 0.0
	moviendose = true
	casilla_actual = destino
	_sprite.play("andar_" + _nombre_direccion(direccion))
	return true


func _nombre_direccion(direccion: Vector2i) -> String:
	if direccion == Vector2i(0, -1):
		return "arriba"
	if direccion == Vector2i(0, 1):
		return "abajo"
	if direccion == Vector2i(-1, 0):
		return "izquierda"
	return "derecha"


func _process(delta: float) -> void:
	if not moviendose:
		return
	_progreso += delta * VELOCIDAD
	if _progreso >= 1.0:
		position = _hasta
		moviendose = false
		_sprite.play("idle_abajo")
	else:
		position = _desde.lerp(_hasta, _progreso)
