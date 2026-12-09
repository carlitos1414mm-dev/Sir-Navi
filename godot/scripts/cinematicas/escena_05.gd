# escena_05.gd
# Cinematica 5 — "El Gran Hechizo (×20)" (20 pasos, ver
# ../cinematicas/escena-05-gran-hechizo-x20.md).
# Overlay sobre main.gd, entre los entrenadores de Internacional
# y la escena 06. El ×20 real lo ejecuta el host con
# animar_intro_x12(cantidad=20) DESPUES de la escena 06
# (plan §5.6.4); aqui la formacion es un tableau con pop
# escalonado (~0,12 s), circulo mas grande y destello mas largo.
# El otro lado del tablero queda vacio a proposito: lo llena
# Solrac en la escena 06.
# Sin class_name: se carga por ruta con preload().
extends "res://scripts/cinematicas/base_cinematica.gd"

const RETRATO_NAVI := "res://assets/knight_idle_down.png"

# Arena 24x16, tablero x7..16, y2..11 (centro 384,224).
const CENTRO_ARENA := Vector2(384, 256)
# Original de Navi: casilla inicial (fila 9, col 4) -> mundo (368,368).
const POS_NAVI := Vector2(368, 368)


func _id_escena() -> String:
	return "escena_05"


func _guion() -> Array:
	return [
		{"tipo": "ESCENA", "escena": "arena", "duracion": 0.6},
		{"tipo": "CAMARA", "zoom": 1.5, "centro": CENTRO_ARENA, "duracion": 2.0},
		{"tipo": "CAMINAR", "quien": "navi",
			"ruta": [Vector2(368, 496), POS_NAVI], "velocidad": 85.0},
		{"tipo": "DIALOGO", "nombre": "Sir Navi", "retrato": RETRATO_NAVI,
			"texto": "Veinte piezas. Cuatro filas de cinco. El tablero grande no perdona, abuelo. Lo sé. Y aun así, aquí estoy."},
		{"tipo": "MUSICA", "accion": "subir"},
		{"tipo": "PERSONAJE", "quien": "navi", "accion": "especial", "duracion": 1.5},
		{"tipo": "EFECTO", "efecto": "pergamino_abrir", "pos": Vector2(368, 324), "duracion": 0.9},
		{"tipo": "EFECTO", "efecto": "pergamino_uso", "pos": Vector2(368, 324),
			"circulo_pos": POS_NAVI, "circulo_escala": 3.4, "duracion": 2.6},
		{"tipo": "ESPERA", "duracion": 2.0},
		{"tipo": "EFECTO", "efecto": "destello", "alfa": 0.7, "duracion": 0.3},
		{"tipo": "CAMARA", "zoom": 2.4, "centro": POS_NAVI, "duracion": 1.0},
		{"tipo": "EFECTO", "efecto": "formacion",
			"quien": "navi",
			"destinos": _destinos_formacion(10, true, 20, 2, 7),
			"escalon": 0.12, "duracion": 0.5},
		{"tipo": "CAMARA", "zoom": 1.5, "centro": CENTRO_ARENA, "duracion": 1.5},
		{"tipo": "EFECTO", "efecto": "circulo_apagar", "duracion": 0.8},
		{"tipo": "DIALOGO", "nombre": "Sir Navi", "retrato": RETRATO_NAVI,
			"texto": "Veinte. Somos veinte. Un ejército entero... y todos soy yo."},
		{"tipo": "DIALOGO", "nombre": "Sir Navi", "retrato": RETRATO_NAVI,
			"texto": "Por las cuatro medallas. Por las reglas rotas. Por vos, abuelo, que moristeis guardándolas."},
		{"tipo": "PERSONAJE", "quien": "navi", "accion": "defender", "duracion": 1.0},
		{"tipo": "CAMARA", "zoom": 1.5, "centro": CENTRO_ARENA, "duracion": 1.5},
		{"tipo": "TITULO", "duracion": 2.0},
		{"tipo": "ESPERA", "duracion": 2.0},
	]


func _titulo_textos() -> Array:
	return ["EL GRAN HECHIZO", "Veinte contra veinte"]


func _nombre_fin() -> String:
	return "Fin de la escena 5"


func _con_musica() -> bool:
	return false


func _primera_subescena() -> String:
	return "arena"


func _construir_mundo(nombre: String) -> void:
	if nombre != "arena":
		return
	_construir_salon(24, 16, 2, true)
	_poner_antorcha(6, 1)
	_poner_antorcha(17, 1)
	_poner_antorcha(6, 12)
	_poner_antorcha(17, 12)
	var frames_navi: Dictionary = {
		"idle": _crear_frames("res://assets/knight_idle_up.png", 4, 32, 32, "idle", 5.0, true),
		"caminar": {
			"arriba": _crear_frames("res://assets/knight_walk_up.png", 6, 32, 32, "caminar", 8.0, true),
			"abajo": _crear_frames("res://assets/knight_walk_down.png", 6, 32, 32, "caminar", 8.0, true),
		},
		"especial": _crear_frames("res://assets/knight_special_up.png", 8, 32, 32, "especial", 12.0, false),
		"defender": _crear_frames("res://assets/knight_defend_up.png", 5, 32, 32, "defender", 4.0, true),
	}
	_registrar_personaje("navi", frames_navi, Vector2(368, 496))
