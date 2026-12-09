# escena_03.gd
# Cinematica 3 — "La entrega de cada medalla" (10 pasos por
# ceremonia, ver ../cinematicas/escena-03-entrega-de-medallas.md).
# Una sola escena parametrizada por tierra (el host llama a
# configurar(region_id) ANTES de anadirla). Overlay sobre main.gd:
# la victoria ya esta registrada y la pausa se abre al terminar.
# Los textos son las paginas de la ceremonia de dialogos_datos.gd
# (jefes()[tierra]["ceremonia"]) puestas en escena: pags. 1-2 como
# DIALOGO (adaptacion hablada del guion), pag. 3 como TITULO. La
# respuesta de Sir Navi (paso 8) es la unica linea nueva, del guion.
# Sin class_name: se carga por ruta con preload().
extends "res://scripts/cinematicas/base_cinematica.gd"

const DatosDialogos = preload("res://datos/dialogos_datos.gd")
const RETRATO_NAVI := "res://assets/knight_idle_down.png"

# Adaptaciones habladas del guion (las paginas canonicas dicen lo
# mismo en narracion; aqui habla el jefe). La pag. 3 no se adapta:
# va al titulo tal cual.
const HABLADO := {
	"espana": [
		"Bien jugado, muchacho. No me ganasteis con un truco: me superasteis jugada a jugada. Eso no se olvida.",
		"Esta medalla os abre el paso a Rusia. Allí las fichas capturan también hacia atrás. Que el puente os acompañe.",
		"La acepto con honor. El puente me acompañará, y Rusia me espera.",
	],
	"rusia": [
		"Calculé tres saltos por delante, joven. Vos calculasteis cuatro. Nada más tengo que enseñaros aquí.",
		"Italia os aguarda. Allí los reyes no vuelan y ninguna ficha puede capturar a un rey. Recordad lo que aprendisteis: calculad hasta la última casilla.",
		"La acepto. Calcularé hasta la última casilla, como exige esta tierra.",
	],
	"italia": [
		"Mi muralla cedió, retador, porque no dejasteis ninguna ficha aislada. Eso es jugar con honor.",
		"Brasil os espera. Allí el juego es vertiginoso, con sacrificios y finales donde el tempo decide. Que la muralla os acompañe.",
		"La acepto. Ninguna ficha aislada: así se juega con honor.",
	],
	"brasil": [
		"Me superasteis antes del final. Así se me enfrenta, y lo hicisteis.",
		"Con las cuatro medallas, la Arena Mundial os abre sus puertas. El Gran Tablero, diez por diez, veinte contra veinte. Id y sed campeón.",
		"La acepto. Cuatro medallas... y ahora, el Gran Tablero.",
	],
}

var region_id := "espana"

const POS_NAVI := Vector2(304, 176)
const POS_JEFE := Vector2(368, 176)
const CENTRO := Vector2(336, 176)


func configurar(id_region: String) -> void:
	region_id = id_region


func _nombre_jefe() -> String:
	return String(DatosDialogos.jefe(region_id).get("nombre", "Jefe"))


func _id_escena() -> String:
	return "escena_03"


# La ceremonia en curso manda en la voz: las entradas de jefe del
# manifiesto llevan "tierra" y solo suena la de esta region.
func _tierra_voz() -> String:
	return region_id


func _guion() -> Array:
	var lineas: Array = HABLADO.get(region_id, HABLADO["espana"])
	return [
		{"tipo": "ESCENA", "escena": "tierra", "duracion": 0.6},
		{"tipo": "PERSONAJE", "quien": "navi", "accion": "idle", "duracion": 0.5},
		{"tipo": "CAMARA", "zoom": 2.4, "centro": CENTRO, "duracion": 1.0},
		{"tipo": "PERSONAJE", "quien": "jefe", "accion": "inclinarse", "duracion": 1.0},
		{"tipo": "DIALOGO", "nombre": _nombre_jefe(), "retrato": "",
			"texto": String(lineas[0])},
		{"tipo": "EFECTO", "efecto": "medalla_brillo", "pos": Vector2(368, 150), "duracion": 1.5},
		{"tipo": "DIALOGO", "nombre": _nombre_jefe(), "retrato": "",
			"texto": String(lineas[1])},
		{"tipo": "DIALOGO", "nombre": "Sir Navi", "retrato": RETRATO_NAVI,
			"texto": String(lineas[2])},
		{"tipo": "TITULO", "duracion": 2.0},
		{"tipo": "ESPERA", "duracion": 1.0},
	]


func _titulo_textos() -> Array:
	# Pag. 3 canonica: "¡Medalla obtenida: X! Se desbloquea Y."
	# Principal = la medalla; subtitulo = lo que se desbloquea.
	var paginas: Array = DatosDialogos.jefe(region_id).get("ceremonia", [])
	var pagina3: String = String(paginas[2]) if paginas.size() > 2 else ""
	var partes: PackedStringArray = pagina3.split("! Se desbloquea ")
	if partes.size() == 2:
		return [String(partes[0]) + "!", "Se desbloquea " + String(partes[1])]
	return [pagina3, ""]


func _nombre_fin() -> String:
	return "Fin de la escena 3"


func _con_musica() -> bool:
	return false


func _primera_subescena() -> String:
	return "tierra"


func _construir_mundo(nombre: String) -> void:
	if nombre != "tierra":
		return
	var mapa := _nuevo_tilemap()
	match region_id:
		"espana":
			_pintar_suelo(mapa, 20, 11, ["pasto1", "pasto2"], 20261208)
			_poner_objeto("casa", 1, 1)
			_poner_objeto("olivo", 16, 1)
			_poner_objeto("flores", 5, 8)
			_poner_objeto("flores", 14, 8)
		"rusia":
			_pintar_suelo(mapa, 20, 11, ["nieve1", "nieve2"], 20261208)
			_poner_objeto("casa_nieve", 1, 1)
			_poner_objeto("pino_nieve", 16, 1)
			_poner_objeto("arbusto_nieve", 5, 8)
			_poner_objeto("arbusto_nieve", 14, 8)
		"italia":
			_pintar_suelo(mapa, 20, 11, ["piedra1", "piedra2"], 20261208)
			_poner_objeto("columna_ladrillo", 3, 1)
			_poner_objeto("columna_ladrillo", 16, 1)
			_poner_objeto("flores", 5, 8)
			_poner_objeto("flores", 14, 8)
		"brasil":
			_pintar_suelo(mapa, 20, 11, ["brasil_pasto1", "brasil_pasto2", "brasil_flores"], 20261208)
			_poner_objeto("arbol_selva", 16, 1)
			_poner_objeto("casa", 1, 1)
			_poner_objeto("arbusto_selva", 5, 8)
			_poner_objeto("arbusto_selva", 14, 8)
	var frames_navi: Dictionary = {
		"idle": _crear_frames("res://assets/knight_idle_down.png", 4, 32, 32, "idle", 5.0, true),
	}
	_registrar_personaje("navi", frames_navi, POS_NAVI)
	var frames_jefe: Dictionary = {
		"idle": _crear_frames("res://assets/villager_man_idle_down.png", 4, 32, 32, "idle", 4.0, true),
		"inclinarse": _crear_frames("res://assets/villager_man_bow_down.png", 7, 32, 32, "inclinarse", 6.0, false),
	}
	# El jefe como en el mapa: aldeano dorado, escala 1.35.
	_registrar_personaje("jefe", frames_jefe, POS_JEFE, 1.35, Color(1.0, 0.84, 0.3))
