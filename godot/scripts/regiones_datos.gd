# regiones_datos.gd
# Datos de las 5 regiones del RPG de damas + interfaz con el guardado.
#
# Fuente de diseno: ../mapa.md (disposicion del mundo 32x24),
# ../regiones.md (NPC, entrenadores y jefes de cada tierra) y
# ../componer-mapa.py (suelos, caminos y decoracion del mundo).
#
# INTERFAZ CON EL GUARDADO (el archivo lo escribe guardado.gd):
# - El guardado CANONICO es user://damas_rpg_save.cfg (ConfigFile).
# - Este script SOLO LEE ese fichero (cargar_progreso, via Guardado)
#   y SOLO calcula diccionarios nuevos (marcar_jefe_vencido,
#   marcar_entrenador_vencido): quien guarda en disco es Guardado.
# - Si el fichero no existe o le falta una clave, se usan los valores
#   por defecto (solo Espana desbloqueada): el mapa nunca rompe por
#   un guardado ausente o incompleto.
# - El mapa del mundo transitable ya no existe (v0.2.1): el minimapa
#   (minimapa.gd) usa MUNDO_RECTANGULOS / MUNDO_ETIQUETAS como
#   geometria de sus 5 regiones clicables.
extends RefCounted

const TAM_TILE := 32

# Orden de visita: Espana -> Rusia -> Italia -> Brasil -> Internacional.
const ORDEN_REGIONES := ["espana", "rusia", "italia", "brasil", "internacional"]

const Guardado = preload("res://scripts/guardado.gd")

# El guardado CANONICO es user://damas_rpg_save.cfg (ConfigFile, en
# guardado.gd). Las funciones de progreso de este script DELEGAN en
# el: cargar_progreso() lee de Guardado y lo convierte a la forma
# que usa el mapa; marcar_* persisten en Guardado y devuelven el
# progreso nuevo ya convertido. La forma del mapa es:
#   regiones_desbloqueadas: Array de ids de region
#   jefes_vencidos: Array de ids de jefe (bare)
#   entrenadores_vencidos: Array de ids de entrenador (bare)
#   medallas: Array de NOMBRES de medalla (los que pinta el mapa)
const RUTA_GUARDADO := "user://damas_rpg_save.cfg"

# Mapa del mundo (vista general del minimapa): 32 x 24 tiles, igual
# que componer-mapa.py y que mapa-mundo.png. Ya no es transitable:
# es la geometria que pinta el minimapa (minimapa.gd).
const MUNDO_ANCHO := 32
const MUNDO_ALTO := 24

# Rectangulos de cada region en el mapa del mundo (x, y, ancho, alto).
const MUNDO_RECTANGULOS := {
	"rusia": Rect2i(2, 2, 12, 7),
	"internacional": Rect2i(14, 2, 8, 7),
	"italia": Rect2i(22, 2, 8, 9),
	"espana": Rect2i(2, 9, 11, 13),
	"brasil": Rect2i(13, 11, 17, 11),
}

# Posicion de la etiqueta con el nombre de cada region en el mundo.
const MUNDO_ETIQUETAS := {
	"espana": Vector2i(9, 18),
	"rusia": Vector2i(7, 3),
	"italia": Vector2i(27, 4),
	"brasil": Vector2i(19, 14),
	"internacional": Vector2i(17, 2),
}

# Mapas grandes de region: 40 x 28 tiles cada uno.
const REGION_ANCHO := 40
const REGION_ALTO := 28
# Puerta de salida de cada mapa de region (borde sur) y casilla de
# aparicion al entrar desde el mundo.
const REGION_SALIDA := Vector2i(19, 27)
const REGION_APARICION := Vector2i(19, 25)

# Tipos de objeto. Huella en tiles: casa 3x3, roble/pino 2x2, resto 1x1.
# Solidos (bloquean el paso): todos menos "flores" y "arbusto".
const OBJETOS_SOLIDOS := ["casa", "roble", "pino", "barril", "caja",
	"poste", "roca", "cerca_h", "cerca_v", "poste_cerca",
	"olivo", "pino_nieve", "casa_nieve", "arbol_selva",
	"columna_ladrillo", "fogata", "antorcha", "cofre"]


static func datos_region(id_region: String) -> Dictionary:
	return REGIONES[id_region]


static func siguiente_region(id_region: String) -> String:
	var datos: Dictionary = REGIONES[id_region]
	return datos["siguiente"]


# ------------------------------------------------------------------
# Progreso / guardado
# ------------------------------------------------------------------

static func progreso_por_defecto() -> Dictionary:
	return {
		"regiones_desbloqueadas": ["espana"],
		"jefes_vencidos": [],
		"entrenadores_vencidos": [],
		"medallas": [],
	}


static func cargar_progreso() -> Dictionary:
	var datos: Dictionary = Guardado.cargar()
	var progreso: Dictionary = progreso_por_defecto()
	progreso["regiones_desbloqueadas"] = Array(datos.get("regiones_desbloqueadas", PackedStringArray(["espana"])))
	var jefes: Array = []
	var medallas: Array = []
	for id_region in REGIONES:
		if Guardado.jefe_vencido(datos, id_region):
			jefes.append(String(REGIONES[id_region]["jefe"]["id"]))
			medallas.append(String(REGIONES[id_region]["medalla"]))
	progreso["jefes_vencidos"] = jefes
	progreso["medallas"] = medallas
	var entrenadores: Array = []
	for clave in datos.get("entrenadores_vencidos", PackedStringArray()):
		var partes: PackedStringArray = String(clave).split(":")
		if partes.size() == 2:
			entrenadores.append(partes[1])
	progreso["entrenadores_vencidos"] = entrenadores
	return progreso


static func region_desbloqueada(progreso: Dictionary, id_region: String) -> bool:
	var lista: Array = progreso.get("regiones_desbloqueadas", ["espana"])
	return lista.has(id_region)


static func jefe_vencido(progreso: Dictionary, id_jefe: String) -> bool:
	var lista: Array = progreso.get("jefes_vencidos", [])
	return lista.has(id_jefe)


static func entrenador_vencido(progreso: Dictionary, id_entrenador: String) -> bool:
	var lista: Array = progreso.get("entrenadores_vencidos", [])
	return lista.has(id_entrenador)


# Entrenadores vencidos en una region (n/4), para el panel de
# detalle del minimapa. Lee Guardado directo (forma canonica).
static func entrenadores_vencidos_en(datos: Dictionary, id_region: String) -> int:
	var n := 0
	for npc in REGIONES[id_region]["npcs"]:
		if String(npc["rol"]) == "entrenador" and Guardado.entrenador_vencido(datos, id_region, String(npc["id"])):
			n += 1
	return n


# Marca al jefe vencido (medalla + siguiente region) y PERSISTE el
# cambio en Guardado. Devuelve el progreso nuevo en forma de mapa.
static func marcar_jefe_vencido(_progreso: Dictionary, id_jefe: String) -> Dictionary:
	for id_region in REGIONES:
		if String(REGIONES[id_region]["jefe"]["id"]) == id_jefe:
			var datos: Dictionary = Guardado.cargar()
			Guardado.marcar_jefe_vencido(datos, id_region)
			Guardado.guardar(datos)
			break
	return cargar_progreso()


static func marcar_entrenador_vencido(_progreso: Dictionary, id_entrenador: String) -> Dictionary:
	for id_region in REGIONES:
		for npc in REGIONES[id_region]["npcs"]:
			if String(npc["id"]) == id_entrenador and String(npc["rol"]) == "entrenador":
				var datos: Dictionary = Guardado.cargar()
				Guardado.marcar_entrenador_vencido(datos, id_region, id_entrenador)
				Guardado.guardar(datos)
				return cargar_progreso()
	return cargar_progreso()


# ------------------------------------------------------------------
# Datos de las 5 regiones
# ------------------------------------------------------------------
# "suelo": nombres de tile de mapa_tiles.gd con su peso (suelo base).
# "borde": "roble" | "pino" | "cerca" (anillo que cierra el mapa).
# "plaza": Rect2i de tierra (o Rect2i() vacio si no hay).
# "estanque": {"tipo": "agua"|"hielo", "rect": Rect2i} o {}.
# "camino": nombre del tile de camino (nieve en Rusia).
# "objetos": Array de [tipo, x, y] (esquina superior-izquierda).
# "npcs": 1 NPC inicial + 4 entrenadores + 1 jefe por tierra.
# Cada NPC: id, nombre, rol ("npc" | "entrenador" | "jefe"),
# leccion (lo que ensena, lo usa el sistema de dialogos),
# posicion (tile), tinte (Color del sprite) y escala.

const REGIONES := {
	"espana": {
		"nombre": "España",
		"orden": 1,
		"variante": "espana",
		"descripcion": "La Plaza Mayor. Aqui se aprende a jugar como es debido.",
		"semilla": 11,
		"suelo": [["pasto1", 5], ["pasto2", 3], ["flores_pasto", 1]],
		"borde": "roble",
		"plaza": Rect2i(15, 10, 10, 6),
		"estanque": {},
		"camino": "camino",
		"jefe": {"id": "don_alonso", "nombre": "Don Alonso el Firme"},
		"medalla": "Medalla del Olivar",
		"siguiente": "rusia",
		"objetos": [
			["casa", 4, 18],
			["roble", 10, 19],
			["roble", 33, 6],
			["roble", 34, 20],
			["roble", 5, 4],
			["roble", 28, 24],
			["roble", 12, 3],
			["flores", 5, 17],
			["flores", 10, 17],
			["flores", 4, 12],
			["arbusto", 11, 13],
			["barril", 11, 17],
			["poste", 10, 12],
			["cerca_h", 15, 9],
			["cerca_h", 16, 9],
			["cerca_h", 17, 9],
			["cerca_h", 18, 9],
			["cerca_h", 20, 9],
			["cerca_h", 21, 9],
			["cerca_h", 22, 9],
			["cerca_h", 23, 9],
			["cerca_h", 24, 9],
			["poste_cerca", 14, 9],
			["poste_cerca", 25, 9],
			["casa", 32, 12],
			["casa", 31, 17],
			["olivo", 8, 4],
			["olivo", 14, 5],
			["olivo", 24, 4],
			["olivo", 35, 10],
			["olivo", 7, 15],
			["olivo", 24, 18],
			["olivo", 12, 24],
			["olivo", 36, 24],
			["olivo", 10, 10],
			["olivo", 29, 15],
			["olivo", 5, 12],
			["olivo", 33, 22],
			["roble", 3, 10],
			["roble", 36, 16],
			["roble", 22, 24],
			["roble", 14, 21],
			["flores", 16, 11],
			["flores", 23, 11],
			["flores", 16, 14],
			["flores", 23, 14],
			["flores", 6, 13],
			["flores", 12, 8],
			["flores", 28, 12],
			["flores", 33, 16],
			["flores", 10, 21],
			["flores", 27, 22],
			["flores", 4, 14],
			["flores", 36, 11],
			["flores", 15, 23],
			["arbusto", 6, 8],
			["arbusto", 13, 7],
			["arbusto", 26, 6],
			["arbusto", 34, 13],
			["arbusto", 5, 22],
			["arbusto", 16, 19],
			["arbusto", 24, 21],
			["arbusto", 36, 7],
			["arbusto", 3, 15],
			["arbusto", 29, 9],
			["arbusto", 11, 24],
			["arbusto", 35, 20],
			["barril", 7, 18],
			["barril", 31, 16],
			["barril", 35, 12],
			["barril", 14, 11],
			["caja", 7, 19],
			["caja", 35, 17],
			["caja", 13, 12],
			["roca", 3, 6],
			["roca", 37, 21],
			["poste", 18, 8],
			["poste", 21, 24],
			["flores", 30, 24],
			["arbusto", 8, 25],
			["humo", 5, 18],
			["humo", 33, 12],
			["humo", 32, 17],
			["mariposa", 19, 12],
			["mariposa", 8, 16]
		],
		"npcs": [

			{"id": "tio_mateo", "nombre": "Tío Mateo", "rol": "npc",
				"leccion": "Las fichas solo van hacia adelante, el rey vuela y hay que comer lo máximo posible.",
				"posicion": Vector2i(17, 13), "tinte": Color.WHITE, "escala": 1.0},
			{"id": "lucia", "nombre": "Lucía, la pastora", "rol": "entrenador",
				"leccion": "El puente de la última fila.",
				"posicion": Vector2i(8, 8), "tinte": Color(0.7, 0.9, 1.0), "escala": 1.0},
			{"id": "diego", "nombre": "Diego, el herrero", "rol": "entrenador",
				"leccion": "El tiro 2×1.",
				"posicion": Vector2i(30, 8), "tinte": Color(1.0, 0.8, 0.6), "escala": 1.0},
			{"id": "sor_ines", "nombre": "Sor Inés, la molinera", "rol": "entrenador",
				"leccion": "El dique.",
				"posicion": Vector2i(8, 22), "tinte": Color(0.85, 0.85, 0.95), "escala": 1.0},
			{"id": "guardia_plaza", "nombre": "El guardia de la plaza", "rol": "entrenador",
				"leccion": "El control del centro y el tempo.",
				"posicion": Vector2i(30, 22), "tinte": Color(0.8, 1.0, 0.8), "escala": 1.0},
			{"id": "don_alonso", "nombre": "Don Alonso el Firme", "rol": "jefe",
				"leccion": "El maestro posicional. Nunca regala nada.",
				"posicion": Vector2i(19, 7), "tinte": Color(1.0, 0.84, 0.3), "escala": 1.35},
			{"id": "aguador", "nombre": "El aguador", "rol": "npc",
				"leccion": "El agua de la fuente y las damas: las dos hay que cuidarlas.",
				"posicion": Vector2i(10, 15), "tinte": Color(0.9, 0.85, 0.7), "escala": 1.0,
				"caminante": true, "patrulla": [Vector2i(10, 15), Vector2i(14, 15)], "velocidad": 2.0, "pausa": 1.5},
			{"id": "panadera", "nombre": "La panadera", "rol": "npc",
				"leccion": "El pan sale del horno como las jugadas: en su momento.",
				"posicion": Vector2i(27, 17), "tinte": Color(1.0, 0.9, 0.9), "escala": 1.0,
				"caminante": true, "patrulla": [Vector2i(27, 17), Vector2i(27, 21)], "velocidad": 2.0, "pausa": 1.5},
			{"id": "pastor", "nombre": "El pastor", "rol": "npc",
				"leccion": "Las cabras y las fichas: si se te escapa una, ya no vuelve.",
				"posicion": Vector2i(22, 18), "tinte": Color(0.8, 1.0, 0.8), "escala": 1.0}
		],
		"entrenamiento": [
			{"posicion": Vector2i(21, 11), "sprite": "knight", "tinte": Color(0.6, 0.75, 1.0)},
			{"posicion": Vector2i(16, 15), "sprite": "rogue", "tinte": Color(1.0, 0.65, 0.55)}
		],
		"gradas": [],
	},
	"rusia": {
		"nombre": "Rusia",
		"orden": 2,
		"variante": "rusia",
		"descripcion": "La Aldea Nevada. Aqui las fichas muerden también hacia atrás.",
		"semilla": 23,
		"suelo": [["nieve1", 5], ["nieve2", 3]],
		"borde": "pino",
		"plaza": Rect2i(),
		"estanque": {"tipo": "hielo", "rect": Rect2i(10, 6, 4, 3)},
		"camino": "nieve_camino",
		"jefe": {"id": "general_volkov", "nombre": "General Volkov"},
		"medalla": "Medalla del Lobo Blanco",
		"siguiente": "italia",
		"objetos": [
			["casa", 4, 18],
			["pino", 10, 2],
			["pino", 3, 6],
			["pino", 14, 6],
			["pino", 30, 4],
			["pino", 33, 20],
			["pino", 6, 23],
			["pino", 26, 24],
			["roca", 5, 7],
			["roca", 5, 2],
			["roca", 28, 22],
			["poste", 9, 7],
			["barril", 28, 3],
			["casa_nieve", 30, 18],
			["pino_nieve", 6, 3],
			["pino_nieve", 16, 3],
			["pino_nieve", 22, 3],
			["pino_nieve", 34, 7],
			["pino_nieve", 36, 12],
			["pino_nieve", 3, 12],
			["pino_nieve", 3, 16],
			["pino_nieve", 36, 18],
			["pino_nieve", 26, 21],
			["pino_nieve", 12, 21],
			["pino_nieve", 16, 24],
			["pino_nieve", 33, 24],
			["pino_nieve", 22, 12],
			["pino_nieve", 10, 23],
			["pino_nieve", 35, 15],
			["pino_nieve", 20, 3],
			["pino_nieve", 28, 9],
			["pino_nieve", 10, 12],
			["pino", 24, 8],
			["pino", 8, 14],
			["pino", 30, 13],
			["fogata", 16, 10],
			["fogata", 24, 16],
			["fogata", 9, 18],
			["roca", 7, 5],
			["roca", 18, 4],
			["roca", 26, 6],
			["roca", 33, 15],
			["roca", 12, 18],
			["roca", 22, 23],
			["roca", 4, 14],
			["roca", 36, 22],
			["arbusto_nieve", 5, 10],
			["arbusto_nieve", 15, 13],
			["arbusto_nieve", 25, 11],
			["arbusto_nieve", 31, 9],
			["arbusto_nieve", 10, 22],
			["arbusto_nieve", 28, 19],
			["arbusto_nieve", 7, 22],
			["arbusto_nieve", 20, 14],
			["arbusto_nieve", 33, 11],
			["arbusto_nieve", 17, 20],
			["barril", 7, 19],
			["barril", 29, 18],
			["barril", 33, 8],
			["caja", 8, 19],
			["caja", 29, 19],
			["caja", 15, 8],
			["poste", 18, 10],
			["poste", 20, 16],
			["arbusto_nieve", 6, 25],
			["roca", 22, 24],
			["arbusto_nieve", 30, 25],
			["barril", 36, 25],
			["arbusto_nieve", 12, 25],
			["humo", 5, 18],
			["humo", 31, 18]
		],
		"npcs": [

			{"id": "babushka_olga", "nombre": "Babushka Olga", "rol": "npc",
				"leccion": "Las fichas muerden también hacia atrás, tú eliges qué captura hacer, y si una ficha corona en mitad de un salto, sigue cazando como rey.",
				"posicion": Vector2i(17, 13), "tinte": Color.WHITE, "escala": 1.0},
			{"id": "katya", "nombre": "Katya, la cazadora", "rol": "entrenador",
				"leccion": "El tiro 2×1.",
				"posicion": Vector2i(8, 8), "tinte": Color(0.7, 0.9, 1.0), "escala": 1.0},
			{"id": "dmitri", "nombre": "Dmitri, el trampero", "rol": "entrenador",
				"leccion": "El tiro 3×2.",
				"posicion": Vector2i(30, 8), "tinte": Color(1.0, 0.8, 0.6), "escala": 1.0},
			{"id": "sasha", "nombre": "Sasha, el pastor de renos", "rol": "entrenador",
				"leccion": "El paseo del ganso.",
				"posicion": Vector2i(8, 22), "tinte": Color(0.85, 0.85, 0.95), "escala": 1.0},
			{"id": "grigori", "nombre": "Grigori, el cosaco", "rol": "entrenador",
				"leccion": "El Tiro de Desvío y la coronación en cadena.",
				"posicion": Vector2i(30, 22), "tinte": Color(0.8, 1.0, 0.8), "escala": 1.0},
			{"id": "general_volkov", "nombre": "General Volkov", "rol": "jefe",
				"leccion": "El Llamador de Tiros. Cada pieza que ofrece es una pregunta con la respuesta ya calculada.",
				"posicion": Vector2i(19, 7), "tinte": Color(1.0, 0.84, 0.3), "escala": 1.35},
			{"id": "lenador", "nombre": "El leñador", "rol": "npc",
				"leccion": "La leña se corta en invierno y las damas se juegan junto al fuego.",
				"posicion": Vector2i(12, 16), "tinte": Color(0.9, 0.7, 0.6), "escala": 1.0,
				"caminante": true, "patrulla": [Vector2i(12, 16), Vector2i(17, 16)], "velocidad": 2.0, "pausa": 1.5},
			{"id": "cazador", "nombre": "El cazador", "rol": "npc",
				"leccion": "En la taiga se aprende a esperar: como en una buena jugada.",
				"posicion": Vector2i(26, 10), "tinte": Color(0.7, 0.9, 0.7), "escala": 1.0,
				"caminante": true, "patrulla": [Vector2i(26, 10), Vector2i(26, 14)], "velocidad": 2.0, "pausa": 1.5},
			{"id": "tejedora", "nombre": "La tejedora", "rol": "npc",
				"leccion": "Cada hilo en su sitio, como cada ficha en su casilla.",
				"posicion": Vector2i(33, 16), "tinte": Color(0.95, 0.85, 1.0), "escala": 1.0}
		],
		"entrenamiento": [
			{"posicion": Vector2i(22, 17), "sprite": "knight", "tinte": Color(0.6, 0.75, 1.0)},
			{"posicion": Vector2i(14, 18), "sprite": "rogue", "tinte": Color(1.0, 0.65, 0.55)}
		],
		"gradas": [],
	},
	"italia": {
		"nombre": "Italia",
		"orden": 3,
		"variante": "italia",
		"descripcion": "La Ciudad de las Columnas. Aqui los reyes no vuelan: caminan una casilla.",
		"semilla": 37,
		"suelo": [["piedra1", 5], ["piedra2", 3]],
		"borde": "cerca",
		"plaza": Rect2i(),
		"estanque": {},
		"camino": "camino",
		"jefe": {"id": "contessa_vittoria", "nombre": "Contessa Vittoria"},
		"medalla": "Medalla de la Columna",
		"siguiente": "brasil",
		"objetos": [
			["roca", 22, 3],
			["roca", 28, 7],
			["roca", 23, 9],
			["barril", 28, 3],
			["caja", 27, 9],
			["poste", 23, 8],
			["arbusto", 29, 8],
			["arbusto", 5, 5],
			["cerca_h", 15, 20],
			["cerca_h", 16, 20],
			["cerca_h", 17, 20],
			["cerca_h", 18, 20],
			["cerca_h", 20, 20],
			["cerca_h", 21, 20],
			["cerca_h", 22, 20],
			["cerca_h", 23, 20],
			["cerca_h", 24, 20],
			["poste_cerca", 14, 20],
			["poste_cerca", 25, 20],
			["columna_ladrillo", 17, 4],
			["columna_ladrillo", 21, 4],
			["columna_ladrillo", 17, 10],
			["columna_ladrillo", 21, 10],
			["columna_ladrillo", 17, 18],
			["columna_ladrillo", 21, 18],
			["columna_ladrillo", 17, 24],
			["columna_ladrillo", 21, 24],
			["columna_ladrillo", 14, 13],
			["columna_ladrillo", 25, 13],
			["columna_ladrillo", 12, 6],
			["columna_ladrillo", 27, 6],
			["columna_ladrillo", 12, 22],
			["columna_ladrillo", 27, 22],
			["antorcha", 18, 6],
			["antorcha", 20, 6],
			["antorcha", 18, 12],
			["antorcha", 20, 12],
			["antorcha", 18, 19],
			["antorcha", 20, 19],
			["antorcha", 14, 8],
			["antorcha", 25, 8],
			["cofre", 26, 4],
			["cofre", 6, 12],
			["cofre", 33, 20],
			["roca", 5, 8],
			["roca", 35, 6],
			["roca", 12, 18],
			["roca", 28, 22],
			["barril", 6, 6],
			["barril", 34, 10],
			["barril", 11, 22],
			["barril", 26, 21],
			["caja", 7, 6],
			["caja", 34, 11],
			["caja", 13, 22],
			["caja", 26, 22],
			["arbusto", 10, 5],
			["arbusto", 30, 15],
			["arbusto", 6, 20],
			["arbusto", 36, 18],
			["arbusto", 16, 7],
			["arbusto", 23, 15],
			["arbusto", 9, 17],
			["arbusto", 31, 19],
			["flores", 11, 10],
			["flores", 28, 10],
			["flores", 15, 17],
			["flores", 24, 17],
			["flores", 8, 14],
			["flores", 32, 14],
			["poste", 18, 9],
			["poste", 20, 22],
			["pergamino", 17, 5],
			["pergamino", 21, 11],
			["pergamino", 17, 19],
			["pergamino", 21, 23],
			["moneda", 7, 6],
			["pocion", 34, 11],
			["flores", 8, 24],
			["arbusto", 30, 24],
			["flores", 16, 25],
			["roca", 36, 24],
			["columna_ladrillo", 5, 24],
			["flores", 24, 25]
		],
		"npcs": [

			{"id": "nonno_giuseppe", "nombre": "Nonno Giuseppe", "rol": "npc",
				"leccion": "Los reyes no vuelan, caminan una casilla como los antiguos; el rey siempre captura primero, y ninguna ficha osa tocar a un rey.",
				"posicion": Vector2i(17, 13), "tinte": Color.WHITE, "escala": 1.0},
			{"id": "marco", "nombre": "Marco, el alfarero", "rol": "entrenador",
				"leccion": "El dique.",
				"posicion": Vector2i(8, 8), "tinte": Color(0.7, 0.9, 1.0), "escala": 1.0},
			{"id": "giulia", "nombre": "Giulia, la tejedora", "rol": "entrenador",
				"leccion": "El puente y la protección del rey.",
				"posicion": Vector2i(30, 8), "tinte": Color(1.0, 0.8, 0.6), "escala": 1.0},
			{"id": "lorenzo", "nombre": "Lorenzo, el gladiador", "rol": "entrenador",
				"leccion": "La horca.",
				"posicion": Vector2i(8, 22), "tinte": Color(0.85, 0.85, 0.95), "escala": 1.0},
			{"id": "centinela", "nombre": "El centinela de la muralla", "rol": "entrenador",
				"leccion": "La asfixia y la prioridad de reyes.",
				"posicion": Vector2i(30, 22), "tinte": Color(0.8, 1.0, 0.8), "escala": 1.0},
			{"id": "contessa_vittoria", "nombre": "Contessa Vittoria", "rol": "jefe",
				"leccion": "La Muralla. Casi imposible de atravesar.",
				"posicion": Vector2i(19, 7), "tinte": Color(1.0, 0.84, 0.3), "escala": 1.35},
			{"id": "cantero", "nombre": "El cantero", "rol": "npc",
				"leccion": "La piedra no perdona: una columna mal puesta se cae.",
				"posicion": Vector2i(12, 16), "tinte": Color(0.85, 0.85, 0.85), "escala": 1.0,
				"caminante": true, "patrulla": [Vector2i(12, 16), Vector2i(16, 16)], "velocidad": 2.0, "pausa": 1.5},
			{"id": "vendedora", "nombre": "La vendedora del mercado", "rol": "npc",
				"leccion": "Aquí se regatea hasta el último movimiento.",
				"posicion": Vector2i(28, 14), "tinte": Color(1.0, 0.85, 0.7), "escala": 1.0,
				"caminante": true, "patrulla": [Vector2i(28, 14), Vector2i(28, 18)], "velocidad": 2.0, "pausa": 1.5},
			{"id": "vinador", "nombre": "El viñador", "rol": "npc",
				"leccion": "El vino y las damas: los dos mejoran con paciencia.",
				"posicion": Vector2i(24, 12), "tinte": Color(0.85, 0.7, 0.9), "escala": 1.0}
		],
		"entrenamiento": [
			{"posicion": Vector2i(15, 9), "sprite": "knight", "tinte": Color(0.6, 0.75, 1.0)},
			{"posicion": Vector2i(24, 15), "sprite": "rogue", "tinte": Color(1.0, 0.65, 0.55)}
		],
		"gradas": [],
	},
	"brasil": {
		"nombre": "Brasil",
		"orden": 4,
		"variante": "brasil",
		"descripcion": "La Selva y el Café. Un carnaval de sacrificios.",
		"semilla": 51,
		"suelo": [["brasil_pasto1", 5], ["brasil_pasto2", 3], ["brasil_flores", 1]],
		"borde": "roble",
		"plaza": Rect2i(),
		"estanque": {"tipo": "agua", "rect": Rect2i(13, 6, 4, 3)},
		"camino": "camino",
		"jefe": {"id": "mestre_antonio", "nombre": "Mestre Antônio"},
		"medalla": "Medalla del Café de Oro",
		"siguiente": "internacional",
		"objetos": [
			["casa", 30, 18],
			["roble", 13, 12],
			["roble", 21, 11],
			["roble", 27, 11],
			["roble", 16, 19],
			["roble", 21, 19],
			["roble", 28, 14],
			["roble", 5, 5],
			["roble", 33, 5],
			["roble", 8, 24],
			["flores", 14, 14],
			["flores", 20, 18],
			["flores", 27, 15],
			["arbusto", 23, 12],
			["barril", 14, 20],
			["casa", 4, 18],
			["arbol_selva", 4, 3],
			["arbol_selva", 10, 3],
			["arbol_selva", 18, 3],
			["arbol_selva", 24, 3],
			["arbol_selva", 30, 3],
			["arbol_selva", 36, 3],
			["arbol_selva", 3, 9],
			["arbol_selva", 36, 9],
			["arbol_selva", 10, 15],
			["arbol_selva", 33, 21],
			["arbol_selva", 24, 23],
			["arbol_selva", 6, 21],
			["arbol_selva", 14, 10],
			["arbol_selva", 21, 6],
			["arbol_selva", 28, 8],
			["arbol_selva", 5, 14],
			["arbol_selva", 33, 16],
			["arbol_selva", 20, 22],
			["roble", 17, 14],
			["roble", 26, 17],
			["roble", 12, 22],
			["roble", 35, 15],
			["arbusto_selva", 6, 6],
			["arbusto_selva", 11, 8],
			["arbusto_selva", 20, 9],
			["arbusto_selva", 25, 7],
			["arbusto_selva", 31, 12],
			["arbusto_selva", 8, 14],
			["arbusto_selva", 17, 17],
			["arbusto_selva", 29, 20],
			["arbusto_selva", 14, 24],
			["arbusto_selva", 34, 24],
			["arbusto_selva", 4, 11],
			["arbusto_selva", 22, 11],
			["arbusto_selva", 36, 13],
			["arbusto_selva", 10, 20],
			["flores", 12, 8],
			["flores", 17, 8],
			["flores", 12, 6],
			["flores", 17, 6],
			["flores", 9, 18],
			["flores", 20, 15],
			["flores", 30, 22],
			["flores", 25, 13],
			["flores", 7, 12],
			["flores", 33, 10],
			["flores", 15, 19],
			["flores", 27, 24],
			["barril", 7, 18],
			["barril", 29, 18],
			["caja", 7, 19],
			["caja", 29, 19],
			["roca", 11, 9],
			["roca", 18, 9],
			["roca", 20, 6],
			["fogata", 24, 20],
			["mariposa", 10, 5],
			["mariposa", 25, 5],
			["mariposa", 24, 21],
			["poste", 18, 10],
			["flores", 6, 25],
			["arbusto_selva", 20, 24],
			["roca", 30, 25],
			["flores", 36, 25]
		],
		"npcs": [

			{"id": "vovo_maria", "nombre": "Vovó Maria", "rol": "npc",
				"leccion": "Aqui se come hacia adelante y hacia atrás, se vuela con el rey, y si puedes comer mucho, tienes que comer mucho.",
				"posicion": Vector2i(17, 13), "tinte": Color.WHITE, "escala": 1.0},
			{"id": "rosa", "nombre": "Rosa, la cafetalera", "rol": "entrenador",
				"leccion": "La oposición y el tempo.",
				"posicion": Vector2i(8, 8), "tinte": Color(0.7, 0.9, 1.0), "escala": 1.0},
			{"id": "pedro", "nombre": "Pedro, el pescador", "rol": "entrenador",
				"leccion": "La Primera Posición.",
				"posicion": Vector2i(30, 8), "tinte": Color(1.0, 0.8, 0.6), "escala": 1.0},
			{"id": "camila", "nombre": "Camila, la bailarina", "rol": "entrenador",
				"leccion": "El cambio correcto.",
				"posicion": Vector2i(8, 22), "tinte": Color(0.85, 0.85, 0.95), "escala": 1.0},
			{"id": "ze_capoeira", "nombre": "Zé Capoeira", "rol": "entrenador",
				"leccion": "El Golpe de Ida y Vuelta y el sacrificio para coronar.",
				"posicion": Vector2i(30, 22), "tinte": Color(0.8, 1.0, 0.8), "escala": 1.0},
			{"id": "mestre_antonio", "nombre": "Mestre Antônio", "rol": "jefe",
				"leccion": "El Rey de los Finales. Él nunca pierde un final.",
				"posicion": Vector2i(19, 7), "tinte": Color(1.0, 0.84, 0.3), "escala": 1.35},
			{"id": "cafetalera", "nombre": "La cafetalera", "rol": "npc",
				"leccion": "El café se toma caliente y la partida se juega despacio.",
				"posicion": Vector2i(10, 17), "tinte": Color(0.9, 0.75, 0.6), "escala": 1.0,
				"caminante": true, "patrulla": [Vector2i(10, 17), Vector2i(15, 17)], "velocidad": 2.0, "pausa": 1.5},
			{"id": "pescador", "nombre": "El pescador", "rol": "npc",
				"leccion": "El río trae de todo, hasta buenas jugadas.",
				"posicion": Vector2i(30, 10), "tinte": Color(0.7, 0.85, 1.0), "escala": 1.0,
				"caminante": true, "patrulla": [Vector2i(30, 10), Vector2i(30, 14)], "velocidad": 2.0, "pausa": 1.5},
			{"id": "musico", "nombre": "El músico del carnaval", "rol": "npc",
				"leccion": "Toda partida es un samba: ritmo, y luego el golpe.",
				"posicion": Vector2i(22, 16), "tinte": Color(1.0, 0.9, 0.6), "escala": 1.0}
		],
		"entrenamiento": [
			{"posicion": Vector2i(14, 21), "sprite": "knight", "tinte": Color(0.6, 0.75, 1.0)},
			{"posicion": Vector2i(24, 22), "sprite": "rogue", "tinte": Color(1.0, 0.65, 0.55)}
		],
		"gradas": [],
	},
	"internacional": {
		"nombre": "Internacional",
		"orden": 5,
		"variante": "internacional",
		"descripcion": "La Arena Mundial. El campeonato del mundo, tablero de 10×10.",
		"semilla": 67,
		"suelo": [["piedra1", 5], ["piedra2", 3]],
		"borde": "cerca",
		"plaza": Rect2i(15, 10, 10, 6),
		"estanque": {},
		"camino": "camino",
		"jefe": {"id": "sumo_sacerdote_solrac", "nombre": "Sumo Sacerdote Solrac"},
		"medalla": "Medalla de la Corona Mundial",
		"siguiente": "",
		"objetos": [
			["poste", 15, 4],
			["poste", 19, 4],
			["barril", 14, 6],
			["barril", 20, 3],
			["caja", 20, 6],
			["arbusto", 14, 3],
			["cerca_h", 15, 16],
			["cerca_h", 16, 16],
			["cerca_h", 17, 16],
			["cerca_h", 18, 16],
			["cerca_h", 20, 16],
			["cerca_h", 21, 16],
			["cerca_h", 22, 16],
			["cerca_h", 23, 16],
			["cerca_h", 24, 16],
			["poste_cerca", 14, 16],
			["poste_cerca", 25, 16],
			["cerca_h", 15, 7],
			["cerca_h", 16, 7],
			["cerca_h", 17, 7],
			["cerca_h", 18, 7],
			["cerca_h", 20, 7],
			["cerca_h", 21, 7],
			["poste_cerca", 14, 7],
			["poste_cerca", 22, 7],
			["columna_ladrillo", 14, 9],
			["columna_ladrillo", 25, 9],
			["columna_ladrillo", 14, 17],
			["columna_ladrillo", 25, 17],
			["columna_ladrillo", 17, 5],
			["columna_ladrillo", 21, 5],
			["columna_ladrillo", 10, 10],
			["columna_ladrillo", 29, 10],
			["columna_ladrillo", 10, 20],
			["columna_ladrillo", 29, 20],
			["antorcha", 18, 5],
			["antorcha", 20, 5],
			["antorcha", 14, 12],
			["antorcha", 25, 12],
			["antorcha", 18, 18],
			["antorcha", 20, 18],
			["antorcha", 12, 8],
			["antorcha", 27, 8],
			["cofre", 10, 6],
			["cofre", 29, 6],
			["pergamino", 16, 11],
			["pergamino", 23, 11],
			["pergamino", 16, 14],
			["pergamino", 23, 14],
			["barril", 7, 8],
			["barril", 32, 8],
			["caja", 7, 9],
			["caja", 32, 9],
			["roca", 5, 20],
			["roca", 34, 20],
			["arbusto", 6, 12],
			["arbusto", 33, 12],
			["arbusto", 12, 21],
			["arbusto", 27, 21],
			["arbusto", 8, 16],
			["arbusto", 31, 16],
			["flores", 15, 10],
			["flores", 24, 10],
			["flores", 15, 15],
			["flores", 24, 15],
			["flores", 10, 18],
			["flores", 29, 18],
			["flores", 6, 6],
			["flores", 33, 6],
			["flores", 17, 21],
			["flores", 22, 21],
			["poste", 18, 8],
			["poste", 20, 22],
			["flores", 8, 24],
			["arbusto", 30, 24],
			["roca", 16, 25],
			["flores", 24, 25],
			["columna_ladrillo", 5, 24],
			["arbusto", 36, 24],
			["flores", 12, 25],
			["columna_ladrillo", 34, 24]
		],
		"npcs": [

			{"id": "arbitra_elena", "nombre": "Árbitra Mayor", "rol": "npc",
				"leccion": "Tablero de 10×10, veinte piezas, y la misma ley de siempre: comer hacia atrás, volar con el rey y comer lo máximo posible.",
				"posicion": Vector2i(17, 13), "tinte": Color.WHITE, "escala": 1.0},
			{"id": "estratega_holandes", "nombre": "El estratega holandés", "rol": "entrenador",
				"leccion": "Los puestos avanzados y la gran diagonal.",
				"posicion": Vector2i(8, 8), "tinte": Color(0.7, 0.9, 1.0), "escala": 1.0},
			{"id": "maestra_formaciones", "nombre": "La maestra de las formaciones", "rol": "entrenador",
				"leccion": "Las formaciones bloqueadas.",
				"posicion": Vector2i(30, 8), "tinte": Color(1.0, 0.8, 0.6), "escala": 1.0},
			{"id": "veterano_sorteo", "nombre": "El veterano del sorteo", "rol": "entrenador",
				"leccion": "A jugar con sorteo de apertura.",
				"posicion": Vector2i(8, 22), "tinte": Color(0.85, 0.85, 0.95), "escala": 1.0},
			{"id": "campeona_finales", "nombre": "La campeona de los finales 10×10", "rol": "entrenador",
				"leccion": "Los finales de reyes voladores en tablero grande.",
				"posicion": Vector2i(30, 22), "tinte": Color(0.8, 1.0, 0.8), "escala": 1.0},
			{"id": "sumo_sacerdote_solrac", "nombre": "Sumo Sacerdote Solrac", "rol": "jefe",
				"leccion": "El Guardián del Gran Tablero. Ninguna línea memorizada sirve dos veces.",
				"posicion": Vector2i(19, 7), "tinte": Color(1.0, 0.84, 0.3), "escala": 1.35},
			{"id": "vendedor_banderas", "nombre": "El vendedor de banderas", "rol": "npc",
				"leccion": "Tengo la bandera de cada campeón: la tuya aún no está hecha.",
				"posicion": Vector2i(10, 13), "tinte": Color(0.9, 0.9, 0.9), "escala": 1.0,
				"caminante": true, "patrulla": [Vector2i(10, 13), Vector2i(14, 13)], "velocidad": 2.0, "pausa": 1.5},
			{"id": "periodista", "nombre": "El periodista deportivo", "rol": "npc",
				"leccion": "Lo anoto todo: tu partida de hoy saldrá en el periódico.",
				"posicion": Vector2i(28, 12), "tinte": Color(0.8, 0.9, 1.0), "escala": 1.0,
				"caminante": true, "patrulla": [Vector2i(28, 12), Vector2i(28, 16)], "velocidad": 2.0, "pausa": 1.5},
			{"id": "veterano", "nombre": "El veterano del público", "rol": "npc",
				"leccion": "He visto cien finales aquí. El tuyo será el ciento uno.",
				"posicion": Vector2i(22, 18), "tinte": Color(0.95, 0.9, 0.75), "escala": 1.0}
		],
		"entrenamiento": [
			{"posicion": Vector2i(20, 13), "sprite": "knight", "tinte": Color(0.6, 0.75, 1.0)},
			{"posicion": Vector2i(16, 12), "sprite": "rogue", "tinte": Color(1.0, 0.65, 0.55)}
		],
		"gradas": [Rect2i(6, 3, 7, 4), Rect2i(27, 3, 7, 4)],
	},
}
