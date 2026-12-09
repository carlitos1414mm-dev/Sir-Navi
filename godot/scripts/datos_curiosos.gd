# datos_curiosos.gd
# Datos curiosos que cuentan los aldeanos nuevos de cada tierra
# (2 caminantes con patrulla + 1 estatico por tierra). Contenido de
# fase2/datos-curiosos/datos_curiosos.md §4.2: hechos reales del
# informe de investigacion y del diseno de tierras; nada inventado.
# Los NPCs quietos (entrenadores, jefe, NPC inicial) NO cambian.
# Cada NPC tiene sus propios datos: el "charlatan" de la tierra
# lleva 2 y los otros 1 cada uno. Al hablarle, el dato se elige
# al azar entre los suyos (o rota, segun lo pida quien llama).
# Sin class_name: se carga con preload() por ruta.
extends RefCounted

const DATOS_POR_NPC := {
	"espana": {
		"aguador": [
			"¿Sabías que aquí en la plaza jugamos a la sombra de los olivos? Dicen que el olivar lleva dando aceite desde antes de que naciera mi abuelo, y aquí seguimos, partida tras partida.",
			"Ojo, forastero: aquí las fichas no retroceden ni para defender. Cada paso adelante es un compromiso, como dice Don Alonso.",
		],
		"panadera": [
			"Dicen por aquí que si puedes comer mucho, tienes que comer mucho, aunque te duela. El defensor te puede obligar a tomar la captura grande… y esa captura grande puede ser una trampa.",
		],
		"pastor": [
			"¿Sabías que nuestro rey vuela por toda la diagonal y elige dónde aterriza después de cada captura? Por eso aquí una ficha sola y avanzada es la presa más fácil del tablero.",
		],
	},
	"rusia": {
		"lenador": [
			"Dicen que en las noches de nieve se oye aullar al lobo blanco por la taiga. El que le gane al General Volkov se lleva su medalla… y el lobo, dicen, te mira con respeto.",
			"Aquí las fichas muerden también hacia atrás, forastero. Una ficha que ya pasó al enemigo no está a salvo por detrás: en Rusia no existen las carreras de coronación seguras.",
		],
		"cazador": [
			"¿Sabías que en Rusia una ficha que corona en mitad de un salto no se detiene? Se corona al instante y sigue cazando como rey en la misma jugada. ¡Somos la única tierra donde pasa eso!",
		],
		"tejedora": [
			"Aquí tú eliges qué captura hacer, no hay mayoría obligatoria. Pero ojo: un tiro solo funciona si el rival no tiene ninguna captura inofensiva para escapar. Si le dejas escapatoria, el tiro es un regalo.",
		],
	},
	"italia": {
		"cantero": [
			"¿Sabías que estas columnas de mármol llevan en pie más tiempo que cualquier partida que hayas jugado? Aquí las damas se juegan como un ritual, con reglas de honor estrictas, y la muralla lo es todo.",
			"Aquí los reyes no vuelan, forastero: caminan una sola casilla, como los antiguos. Somos la única tierra donde el rey no vuela… y créeme, el final lento y de asedio es otra cosa.",
		],
		"vendedora": [
			"Dicen por aquí que ninguna ficha osa tocar a un rey: una ficha nunca puede capturar un rey, y si hay que capturar, primero van los reyes. El rey es intocable para las fichas.",
		],
		"vinador": [
			"¿Sabías que en las damas inglesas, que también usan reyes cortos como los nuestros, dos reyes ganan a un rey casi siempre? En 12.200 posiciones, solo 10 se salvan… y ni la esquina doble salva al rey solitario.",
		],
	},
	"brasil": {
		"cafetalera": [
			"¿Sabías que el café de estas laderas se toma en cada partida? Dicen que el que mejor calcula los finales se lleva el café… y la Medalla del Café de Oro, si le gana a Mestre Antônio.",
			"Aquí se come hacia adelante y hacia atrás, se vuela con el rey y si puedes comer mucho, tienes que comer mucho. Dicen que es la variante 8×8 más rica en combinaciones de todo el mundo.",
		],
		"pescador": [
			"¿Sabías que aquí una ficha puede atravesar la fila de coronación y seguir siendo ficha? Si no termina ahí, no se corona: puede capturar hacia atrás y seguir su camino como si nada.",
		],
		"musico": [
			"Dicen que las damas brasileñas son la variante oficial del campeonato de Brasil, la más cercana al juego internacional en tablero pequeño. Por eso aquí las partidas son un carnaval de sacrificios.",
		],
	},
	"internacional": {
		"vendedor_banderas": [
			"¿Sabías que aquí se juega el campeonato mundial de la FMJD? El que gana esta arena se lleva la Corona Mundial, la corona dorada del campeón del mundo.",
			"Mira el tablero, forastero: diez por diez, veinte piezas por bando. Más casillas, más piezas, más espacio para maniobrar… y la gran diagonal cruzándolo como una carretera.",
		],
		"periodista": [
			"¿Sabías que en los torneos serios no se elige la apertura? Las tres primeras jugadas se sortean de una baraja de 144 sorteos, desde 1934, y el mismo sorteo se juega dos veces con los colores cambiados.",
		],
		"veterano": [
			"Dicen que una máquina llamada Chinook resolvió las damas en 2007, después de 18 años calculando. ¿El resultado? Que con juego perfecto de ambos lados, la partida es tablas. Por eso aquí nadie se rinde antes de tiempo.",
		],
	},
}


# ¿Tiene este NPC datos curiosos?
static func tiene_datos(id_region: String, id_npc: String) -> bool:
	return DATOS_POR_NPC.has(id_region) and (DATOS_POR_NPC[id_region] as Dictionary).has(id_npc)


# Un dato al azar de ese NPC (vacio si no tiene).
static func dato_al_azar(id_region: String, id_npc: String) -> String:
	if not tiene_datos(id_region, id_npc):
		return ""
	var lista: Array = (DATOS_POR_NPC[id_region] as Dictionary)[id_npc]
	return String(lista[randi() % lista.size()])


# Todos los datos de una tierra (para pruebas: 4 por tierra, unicos).
static func datos_de_region(id_region: String) -> Array:
	var todos: Array = []
	if not DATOS_POR_NPC.has(id_region):
		return todos
	for id_npc in (DATOS_POR_NPC[id_region] as Dictionary):
		for dato in (DATOS_POR_NPC[id_region] as Dictionary)[id_npc]:
			todos.append(dato)
	return todos
