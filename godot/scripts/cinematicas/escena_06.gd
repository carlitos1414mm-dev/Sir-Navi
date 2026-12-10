# escena_06.gd
# Cinematica 6 — "El encuentro con Solrac" (23 pasos, ver
# ../cinematicas/escena-06-encuentro-con-solrac.md).
# Overlay sobre main.gd, justo despues de la escena 05.
# Puesta en escena segun la imagen de referencia (solo composicion,
# no es un asset): tablero de piedra 10x10 de noche, antorchas en
# las cuatro esquinas, ejercito de Navi abajo con la espada
# levantada, Solrac arriba con los brazos levantados, circulo
# dorado en el centro. Todo con sprites/tiles Tiny Tileset.
# Solrac es el aldeano dorado a 1,35x, como todos los jefes; su
# ejercito son picaros con tinte oscuro. Los brazos levantados se
# sugieren con villager_man_talk_down + el destello (no existe
# strip de "brazos levantados" en el pack).
# Sin class_name: se carga por ruta con preload().
extends "res://scripts/cinematicas/base_cinematica.gd"

const RETRATO_NAVI := "res://assets/knight_idle_down.png"

# Arena 24x16, tablero x7..16, y2..11 (centro 384,224).
const CENTRO_ARENA := Vector2(384, 256)
const CENTRO_TABLERO := Vector2(384, 224)
# Originales: Navi (fila 9, col 4) -> (368,368); Solrac (fila 0,
# col 5) -> (400,80).
const POS_NAVI := Vector2(368, 368)
const POS_SOLRAC := Vector2(400, 80)


func _id_escena() -> String:
	return "escena_06"


func _guion() -> Array:
	return [
		{"tipo": "ESCENA", "escena": "arena", "duracion": 0.6},
		{"tipo": "CAMARA", "zoom": 1.5, "centro": CENTRO_ARENA, "duracion": 2.0},
		{"tipo": "DIALOGO", "nombre": "Sir Navi", "retrato": RETRATO_NAVI,
			"texto": "Ya estoy aquí. Veinte contra veinte. Que empiece el examen."},
		{"tipo": "MUSICA", "accion": "parar"},
		{"tipo": "EFECTO", "efecto": "avivar_luz", "duracion": 1.0},
		{"tipo": "CAMINAR", "quien": "solrac",
			"ruta": [Vector2(400, 16), POS_SOLRAC], "velocidad": 60.0},
		{"tipo": "CAMARA", "zoom": 2.4, "centro": POS_SOLRAC, "duracion": 1.0},
		{"tipo": "DIALOGO", "nombre": "Sumo Sacerdote Solrac", "retrato": "",
			"texto": "Así que vos sois el retador. Cuatro medallas, un pergamino antiguo y un largo camino."},
		{"tipo": "DIALOGO", "nombre": "Sir Navi", "retrato": RETRATO_NAVI,
			"texto": "Soy Sir Navi, nieto del último guardián del Imperio. Vengo a reunir las reglas que se rompieron."},
		{"tipo": "DIALOGO", "nombre": "Sumo Sacerdote Solrac", "retrato": "",
			"texto": "Todos los que llegan dicen lo mismo, caballero. No os conozco ni os odio: custodio el Gran Tablero. Y el tablero es el examen."},
		{"tipo": "DIALOGO", "nombre": "Sumo Sacerdote Solrac", "retrato": "",
			"texto": "Vos buscáis unir las reglas. Yo las guardo hasta que alguien las gane. Lanzad vuestro hechizo, y yo invocaré el mío. El mismo pergamino, el mismo tablero."},
		{"tipo": "PERSONAJE", "accion": "espejo", "duracion": 1.5},
		{"tipo": "EFECTO", "efecto": "pergamino_abrir_doble",
			"pos": Vector2(368, 324), "pos2": Vector2(400, 36), "duracion": 1.2},
		{"tipo": "EFECTO", "efecto": "pergamino_uso_doble",
			"pos": Vector2(368, 324), "pos2": Vector2(400, 36),
			"circulo_pos": POS_NAVI, "circulo_pos2": POS_SOLRAC,
			"centro_pos": CENTRO_TABLERO, "circulo_escala": 2.6, "centro_escala": 4.0,
			"duracion": 2.6},
		{"tipo": "EFECTO", "efecto": "destello", "alfa": 0.7, "duracion": 0.3},
		{"tipo": "EFECTO", "efecto": "formacion",
			"quien": "ejercito_solrac",
			"destinos": _destinos_formacion(10, false, 20, 2, 7),
			"modulate": Color(0.5, 0.5, 0.6),
			"escalon": 0.12, "duracion": 0.5},
		{"tipo": "CAMARA", "zoom": 1.5, "centro": CENTRO_ARENA, "duracion": 1.5},
		{"tipo": "ESPERA", "duracion": 1.0},
		{"tipo": "DIALOGO", "nombre": "Sumo Sacerdote Solrac", "retrato": "",
			"texto": "Veinte contra veinte. El tablero más grande, el hechizo más amplio. Que hable el juego."},
		{"tipo": "DIALOGO", "nombre": "Sir Navi", "retrato": RETRATO_NAVI,
			"texto": "Que hable el juego. Por mi abuelo, y por todas las reglas."},
		{"tipo": "EFECTO", "efecto": "tablero_iluminado", "duracion": 1.0},
		{"tipo": "TITULO", "duracion": 2.0},
		{"tipo": "ESPERA", "duracion": 2.0},
	]


func _titulo_textos() -> Array:
	return ["LA FINAL", "Veinte contra veinte"]


func _nombre_fin() -> String:
	return "Fin de la escena 6"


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
		"especial": _crear_frames("res://assets/knight_special_up.png", 8, 32, 32, "especial", 12.0, false),
	}
	_registrar_personaje("navi", frames_navi, POS_NAVI)
	# Los veinte de Navi ya estan en formacion (la escena 05 los
	# formo; si se salto, aqui ya estan: el paso 2 lo asume).
	_formacion_instantanea("navi", _destinos_formacion(10, true, 20, 2, 7))
	# Navi al frente, con la espada levantada (la pose se queda en
	# el ultimo cuadro: espada arriba, como la imagen de referencia).
	_poner_frames("navi", "especial")
	var frames_solrac: Dictionary = {
		"idle": _crear_frames("res://assets/villager_man_idle_down.png", 4, 32, 32, "idle", 4.0, true),
		"caminar": {
			"abajo": _crear_frames("res://assets/villager_man_walk_down.png", 6, 32, 32, "caminar", 8.0, true),
		},
		"hablar": _crear_frames("res://assets/villager_man_talk_down.png", 6, 32, 32, "hablar", 6.0, true),
	}
	_registrar_personaje("solrac", frames_solrac, Vector2(400, 16), 1.35, Color(1.0, 0.84, 0.3))
	# El ejercito de Solrac: picaros con tinte oscuro. El personaje
	# es invisible (solo presta sus frames y su posicion al original
	# para la formacion del paso 16).
	var frames_ejercito: Dictionary = {
		"idle": _crear_frames("res://assets/rogue_idle_down.png", 4, 32, 32, "idle", 5.0, true),
	}
	var ejercito: AnimatedSprite2D = _registrar_personaje("ejercito_solrac",
		frames_ejercito, POS_SOLRAC, 1.0, Color(0.5, 0.5, 0.6))
	ejercito.visible = false


func _accion_personaje_propia(paso: Dictionary, _gen: int) -> void:
	# El espejo (paso 12): Navi levanta la espada y Solrac levanta
	# los brazos a la vez (talk_down: no hay strip de brazos
	# levantados en el pack; el gesto lo sugiere el hechizo).
	if String(paso.get("accion", "")) == "espejo":
		_poner_frames("navi", "especial")
		_poner_frames("solrac", "hablar")
