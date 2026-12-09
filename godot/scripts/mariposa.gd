# mariposa.gd
# Mariposa ambiental (v0.2.1): vuela en circulos pequenos alrededor
# de un centro, sin colision y sin entrar en es_transitable(). No es
# un NPC: no se le habla ni bloquea nada. La escena la congela con
# pausado = true (dialogo, minimapa, mapa desactivado).
extends Node2D

const TAM_TILE := 32
const TIRA := "res://assets/butterfly_fly.png"

var pausado := false

var _sprite: AnimatedSprite2D
var _centro := Vector2.ZERO
var _angulo := 0.0


func configurar(casilla_centro: Vector2i) -> void:
	_centro = Vector2((float(casilla_centro.x) + 0.5) * TAM_TILE,
		(float(casilla_centro.y) + 0.5) * TAM_TILE)
	position = _centro


func _ready() -> void:
	_sprite = AnimatedSprite2D.new()
	var frames := SpriteFrames.new()
	frames.add_animation("volar")
	frames.set_animation_speed("volar", 8.0)
	frames.set_animation_loop("volar", true)
	var textura: Texture2D = load(TIRA)
	for i in range(6):
		var atlas := AtlasTexture.new()
		atlas.atlas = textura
		atlas.region = Rect2(i * TAM_TILE, 0, TAM_TILE, TAM_TILE)
		frames.add_frame("volar", atlas)
	_sprite.sprite_frames = frames
	_sprite.play("volar")
	# Por encima del suelo y de las flores, por debajo de los tejados.
	_sprite.z_index = 5
	add_child(_sprite)


func _process(delta: float) -> void:
	if pausado:
		return
	_angulo += delta * 0.9
	position = _centro + Vector2(cos(_angulo) * 48.0, sin(_angulo * 2.0) * 20.0)
