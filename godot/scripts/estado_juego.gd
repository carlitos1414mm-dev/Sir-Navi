# estado_juego.gd
# Estado que sobrevive a los cambios de escena (mapa <-> tablero).
# Sin class_name: se carga con preload() por ruta.
# Las variables static de un script persisten mientras el recurso
# siga cargado, asi que el combate pendiente llega intacto a main.tscn.
extends RefCounted

# Combate pendiente que el tablero (main.tscn) debe abrir al arrancar.
# Vacío = partida libre (selector de tierra + rival entrenador).
# Forma: {
#   "region_id": "espana", "variante": "espana",
#   "oponente_id": "lucia", "oponente_nombre": "Lucía, la pastora",
#   "rol": "entrenador" | "jefe",
#   "nivel": "entrenador" | "jefe", "estilo": "bookkeeper",
#   "medalla": "olivar" (solo jefes),
# }
static var combate_pendiente: Dictionary = {}


# Region a la que hay que entrar al arrancar mapa_region.tscn.
# Lo escriben main.gd (desde el minimapa) y mapa_region.gd
# (al cambiar de region desde el minimapa); lo lee mapa_region.gd
# en su _ready() antes de construir y lo limpia. Mismo patron que
# combate_pendiente: un static que sobrevive a change_scene.
static var region_destino: String = ""


# Nueva partida desde el menu principal con un guardado ya existente:
# el archivo viejo NO se borra al confirmar; main.gd arranca la
# historia con los valores por defecto en memoria y el archivo solo
# se sobrescribe al guardar por primera vez (al cerrar la intro).
static var nueva_historia := false

# Flags de cinematicas (v0.2.3): que escenas de la historia ya se
# vieron. Los escribe cada escena en su _terminar(); el menu los
# resetea al empezar una historia nueva. Ver
# ../cinematicas/plan-integracion-v023.md §3.
static var prologo_visto := false
static var prologo_saltado := false
static var carta_vista := false
static var hechizo_x12_visto := false
static var capital_vista := false
# La 04 se salto (no se vio entera): la Arbitra Mayor da el dialogo completo
# como respaldo en vez del resumen (plan §5.3, escena 04).
static var capital_saltada := false
static var gran_hechizo_visto := false


static func limpiar_region_destino() -> void:
	region_destino = ""


static func limpiar_nueva_historia() -> void:
	nueva_historia = false


# Estilo de IA de cada entrenador, por su orden en la tierra
# (1º Bookkeeper, 2º Gambler, 3º Trapper, 4º Closer).
const ESTILOS_ENTRENADOR := ["bookkeeper", "gambler", "trapper", "closer"]


# Estilo de IA de cada jefe (mecanicas.md §3.3).
const ESTILOS_JEFE := {
	"espana": "old_faithful",
	"rusia": "shot_caller",
	"italia": "dyke",
	"brasil": "kingmaker",
	"internacional": "ballot_master",
}


static func combate_entrenador(region_id: String, npc: Dictionary) -> Dictionary:
	var indice: int = int(npc.get("indice", 0))
	var estilo: String = ESTILOS_ENTRENADOR[clampi(indice, 0, ESTILOS_ENTRENADOR.size() - 1)]
	return {
		"region_id": region_id,
		"variante": String(npc.get("variante", region_id)),
		"oponente_id": String(npc.get("id", "")),
		"oponente_nombre": String(npc.get("nombre", "Entrenador")),
		"rol": "entrenador",
		"nivel": "entrenador",
		"estilo": estilo,
	}


static func combate_jefe(region_id: String, npc: Dictionary) -> Dictionary:
	return {
		"region_id": region_id,
		"variante": String(npc.get("variante", region_id)),
		"oponente_id": String(npc.get("id", "")),
		"oponente_nombre": String(npc.get("nombre", "Jefe")),
		"rol": "jefe",
		"nivel": "jefe",
		"estilo": String(ESTILOS_JEFE.get(region_id, "old_faithful")),
		"medalla": String(npc.get("medalla", "")),
	}


static func limpiar_combate() -> void:
	combate_pendiente = {}
