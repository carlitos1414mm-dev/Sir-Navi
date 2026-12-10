# escena_04.gd
# Cinematica 4 — "La llegada a la capital" (22 pasos, ver
# ../cinematicas/escena-04-llegada-a-la-capital.md).
# change_scene desde mapa_region.gd al entrar por primera vez a
# Internacional. Solrac NO aparece aqui: solo se le nombra como
# "el Campeon" (su encuentro es la escena 06).
# Sin class_name: se carga por ruta con preload().
extends "res://scripts/cinematicas/base_cinematica.gd"

const RETRATO_NAVI := "res://assets/knight_idle_down.png"

# Arena 24x16, tablero x7..16, y2..11 (centro 384,224).
const CENTRO_ARENA := Vector2(384, 256)
const CENTRO_TABLERO := Vector2(384, 224)
const CENTRO_PUERTAS := Vector2(384, 256)


func _id_escena() -> String:
	return "escena_04"


func _guion() -> Array:
	return [
		{"tipo": "ESCENA", "escena": "puertas", "duracion": 0.6},
		{"tipo": "CAMARA", "zoom": 1.5, "centro": CENTRO_PUERTAS, "duracion": 2.0},
		{"tipo": "CAMINAR", "quien": "navi",
			"ruta": [Vector2(384, 448), Vector2(384, 352)], "velocidad": 85.0},
		{"tipo": "DIALOGO", "nombre": "Sir Navi", "retrato": RETRATO_NAVI,
			"texto": "Cuatro medallas. Cuatro tierras. Y al fin, la capital."},
		{"tipo": "CAMINAR", "quien": "elena",
			"ruta": [Vector2(384, 64), Vector2(384, 288)], "velocidad": 110.0},
		{"tipo": "DIALOGO", "nombre": "Árbitra Mayor del Gran Tablero", "retrato": "",
			"texto": "Sed bienvenido a la capital, Sir Navi. La Arena Mundial os aguardaba. Soy la Árbitra Mayor del Gran Tablero."},
		{"tipo": "DIALOGO", "nombre": "Árbitra Mayor del Gran Tablero", "retrato": "",
			"texto": "Aquí rigen las reglas internacionales: tablero de diez por diez, veinte piezas por bando, captura hacia atrás, reyes que recorren la diagonal y captura mayoritaria."},
		{"tipo": "ESCENA", "escena": "arena", "duracion": 0.6},
		{"tipo": "CAMARA", "zoom": 1.5, "centro": CENTRO_ARENA, "duracion": 2.0},
		{"tipo": "CAMINAR", "quien": "navi",
			"ruta": [Vector2(384, 496), Vector2(384, 400)], "velocidad": 85.0},
		{"tipo": "DIALOGO", "nombre": "Sir Navi", "retrato": RETRATO_NAVI,
			"texto": "El Gran Tablero... Diez por diez. Más grande que cualquiera que haya jugado."},
		{"tipo": "CAMARA", "zoom": 2.4, "centro": CENTRO_TABLERO, "duracion": 1.0},
		{"tipo": "DIALOGO", "nombre": "Sir Navi", "retrato": RETRATO_NAVI,
			"texto": "Imponente y silencioso, como el salón de un Imperio que aguarda su unidad."},
		{"tipo": "DIALOGO", "nombre": "Sir Navi", "retrato": RETRATO_NAVI,
			"texto": "Abuelo, vuestra carta decía que el tablero grande no perdona. Aquí estoy. Ya no queda camino detrás."},
		{"tipo": "EFECTO", "efecto": "avivar_luz", "duracion": 1.0},
		{"tipo": "DIALOGO", "nombre": "Árbitra Mayor del Gran Tablero", "retrato": "",
			"texto": "El Campeón os aguarda al otro lado. Tened presente que el pergamino se adapta a este tablero: aquí el hechizo despliega veinte copias."},
		# Paso 17 del guion: Navi saca el pergamino y lo mira (una
		# pausa; el pergamino se desenrolla en el paso 18).
		{"tipo": "PERSONAJE", "quien": "navi", "accion": "idle", "duracion": 0.8},
		{"tipo": "EFECTO", "efecto": "pergamino_abrir", "pos": Vector2(384, 356), "duracion": 1.2},
		{"tipo": "DIALOGO", "nombre": "Sir Navi", "retrato": RETRATO_NAVI,
			"texto": "Por las cuatro tierras. Por las cuatro medallas. Por el Imperio que fue uno solo."},
		{"tipo": "CAMARA", "zoom": 1.5, "centro": CENTRO_ARENA, "duracion": 1.5},
		{"tipo": "TITULO", "duracion": 2.0},
		{"tipo": "ESPERA", "duracion": 2.0},
	]


func _titulo_textos() -> Array:
	return ["LA CAPITAL", "El Gran Tablero"]


func _nombre_fin() -> String:
	return "Fin de la escena 4"


func _musica_id() -> String:
	return "internacional"


func _primera_subescena() -> String:
	return "puertas"


func _construir_mundo(nombre: String) -> void:
	if nombre == "puertas":
		_construir_salon(24, 16, 2, false)
		# La puerta de la capital en el muro norte (hueco x11..12).
		var mapa: TileMap = _mundo.get_child(0)
		for x in [11, 12]:
			var celda: Array = MapaTiles.celda_de_tile("piedra_oscura")
			mapa.set_cell(0, Vector2i(x, 0), celda[0], celda[1])
		_poner_antorcha(10, 1)
		_poner_antorcha(13, 1)
		_poner_antorcha(1, 14)
		_poner_antorcha(22, 14)
		# Velo de atardecer sobre las puertas.
		var capa_velo := CanvasLayer.new()
		capa_velo.layer = 1
		_mundo.add_child(capa_velo)
		var velo := ColorRect.new()
		velo.color = Color(0.45, 0.3, 0.55, 0.18)
		velo.set_anchors_preset(Control.PRESET_FULL_RECT)
		velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		capa_velo.add_child(velo)
		var frames_navi: Dictionary = {
			"idle": _crear_frames("res://assets/knight_idle_up.png", 4, 32, 32, "idle", 5.0, true),
			"caminar": {
				"arriba": _crear_frames("res://assets/knight_walk_up.png", 6, 32, 32, "caminar", 8.0, true),
				"abajo": _crear_frames("res://assets/knight_walk_down.png", 6, 32, 32, "caminar", 8.0, true),
			},
		}
		_registrar_personaje("navi", frames_navi, Vector2(384, 448))
		var frames_elena: Dictionary = {
			"idle": _crear_frames("res://assets/villager_man_idle_down.png", 4, 32, 32, "idle", 4.0, true),
			"caminar": {
				"abajo": _crear_frames("res://assets/villager_man_walk_down.png", 6, 32, 32, "caminar", 8.0, true),
				"arriba": _crear_frames("res://assets/villager_man_walk_up.png", 6, 32, 32, "caminar", 8.0, true),
			},
		}
		_registrar_personaje("elena", frames_elena, Vector2(384, 64))
	elif nombre == "arena":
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
		}
		_registrar_personaje("navi", frames_navi, Vector2(384, 496))


func _al_terminar_integrado() -> void:
	# Escena de entrada, sin repeticion: el salto tambien marca
	# capital_vista (el respaldo es el dialogo completo de la Arbitra Mayor,
	# plan §5.3), pero queda registrado que se salto para que la Arbitra Mayor
	# no de el resumen de 1 pag. en ese caso.
	EstadoJuego.capital_vista = true
	EstadoJuego.capital_saltada = _saltado
	var datos: Dictionary = Guardado.cargar()
	datos["capital_vista"] = true
	datos["capital_saltada"] = _saltado
	Guardado.guardar(datos)
	EstadoJuego.region_destino = "internacional"
	get_tree().change_scene_to_file("res://escenas/mapa_region.tscn")
