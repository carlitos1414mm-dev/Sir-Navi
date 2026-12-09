# npc_entrenamiento.gd
# NPC de ambiente entrenando (v0.2.1): un caballero o un picaro que
# repite en bucle movimientos de combate con las animaciones que ya
# existen (pose especial con la espada, pasos, giros). NO se le puede
# hablar, no abre dialogo ni combate, no bloquea el paso (la escena
# no lo mete en _npcs ni en es_transitable) y no afecta al guardado.
# Se distingue de los caminantes y de los entrenadores por el sprite
# (caballero/picaro en vez de aldeano) y por el tinte azul/rojo que le
# pone la escena, y esta siempre en una zona de entrenamiento
# (plaza, patio o claro). La escena lo congela con pausado = true.
extends Node2D

const TAM_TILE := 32

# Ciclo de entrenamiento: guardia, pasos, pose especial, giro.
const CICLO := [
	["idle_abajo", 1.2],
	["andar_abajo", 1.0],
	["especial", 1.6],
	["andar_derecha", 0.8],
	["andar_izquierda", 0.8],
]

var pausado := false

var _sprite: AnimatedSprite2D
var _fase := 0
var _restante := 0.0


func configurar(d: Dictionary) -> void:
	var casilla: Vector2i = d["posicion"]
	position = Vector2((float(casilla.x) + 0.5) * TAM_TILE,
		(float(casilla.y) + 0.5) * TAM_TILE)
	if _sprite != null:
		_sprite.modulate = d.get("tinte", Color.WHITE)
		_aplicar_sprite(String(d.get("sprite", "knight")))


func _ready() -> void:
	_sprite = AnimatedSprite2D.new()
	add_child(_sprite)
	_aplicar_sprite("knight")
	_fase = 0
	_restante = float(CICLO[0][1])
	_sprite.play(String(CICLO[0][0]))


func _aplicar_sprite(tipo: String) -> void:
	if tipo == "rogue":
		_sprite.sprite_frames = _crear_frames(
			"res://assets/rogue_idle_down.png",
			{"abajo": "res://assets/rogue_walk_down.png",
				"arriba": "res://assets/rogue_walk_up.png",
				"izquierda": "res://assets/rogue_walk_left.png",
				"derecha": "res://assets/rogue_walk_right.png"},
			"res://assets/rogue_special_down.png", 7)
	else:
		_sprite.sprite_frames = _crear_frames(
			"res://assets/knight_idle_down.png",
			{"abajo": "res://assets/knight_walk_down.png",
				"arriba": "res://assets/knight_walk_up.png",
				"izquierda": "res://assets/knight_walk_left.png",
				"derecha": "res://assets/knight_walk_right.png"},
			"res://assets/knight_special_down.png", 8)


func _crear_frames(idle: String, andar: Dictionary, especial: String, cuadros_especial: int) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.add_animation("idle_abajo")
	frames.set_animation_speed("idle_abajo", 5.0)
	frames.set_animation_loop("idle_abajo", true)
	_agregar_tira(frames, "idle_abajo", idle, 4)
	for direccion in andar:
		var nombre_anim: String = "andar_" + direccion
		frames.add_animation(nombre_anim)
		frames.set_animation_speed(nombre_anim, 8.0)
		frames.set_animation_loop(nombre_anim, true)
		_agregar_tira(frames, nombre_anim, String(andar[direccion]), 6)
	frames.add_animation("especial")
	frames.set_animation_speed("especial", 10.0)
	frames.set_animation_loop("especial", true)
	_agregar_tira(frames, "especial", especial, cuadros_especial)
	return frames


func _agregar_tira(frames: SpriteFrames, animacion: String, ruta: String, cantidad: int) -> void:
	var textura: Texture2D = load(ruta)
	for i in range(cantidad):
		var atlas := AtlasTexture.new()
		atlas.atlas = textura
		atlas.region = Rect2(i * TAM_TILE, 0, TAM_TILE, TAM_TILE)
		frames.add_frame(animacion, atlas)


func _process(delta: float) -> void:
	if pausado:
		return
	_restante -= delta
	if _restante > 0.0:
		return
	_fase = (_fase + 1) % CICLO.size()
	_restante = float(CICLO[_fase][1])
	_sprite.play(String(CICLO[_fase][0]))
