# escena_02.gd
# Cinematica 2 — "El primer Hechizo de los Doce" (13 pasos, ver
# ../cinematicas/escena-02-primer-hechizo-x12.md).
# Overlay sobre main.gd (no change_scene: el combate vive en main).
# NO duplica la animacion x12: la escena cubre los pasos 1-9 y
# 11-13; el paso 10 (la multiplicacion) lo ejecuta el host con
# animar_intro_x12 despues de que la escena termine (plan §5.6.2).
# La formacion que se ve en el paso 10 es un tableau con pop
# escalonado, no el vuelo de la animacion real.
# Sin class_name: se carga por ruta con preload().
extends "res://scripts/cinematicas/base_cinematica.gd"

const RETRATO_NAVI := "res://assets/knight_idle_down.png"

# Tablero 8x8 de la plaza: casillas x6..13, y2..9 (centro 320,192).
const TABLERO_FILA0 := 2
const TABLERO_COL0 := 6
const CENTRO_TABLERO := Vector2(320, 192)
# Originales: blanca (fila 7, col 4) y negra (fila 0, col 3).
const POS_NAVI := Vector2(336, 304)
const POS_LUCIA := Vector2(304, 80)


func _id_escena() -> String:
	return "escena_02"


func _guion() -> Array:
	return [
		{"tipo": "ESCENA", "escena": "plaza", "duracion": 0.6},
		{"tipo": "CAMARA", "zoom": 2.0, "centro": CENTRO_TABLERO, "duracion": 1.0},
		{"tipo": "PERSONAJE", "quien": "navi", "accion": "idle", "duracion": 0.5},
		{"tipo": "DIALOGO", "nombre": "Lucía, la pastora", "retrato": "",
			"texto": "El tablero te espera, caballero. Demuéstralo cuando juguemos."},
		{"tipo": "DIALOGO", "nombre": "Sir Navi", "retrato": RETRATO_NAVI,
			"texto": "Abuelo, el pergamino es real. Hoy lo pondré a prueba en combate contra otro jugador."},
		{"tipo": "PERSONAJE", "quien": "navi", "accion": "especial", "duracion": 1.5},
		{"tipo": "EFECTO", "efecto": "pergamino_uso", "pos": Vector2(336, 274),
			"circulo_pos": POS_NAVI, "circulo_escala": 2.6, "duracion": 2.6},
		{"tipo": "MUSICA", "accion": "subir"},
		{"tipo": "DIALOGO", "nombre": "Sir Navi", "retrato": RETRATO_NAVI,
			"texto": "El Consejo de los Doce forjó este hechizo. Doce piezas, doce copias: lucharé como uno solo."},
		{"tipo": "EFECTO", "efecto": "formacion_doble",
			"quien": "navi", "quien2": "lucia",
			"destinos": _destinos_formacion(8, true, 12, TABLERO_FILA0, TABLERO_COL0),
			"destinos2": _destinos_formacion(8, false, 12, TABLERO_FILA0, TABLERO_COL0),
			"escalon": 0.09, "duracion": 0.5},
		{"tipo": "CAMARA", "zoom": 1.7, "centro": CENTRO_TABLERO, "duracion": 1.5},
		{"tipo": "DIALOGO", "nombre": "Sir Navi", "retrato": RETRATO_NAVI,
			"texto": "Doce contra doce. Por las reglas, y por vos, abuelo."},
		{"tipo": "ESPERA", "duracion": 1.0},
	]


func _titulo_textos() -> Array:
	return ["EL PRIMER HECHIZO", "Doce contra doce"]


func _nombre_fin() -> String:
	return "Fin de la escena 2"


func _con_musica() -> bool:
	return false


func _primera_subescena() -> String:
	return "plaza"


func _construir_mundo(nombre: String) -> void:
	if nombre != "plaza":
		return
	_construir_plaza(Color(1.0, 0.85, 0.66, 0.16))
	# El tablero de piedra en el centro de la plaza (encima del suelo).
	var tablero := _nuevo_tilemap()
	_pintar_damero(tablero, TABLERO_COL0, TABLERO_FILA0, 8, "piedra1", "piedra_oscura")
	var frames_navi: Dictionary = {
		"idle": _crear_frames("res://assets/knight_idle_up.png", 4, 32, 32, "idle", 5.0, true),
		"especial": _crear_frames("res://assets/knight_special_up.png", 8, 32, 32, "especial", 12.0, false),
	}
	_registrar_personaje("navi", frames_navi, POS_NAVI)
	var frames_lucia: Dictionary = {
		"idle": _crear_frames("res://assets/rogue_idle_down.png", 4, 32, 32, "idle", 5.0, true),
	}
	_registrar_personaje("lucia", frames_lucia, POS_LUCIA)
