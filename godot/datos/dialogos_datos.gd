# dialogos_datos.gd
# Todos los textos de dialogo del RPG de damas, en espanol.
# Fuente: ~/workspace/damas-rpg/regiones.md (nombres, lecciones y estilos)
# e historia.md (heroe Sir Navi, el pergamino, la carta del abuelo).
# No se inventa ningun personaje nuevo: cada hablante existe en esos
# documentos. Los retratos son opcionales: "" = sin retrato (se anade
# cuando el sprite del personaje exista en res://assets/).
extends RefCounted

# Retrato del heroe (sprite ya presente en el proyecto, como en main.gd).
const RETRATO_NAVI := "res://assets/knight_idle_down.png"
# Retrato generico del rival (sprite ya presente en el proyecto).
const RETRATO_RIVAL := "res://assets/rogue_idle_down.png"


static func orden_regiones() -> Array:
	return ["espana", "rusia", "italia", "brasil", "internacional"]


static func nombre_region(id_region: String) -> String:
	match id_region:
		"espana":
			return "España — La Plaza Mayor"
		"rusia":
			return "Rusia — La Aldea Nevada"
		"italia":
			return "Italia — La Ciudad de las Columnas"
		"brasil":
			return "Brasil — La Selva y el Café"
		"internacional":
			return "Internacional — La Arena Mundial"
	return id_region


# ------------------------------------------------------------------
# Intro: la carta del abuelo (historia.md, gancho 1).
# ------------------------------------------------------------------
static func intro_historia() -> Dictionary:
	return {
		"nombre": "Sir Navi",
		"retrato": RETRATO_NAVI,
		"paginas": [
			"Entre las cosas de mi abuelo encontré un pergamino sellado con doce runas. Al tocarlo, un círculo mágico se encendió bajo mis pies.",
			"Con el pergamino venía una carta corta: «Las reglas se rompieron. Alguien tiene que volver a unirlas. Empieza por España. Y cuando llegues a la capital, recuerda: el tablero grande no perdona».",
			"Mi abuelo fue el último guardián de las reglas del Imperio del Tablero, y murió protegiéndolas. Yo no soy un príncipe ni un elegido. Soy un jugador de pueblo. Pero este pergamino es mío por derecho de sangre: por mi honor, yo reuniré las reglas que yacen dispersas por las tierras y unificaré el reino.",
		],
	}


# ------------------------------------------------------------------
# Respaldo de la carta (v0.2.3, plan §5.5.1): lo que se muestra en
# main.gd cuando el jugador va a combatir SIN haber visto la carta
# entera (nunca abrio el cofre, o la salto). 2 paginas: p.1 literal
# de la intro canonica, p.2 con la cita de la carta + p.3 condensada.
# La intro canonica de 3 paginas NO se borra: es la fuente de este
# resumen y lo que exige el autotest.
# ------------------------------------------------------------------
static func intro_historia_resumen() -> Dictionary:
	return {
		"nombre": "Sir Navi",
		"retrato": RETRATO_NAVI,
		"paginas": [
			"Entre las cosas de mi abuelo encontré un pergamino sellado con doce runas. Al tocarlo, un círculo mágico se encendió bajo mis pies.",
			"Con el pergamino venía una carta: «Las reglas se rompieron. Alguien tiene que volver a unirlas. Empieza por España. Y cuando llegues a la capital, recuerda: el tablero grande no perdona». Mi abuelo fue el último guardián de las reglas, y murió protegiéndolas. Por mi honor, yo reuniré las reglas que yacen dispersas por las tierras y unificaré el reino.",
		],
	}


# ------------------------------------------------------------------
# Respaldo de la ceremonia (v0.2.3, plan §5.5.2): 1 pagina con la
# p.3 canonica de la ceremonia (medalla + tierra que se desbloquea)
# + el nombre del bonus. Solo si se SALTO la cinematica 03; vista
# entera no muestra dialogo. Solo para las 4 tierras con ceremonia
# (internacional sigue siendo dialogo completo, plan §5.4).
# ------------------------------------------------------------------
static func ceremonia_resumen(id_region: String) -> Dictionary:
	var j: Dictionary = jefe(id_region)
	if j.is_empty():
		return {"nombre": "", "retrato": "", "paginas": []}
	var m: Dictionary = medalla(String(j.get("medalla", "")))
	var pagina3: String = String((j.get("ceremonia", []) as Array)[2]) if (j.get("ceremonia", []) as Array).size() > 2 else ""
	return {
		"nombre": String(j.get("nombre", "")),
		"retrato": "",
		"paginas": [pagina3 + " Bonus: " + String(m.get("bonus", "")) + "."],
	}


# ------------------------------------------------------------------
# Respaldo de la llegada a la capital (v0.2.3, plan §5.5.3): 1 pagina
# con las reglas del mundo condensadas (pags. 2-3 canonicas). Solo
# para "internacional" y solo cuando la cinematica 04 ya se vio
# (si se salto, el dialogo completo de Elena es el respaldo).
# ------------------------------------------------------------------
static func npc_inicial_resumen(id_region: String) -> Dictionary:
	if id_region != "internacional":
		return {"nombre": "", "retrato": "", "paginas": []}
	return {
		"nombre": "Árbitra Elena, de la FMJD",
		"retrato": "",
		"paginas": [
			"Las reglas del mundo: tablero de diez por diez, veinte piezas por bando. Las fichas comen hacia atrás, los reyes vuelan y hay que comer lo máximo posible. Y aquí el hechizo es mayor: el pergamino multiplica por veinte.",
		],
	}


# ------------------------------------------------------------------
# Respaldo del encuentro con Solrac (v0.2.3, plan §5.5.4): 1 pagina
# con los datos imprescindibles (sorteo + 20v20). Solo si se SALTO
# la cinematica 06; vista entera va directa al combate.
# ------------------------------------------------------------------
static func presentacion_solrac_resumen() -> Dictionary:
	return {
		"nombre": "Sumo Sacerdote Solrac",
		"retrato": "",
		"paginas": [
			"Sumo Sacerdote Solrac, Guardián del Gran Tablero. Cada partida empieza con un sorteo distinto de tres jugadas, y en la revancha se cambian los colores: ninguna línea memorizada sirve dos veces. Veinte contra veinte. Que hable el juego.",
		],
	}


# ------------------------------------------------------------------
# NPC inicial de cada tierra: donde estas + las 3 reglas clave.
# ------------------------------------------------------------------
static func npc_inicial(id_region: String) -> Dictionary:
	match id_region:
		"espana":
			return {
				"nombre": "Tío Mateo, el pregonero",
				"retrato": "",
				"paginas": [
					"¡Bienvenido a la antigua España, muchacho! Yo soy Tío Mateo, el pregonero de la plaza. Aquí las partidas son lentas y posicionales: se juega como es debido, sin prisas.",
					"Primera ley de esta tierra: las fichas solo van hacia adelante. Nunca hacia atrás. Cada avance es un compromiso, porque una ficha avanzada no puede retroceder a defender.",
					"Segunda: el rey vuela por toda la diagonal, a cualquier distancia, y elige dónde aterriza tras cada captura. Y tercera, la sagrada: si puedes comer, tienes que comer lo máximo posible. En empate, la que coma más reyes.",
					"Cuídate: esa mayoría obligatoria te puede forzar a entrar en una combinación mala. El defensor puede obligarte a tomar la captura grande. No ofrezcas piezas a la ligera.",
				],
			}
		"rusia":
			return {
				"nombre": "Babushka Olga, la leñadora",
				"retrato": "",
				"paginas": [
					"Acércate al fuego, niño. Yo soy Babushka Olga. Estás en la antigua Rusia, la aldea nevada de la taiga. Aquí todo el mundo caza, y una ficha nunca está a salvo. Ni siquiera por detrás.",
					"Primera ley: las fichas muerden también hacia atrás. No existen las carreras de coronación seguras. Segunda: cuando hay varias capturas, tú eliges cuál hacer. Aquí no hay mayoría obligatoria.",
					"Y tercera, la regla estrella de Rusia: si una ficha corona en mitad de un salto, no se detiene. Se corona al instante y sigue cazando como rey en la misma jugada. En Rusia, coronar primero no es una ventaja: es una avalancha.",
				],
			}
		"italia":
			return {
				"nombre": "Nonno Giuseppe, el senador retirado",
				"retrato": "",
				"paginas": [
					"Bienvenido a la antigua Italia, joven. Soy Nonno Giuseppe, senador retirado. Aquí las damas se juegan como un ritual, con reglas de honor estrictas. Y la muralla lo es todo.",
					"Escucha bien, porque aquí el rey cambia: los reyes italianos no vuelan. Caminan una casilla, como en los tiempos antiguos. Un rey aquí es una pieza de ceremonia, no un arma de largo alcance.",
					"Y el honor manda en la captura: el rey siempre captura antes que la ficha, hay que capturar reyes antes que fichas, y ninguna ficha osa tocar a un rey. Una ficha jamás puede capturar a un rey.",
					"Las fichas solo van hacia adelante, como en España, y si una ficha corona en mitad de un salto, se corona y el movimiento termina ahí. Juega con paciencia: aquí manda el asedio, no la caza.",
				],
			}
		"brasil":
			return {
				"nombre": "Vovó Maria, la cafetalera",
				"retrato": "",
				"paginas": [
					"¡Ven, siéntate, toma un café! Yo soy Vovó Maria, del cafetal. Estás en el antiguo Brasil: selva, café y música. Aquí las partidas son un carnaval de sacrificios.",
					"La regla de oro: aquí se come hacia adelante y hacia atrás, se vuela con el rey, y si puedes comer mucho, tienes que comer mucho. Aunque te duela. Captura mayoritaria, sin escapatoria.",
					"Y ojo con la última fila: la ficha que la cruza en mitad de un salto no se corona. Sigue siendo ficha hasta que la jugada termina, y solo se corona si termina ahí. Aquí gana el que mejor calcula los finales.",
				],
			}
		"internacional":
			return {
				"nombre": "Árbitra Elena, de la FMJD",
				"retrato": "",
				"paginas": [
					"Alto ahí, retador. Soy la Árbitra Elena, de la FMJD. Has llegado a la Arena Mundial, la tierra final, la de todos los países a la vez. Sin las cuatro medallas no habrías pasado de esta puerta.",
					"Las reglas del mundo: tablero de diez por diez, veinte piezas por bando, fichas que comen hacia atrás, reyes voladores y captura mayoritaria. La misma ley de siempre, en un tablero más grande.",
					"Y una cosa más: aquí el pergamino arde de otra manera. En el Gran Tablero el hechizo no multiplica por doce. Multiplica por veinte. Veinte copias. Veinte contra veinte. El tablero grande no perdona.",
				],
			}
	return {"nombre": "", "retrato": "", "paginas": []}


# ------------------------------------------------------------------
# Entrenadores: leccion ANTES del combate y recuerdo AL SER VENCIDO.
# Cada entrada: nombre, movimiento (id que se registra como aprendido),
# titulo de la leccion, paginas previas y paginas de victoria.
# ------------------------------------------------------------------
static func entrenadores(id_region: String) -> Array:
	match id_region:
		"espana":
			return [
				{
					"id": "lucia", "nombre": "Lucía, la pastora",
					"movimiento": "puente",
					"leccion": "El puente de la última fila",
					"previas": [
						"Yo soy Lucía, la pastora. Antes de pelear, te enseño lo primero que se aprende en España: el puente.",
						"El puente es la pareja de fichas de la fila trasera. Mientras esté entero, el enemigo no puede coronar por ahí. Y aquí importa más que en ningún sitio: como las fichas no capturan hacia atrás, una ficha enemiga que se cuele por la última fila es casi imposible de echar.",
						"Lección: mueve las fichas de atrás las últimas. Demuéstralo cuando juguemos.",
					],
					"victoria": [
						"Bien jugado. Has roto mi puente sin romper el tuyo. Recuerda: el puente entero cierra la puerta a la coronación.",
						"¡Lo has aprendido! Movimiento aprendido: el puente de la última fila. Mueve las fichas de atrás las últimas.",
					],
				},
				{
					"id": "diego", "nombre": "Diego, el herrero",
					"movimiento": "tiro_2x1",
					"leccion": "El tiro 2×1",
					"previas": [
						"Diego, el herrero. El hierro se forja a golpes, y el tablero también. Te enseño el tiro básico del juego: el tiro 2×1.",
						"Ofreces una pieza para que el rival tenga que capturarla, y tu pieza aterriza donde puede saltar dos en respuesta. Uno dado, dos tomados.",
						"En España el tiro es una línea forzada: la captura mayoritaria no deja al rival elegir una captura pequeña para escapar. Lección: antes de mover, pregúntate qué salto le regalas al rival.",
					],
					"victoria": [
						"¡Buen tiro! Me ofreciste la pieza y yo tuve que tomarla, y ahí estaba tu doble salto esperándome.",
						"¡Lo has aprendido! Movimiento aprendido: el tiro 2×1. Ofrece una, toma dos.",
					],
				},
				{
					"id": "sor_ines", "nombre": "Sor Inés, la molinera",
					"movimiento": "dique",
					"leccion": "El dique",
					"previas": [
						"Soy Sor Inés, la molinera. El molino no se mueve de su sitio, y mi juego tampoco. Te enseño el dique.",
						"El dique es un muro diagonal de fichas que se protegen entre ellas. Con reyes voladores, un rey enemigo puede atacar desde lejos, y solo un muro de fichas mutuamente protegidas aguanta.",
						"Una ficha sola y avanzada es la presa más fácil del tablero. Lección: avanza en formación, en parejas, nunca con una ficha sola.",
					],
					"victoria": [
						"Tu muro aguantó y el mío se abrió. El dique no se rompe por el frente: se rompe cuando una ficha se queda sola.",
						"¡Lo has aprendido! Movimiento aprendido: el dique. Avanza en formación, en parejas.",
					],
				},
				{
					"id": "guardia", "nombre": "El guardia de la plaza",
					"movimiento": "centro_tempo",
					"leccion": "El centro y el tempo",
					"previas": [
						"Yo vigilo esta plaza, y vigilo este tablero. Te enseño lo último de España: el centro y el tempo.",
						"El centro controla más diagonales y es más difícil de capturar que el borde. Y en los finales simplificados, el bando que tiene que mover suele perder terreno.",
						"Por eso hay que guardarse una jugada de espera. Lección: el que tiene la última jugada manda. El juego posicional español se gana por acumulación: centro, parejas y puente, sin regalar nada.",
					],
					"victoria": [
						"Guardaste tu jugada de espera y me dejaste sin aire. El centro era tuyo y el tempo también.",
						"¡Lo has aprendido! Movimiento aprendido: el centro y el tempo. El que tiene la última jugada manda.",
					],
				},
			]
		"rusia":
			return [
				{
					"id": "katya", "nombre": "Katya, la cazadora",
					"movimiento": "tiro_2x1",
					"leccion": "El tiro 2×1",
					"previas": [
						"Katya, la cazadora. En la taiga, el que pone el cebo manda. Te enseño el tiro 2×1, a la manera rusa.",
						"Ofreces una pieza y el rival, obligado a capturar, aterriza donde le saltas dos. Pero en Rusia hay que comprobar algo más que en España: que el rival no tenga otra captura inofensiva para elegir.",
						"Aquí la captura es de libre elección. Lección: un tiro que deja escapatoria no es un tiro, es un regalo.",
					],
					"victoria": [
						"Cerraste todas mis escapatorias antes de ofrecer el cebo. No tuve ninguna captura inofensiva a la que huir.",
						"¡Lo has aprendido! Movimiento aprendido: el tiro 2×1. En Rusia, sin escapatoria o no es un tiro.",
					],
				},
				{
					"id": "dmitri", "nombre": "Dmitri, el trampero",
					"movimiento": "tiro_3x2",
					"leccion": "El tiro 3×2",
					"previas": [
						"Dmitri, el trampero. Mi trampa tiene dos cebos. Te enseño el tiro 3×2: sacrificas dos piezas para ganar tres.",
						"Sin captura mayoritaria, el tiro 3×2 solo funciona si todas las capturas alternativas del rival llevan al mismo sitio. Hay que calcular la línea forzada completa, no solo el primer salto.",
						"Lección: calcula hasta la última casilla de aterrizaje, la tuya y la del rival.",
					],
					"victoria": [
						"Calculaste la línea entera, hasta la última casilla. Mis dos cebos te dieron tres piezas. Trampa bien puesta.",
						"¡Lo has aprendido! Movimiento aprendido: el tiro 3×2. Dos dadas, tres tomadas.",
					],
				},
				{
					"id": "sasha", "nombre": "Sasha, el pastor de renos",
					"movimiento": "goose_walk",
					"leccion": "El Goose Walk (el paseo del ganso)",
					"previas": [
						"Soy Sasha, pastor de renos. Los gansos vuelan en fila, uno tras otro, sin salirse del camino. Te enseño el Goose Walk.",
						"Es una secuencia larga de sacrificios alternos por diagonales paralelas que arrastra al rey enemigo por todo el tablero. Como cada salto es obligatorio, el defensor no tiene ninguna ramificación: solo puede seguir el camino que le marcas.",
						"Lección: una cadena de sacrificios forzados es más fuerte que una pieza de más.",
					],
					"victoria": [
						"Me llevaste de la mano por todo el tablero, salto a salto, sin dejarme elegir nada. El paseo del ganso no se para una vez empieza.",
						"¡Lo has aprendido! Movimiento aprendido: el Goose Walk. Una cadena forzada vale más que una pieza.",
					],
				},
				{
					"id": "grigori", "nombre": "Grigori, el cosaco",
					"movimiento": "slip_shot",
					"leccion": "El Slip Shot y la coronación en cadena",
					"previas": [
						"Grigori, el cosaco. Yo no cazo de frente: desvío. Te enseño el Slip Shot y la coronación en cadena.",
						"El Slip Shot sacrifica una ficha del flanco para desviar al guardia enemigo y que tu corredor se cuele hasta la fila de coronación.",
						"Y en Rusia se combina con la regla estrella de esta tierra: la ficha corona en mitad del salto y sigue capturando como rey en la misma jugada. Lección: en Rusia, coronar primero no es una ventaja, es una avalancha.",
					],
					"victoria": [
						"Tu corredor coronó en mitad del vuelo y barrió el tablero como rey sin detenerse. Eso es una avalancha, y la provocaste tú.",
						"¡Lo has aprendido! Movimiento aprendido: el Slip Shot y la coronación en cadena.",
					],
				},
			]
		"italia":
			return [
				{
					"id": "marco", "nombre": "Marco, el alfarero",
					"movimiento": "dique",
					"leccion": "El dique",
					"previas": [
						"Marco, el alfarero. El barro bien cocido no se rompe. Te enseño el dique, a la manera italiana.",
						"El muro diagonal de fichas que se protegen entre ellas. En Italia el dique es doblemente fuerte: como los reyes son cortos, no pueden saltar por encima del muro desde lejos.",
						"Y como una ficha nunca puede capturar un rey, el muro protege al rey que se esconde detrás. Lección: un muro bien construido no se rompe, se rodea… y aquí rodearlo cuesta mucho.",
					],
					"victoria": [
						"Tu muro no se rompió ni por arriba ni por los lados. El rey detrás, a salvo. Barro bien cocido.",
						"¡Lo has aprendido! Movimiento aprendido: el dique. Un muro bien construido no se rompe.",
					],
				},
				{
					"id": "giulia", "nombre": "Giulia, la tejedora",
					"movimiento": "puente",
					"leccion": "El puente y la protección del rey",
					"previas": [
						"Giulia, la tejedora. Yo tejo hilos, y también posiciones. Te enseño el puente… y el peligro del rey.",
						"El puente de la última fila ya lo conoces. Lo nuevo es esto: como el rey debe capturar antes que la ficha, un rey mal colocado puede verse obligado a capturar y meterse en una trampa.",
						"Lección: el rey es poderoso, pero la obligatoriedad de capturar con él puede ser su perdición si lo colocas mal.",
					],
					"victoria": [
						"Mi rey tuvo que capturar porque el honor lo manda, y cayó en tu trampa. El puente aguantó y el rey no.",
						"¡Lo has aprendido! Movimiento aprendido: el puente y la protección del rey. Cuida dónde dejas a tu rey.",
					],
				},
				{
					"id": "lorenzo", "nombre": "Lorenzo, el gladiador",
					"movimiento": "horca",
					"leccion": "La horca (Breeches)",
					"previas": [
						"Lorenzo, el gladiador. En la arena, un golpe bien colocado vale por dos. Te enseño la horca, la táctica de rey más temida.",
						"El rey se cuela en diagonal entre dos fichas enemigas de la misma fila con un hueco de una casilla, y una de las dos cae seguro en la jugada siguiente. Es la horca de la torre en ajedrez.",
						"Con reyes cortos, la horca es el arma reina de Italia: el rey no vuela, pero donde se coloca, mata. Lección: un rey bien colocado ataca dos piezas a la vez, y el rival solo puede salvar una.",
					],
					"victoria": [
						"Tu rey se coló entre mis dos fichas y solo pude salvar una. La horca no perdona.",
						"¡Lo has aprendido! Movimiento aprendido: la horca. Un rey bien colocado ataca dos piezas a la vez.",
					],
				},
				{
					"id": "centinela", "nombre": "El centinela de la muralla",
					"movimiento": "pin",
					"leccion": "El pin (asfixia) y la prioridad de reyes",
					"previas": [
						"Yo guardo esta muralla. Nadie pasa sin aprender el pin. Te enseño la asfixia y la prioridad de reyes.",
						"Atrapar piezas enemigas contra el borde del tablero o contra sus propias piezas hasta que no puedan moverse: se gana en el acto cuando el rival no tiene jugada legal.",
						"En Italia se combina con la regla de prioridad: obligas al rey enemigo a capturar, porque debe hacerlo antes que las fichas, y lo metes en la esquina simple, donde es fácil de encerrar. Lección: la victoria no siempre es comerlo todo; a veces es no dejarle moverse.",
					],
					"victoria": [
						"Me encerraste contra el borde y mi rey tuvo que capturar hacia tu trampa. Sin jugada legal, sin partida.",
						"¡Lo has aprendido! Movimiento aprendido: el pin. A veces ganar es no dejarle moverse.",
					],
				},
			]
		"brasil":
			return [
				{
					"id": "rosa", "nombre": "Rosa, la cafetalera",
					"movimiento": "oposicion_tempo",
					"leccion": "La oposición y el tempo",
					"previas": [
						"Rosa, la cafetalera. El café bueno se hace esperando. Te enseño la oposición y el tempo.",
						"En un final simplificado, el bando que tiene que mover suele perder terreno. Quien no tiene la jugada controla las casillas clave.",
						"Guardarse una jugada de espera en la mano es una habilidad central de final. En Brasil los finales de reyes voladores se deciden por un tiempo: un movimiento de más o de menos cambia el ganador. Lección: a veces la mejor jugada es no tener que jugar.",
					],
					"victoria": [
						"Guardaste tu jugada de espera y yo tuve que mover primero. El final era mío hasta que el tempo cambió de manos.",
						"¡Lo has aprendido! Movimiento aprendido: la oposición y el tempo. A veces la mejor jugada es no tener que jugar.",
					],
				},
				{
					"id": "pedro", "nombre": "Pedro, el pescador",
					"movimiento": "primera_posicion",
					"leccion": "La Primera Posición (versión brasileña)",
					"previas": [
						"Pedro, el pescador. Yo pesco finales, no peces. Te enseño la Primera Posición, el final clásico que todo jugador serio debe conocer.",
						"Dos reyes contra un rey y una ficha encerrada en un lado. Con la oposición a favor, el atacante gana persiguiendo al rey, forzando la ficha hacia adelante y cortándole la salida. Sin la oposición, es tablas.",
						"Ojo: la versión clásica está calculada para reyes cortos, y aquí los reyes vuelan y las fichas capturan hacia atrás. Yo te enseño la versión brasileña, no la inglesa. Lección: los finales no se improvisan, se conocen.",
					],
					"victoria": [
						"Perseguiste a mi rey, forzaste mi ficha hacia adelante y me cortaste la salida. La Primera Posición, jugada como es debido.",
						"¡Lo has aprendido! Movimiento aprendido: la Primera Posición. Los finales no se improvisan, se conocen.",
					],
				},
				{
					"id": "camila", "nombre": "Camila, la bailarina",
					"movimiento": "cambio_correcto",
					"leccion": "El cambio correcto (trading down)",
					"previas": [
						"Camila, la bailarina. Bailar es saber cuándo dar un paso y cuándo no. Te enseño el cambio correcto.",
						"El bando que va por delante debe simplificar con cambios parejos, pero solo si el último cambio deja un final ganado. Hay que contar el final al que lleva cada cambio antes de comer.",
						"Tres reyes contra dos se cambia a dos contra uno, ganado. Dos contra dos se cambia a uno contra uno, tablas. Lección: no cambies por cambiar; cuenta el final primero.",
					],
					"victoria": [
						"Contaste cada cambio antes de comer, y el último te dejó un final ganado. Cambiar por cambiar habría sido tablas.",
						"¡Lo has aprendido! Movimiento aprendido: el cambio correcto. Cuenta el final primero.",
					],
				},
				{
					"id": "ze", "nombre": "Zé Capoeira",
					"movimiento": "in_and_out",
					"leccion": "El In-and-Out Pitch y el sacrificio para coronar",
					"previas": [
						"¡Zé Capoeira! En la capoeira se entra y se sale, y en el tablero también. Te enseño el In-and-Out Pitch.",
						"Sacrificas una ficha dentro de la diagonal enemiga, obligando a una ficha rival a saltar a una casilla avanzada, y luego se vuelve a saltar hacia el territorio vaciado en una cascada de multi-saltos.",
						"Es el arte del sacrificio para coronar primero: dar una ficha para ganar el primer rey, que luego caza a las fichas enemigas. Lección: una ficha dada a tiempo vale un rey.",
					],
					"victoria": [
						"Tu sacrificio abrió la diagonal y tu primer rey cazó todo lo que quedaba. Una ficha dada a tiempo, un rey ganado.",
						"¡Lo has aprendido! Movimiento aprendido: el In-and-Out Pitch. Una ficha dada a tiempo vale un rey.",
					],
				},
			]
		"internacional":
			return [
				{
					"id": "estratega", "nombre": "El estratega holandés",
					"movimiento": "outposts",
					"leccion": "Los puestos avanzados (outposts) y la gran diagonal",
					"previas": [
						"Soy el estratega holandés. En el tablero grande, el que manda en la diagonal larga manda en la partida. Te enseño los puestos avanzados.",
						"La diagonal larga es la gran carretera del tablero: un rey ahí es difícil de desalojar. Y una ficha avanzada y apoyada, un outpost, controla el juego desde dentro del territorio enemigo.",
						"Lección: en el tablero grande, el que manda en la diagonal larga manda en la partida.",
					],
					"victoria": [
						"Tu outpost se plantó en mi territorio y no lo pude echar. La gran carretera era tuya.",
						"¡Lo has aprendido! Movimiento aprendido: los puestos avanzados. Manda en la diagonal larga.",
					],
				},
				{
					"id": "maestra", "nombre": "La maestra de las formaciones",
					"movimiento": "formaciones_bloqueadas",
					"leccion": "Las formaciones bloqueadas",
					"previas": [
						"Yo soy la maestra de las formaciones. En el juego internacional, los muros de piezas se traban entre sí y cierran sectores enteros del tablero.",
						"Son las formaciones bloqueadas: la partida se juega a quién rompe el bloqueo primero y a quién lo aprovecha.",
						"Lección: un bloqueo no es un empate, es una pregunta: ¿quién lo rompe mejor?",
					],
					"victoria": [
						"Rompiste el bloqueo en el momento justo y el sector entero se abrió para ti. El bloqueo era una pregunta, y tú tenías la respuesta.",
						"¡Lo has aprendido! Movimiento aprendido: las formaciones bloqueadas. ¿Quién lo rompe mejor?",
					],
				},
				{
					"id": "veterano", "nombre": "El veterano del sorteo",
					"movimiento": "sorteo",
					"leccion": "Jugar con sorteo de apertura",
					"previas": [
						"Soy el veterano del sorteo. He jugado cien torneos y nunca he repetido una apertura. Te enseño a jugar con sorteo.",
						"En los torneos serios no se elige la apertura: las tres primeras jugadas se sortean de una baraja de 144 sorteos, y el mismo sorteo se juega dos veces con los colores cambiados.",
						"El veterano enseña a no depender de líneas memorizadas: a leer la posición que te toca, sea cual sea. Lección: el que solo sabe una apertura, no sabe jugar.",
					],
					"victoria": [
						"No memorizaste nada y leíste la posición tal como vino. Eso es jugar de verdad.",
						"¡Lo has aprendido! Movimiento aprendido: jugar con sorteo de apertura. Lee la posición que te toca.",
					],
				},
				{
					"id": "campeona", "nombre": "La campeona de los finales 10×10",
					"movimiento": "finales_10x10",
					"leccion": "Los finales de reyes voladores en tablero grande",
					"previas": [
						"Soy la campeona de los finales 10×10. En el tablero grande, los finales son otra cosa. Te enseño a cerrarlos.",
						"Hay más casillas para huir, el rey solitario es mucho más difícil de acorralar y el reloj de 40 jugadas sin captura ni avance manda.",
						"Te enseño a contar el final, a usar el tempo y a no dejar que un final ganado se escape por el reloj. Lección: en el tablero grande, ganar el final es saber cuándo parar de perseguir y cuándo cerrar la red.",
					],
					"victoria": [
						"Cerraste la red en el momento justo, sin dejar que el final se te escapara por el reloj. Perseguir sin cerrar no gana.",
						"¡Lo has aprendido! Movimiento aprendido: los finales 10×10. Saber cuándo cerrar la red.",
					],
				},
			]
	return []


static func entrenador(id_region: String, id_entrenador: String) -> Dictionary:
	for e in entrenadores(id_region):
		if e["id"] == id_entrenador:
			return e
	return {}


# ------------------------------------------------------------------
# Jefes: presentacion antes del combate y ceremonia de medalla.
# ------------------------------------------------------------------
static func jefes() -> Dictionary:
	return {
		"espana": {
			"nombre": "Don Alonso el Firme",
			"titulo": "El maestro posicional",
			"estilo": "Old Faithful",
			"medalla": "olivar",
			"medalla_nombre": "Medalla del Olivar",
			"presentacion": [
				"Don Alonso el Firme. Maestro posicional. Su apertura, la Old Faithful, es la mejor primera jugada que existe, y su puente no se ha roto en cuarenta años.",
				"Nunca regala nada. No sacrifica sin una victoria forzada calculada. Acumula ventajitas de posición durante cuarenta jugadas y convierte los finales sin fallar. No se le gana con un truco: hay que superarlo posicionalmente, jugada a jugada.",
				"Sentaos, muchacho. El tablero os espera, y yo también.",
			],
			"ceremonia": [
				"Don Alonso se levanta despacio y os mira como se mira a un igual. «Bien jugado. No me ganasteis con un truco. Me superasteis jugada a jugada. Eso no se olvida».",
				"Os entrega la Medalla del Olivar: una rama de olivo de oro sobre fondo de plaza. «Esta medalla es la llave de Rusia. Allí las fichas muerden también hacia atrás. Que el puente os acompañe».",
				"¡Medalla obtenida: Medalla del Olivar! Se desbloquea Rusia — La Aldea Nevada.",
			],
		},
		"rusia": {
			"nombre": "General Volkov",
			"titulo": "El Llamador de Tiros",
			"estilo": "Shot-Caller",
			"medalla": "lobo",
			"medalla_nombre": "Medalla del Lobo Blanco",
			"presentacion": [
				"General Volkov. El Llamador de Tiros. Cada pieza que ofrece es una pregunta con la respuesta ya calculada.",
				"Busca la cadena de capturas forzadas en cada posición y la extiende hasta el final, por larga que sea. Castiga cualquier captura aceptada sin revisar la casilla de aterrizaje.",
				"Si aceptáis un sacrificio envenenado, la combinación ya estaba calculada tres saltos antes. ¿Seguro que queréis jugar, joven?",
			],
			"ceremonia": [
				"El General se queda mirando el tablero un buen rato. «Calculé tres saltos por delante. Vos calculasteis cuatro. No tengo nada que enseñaros aquí».",
				"Os entrega la Medalla del Lobo Blanco: un lobo blanco sobre nieve azul. «Italia os espera. Allí los reyes no vuelan, y una ficha jamás toca a un rey. Recordad lo que aprendisteis: calculad hasta la última casilla».",
				"¡Medalla obtenida: Medalla del Lobo Blanco! Se desbloquea Italia — La Ciudad de las Columnas.",
			],
		},
		"italia": {
			"nombre": "Contessa Vittoria",
			"titulo": "La Muralla",
			"estilo": "Dyke",
			"medalla": "columna",
			"medalla_nombre": "Medalla de la Columna",
			"presentacion": [
				"Contessa Vittoria. La Muralla. Su formación dique es casi imposible de atravesar: cada ataque choca contra una ficha protegida.",
				"Cada ficha avanzada y sola es castigada. Gana estrangulando la movilidad del rival hasta que no le queda aire, y corona primero por el ala que dejaste fina.",
				"No busca el tiro espectacular: busca que no podáis jugar. Adelante, retador. Intentad pasar.",
			],
			"ceremonia": [
				"La Contessa inclina la cabeza, con respeto. «Mi muralla se abrió porque vos no dejasteis ninguna ficha sola. Eso es jugar con honor».",
				"Os entrega la Medalla de la Columna: una columna de mármol con corona de laurel. «Brasil os espera. Allí todo es sacrificio y carnaval, y los finales se deciden por un tiempo. Que la muralla os acompañe».",
				"¡Medalla obtenida: Medalla de la Columna! Se desbloquea Brasil — La Selva y el Café.",
			],
		},
		"brasil": {
			"nombre": "Mestre Antônio",
			"titulo": "El Rey de los Finales",
			"estilo": "Kingmaker",
			"medalla": "cafe",
			"medalla_nombre": "Medalla del Café de Oro",
			"presentacion": [
				"Mestre Antônio. El Rey de los Finales. Cambia a propósito hacia finales que un humano juzga mal, y una vez que quedan pocas piezas, no se le puede superar.",
				"Os aviso, retador: él nunca pierde un final. Hay que ganarle antes de llegar ahí… o empatarle. Es el jefe que más injusto parece.",
				"Pero vos ya sabéis contar finales. Sentaos. El café está caliente, y el tablero también.",
			],
			"ceremonia": [
				"Mestre Antônio ríe y os sirve un café. «Me ganasteis antes del final. Así se juega contra mí, y lo hicisteis».",
				"Os entrega la Medalla del Café de Oro: un grano de café dorado. «Con las cuatro medallas, la Arena Mundial os abre sus puertas. El Gran Tablero, diez por diez, veinte contra veinte. Id y sed campeón».",
				"¡Medalla obtenida: Medalla del Café de Oro! Se desbloquea el torneo final: Internacional — La Arena Mundial.",
			],
		},
		"internacional": {
			"nombre": "Sumo Sacerdote Solrac",
			"titulo": "El Guardián del Gran Tablero",
			"estilo": "Ballot Master",
			"medalla": "corona",
			"medalla_nombre": "Medalla de la Corona Mundial",
			"presentacion": [
				"Sumo Sacerdote Solrac. El Guardián del Gran Tablero. Nadie ha llegado a retarle en años. No hace trampas: no necesita hacerlas. Ve el tablero entero, diez jugadas por delante.",
				"Cada partida empieza con un sorteo distinto de tres jugadas, y en la revancha se cambian los colores. Ninguna línea memorizada sirve dos veces: pone a prueba la adaptabilidad, no la preparación.",
				"El Gran Tablero no se conquista con memoria, sino con juicio. Yo soy el espejo en el que se mira todo retador: el mismo hechizo, el mismo tablero, el camino contrario. Superadme, y el título será vuestro. El examen es el tablero más grande, con el hechizo más grande, contra el jugador más grande.",
			],
			"ceremonia": [
				"El Sumo Sacerdote se levanta y el estadio entero guarda silencio. «Nadie me había ganado en frío, sin líneas memorizadas. Lo hicisteis vos».",
				"Os entrega la Medalla de la Corona Mundial: la corona dorada del campeón de la FMJD. «Quien gana el torneo final decide las reglas. Las reglas se rompieron, Sir Navi. Ahora son vuestras. Unidlas».",
				"¡Medalla obtenida: Medalla de la Corona Mundial! ¡Sois el Campeón del Mundo! El reino vuelve a ser uno.",
			],
		},
	}


static func jefe(id_region: String) -> Dictionary:
	var todos: Dictionary = jefes()
	if todos.has(id_region):
		return todos[id_region]
	return {}


# ------------------------------------------------------------------
# Medallas y sus bonus de un solo uso por combate (mecanicas.md §2.3).
# Los tres efectos que rompian reglas se redefinieron como ayudas de
# informacion (avisos y resaltados): nunca dan jugadas ilegales ni
# informacion oculta. La Corona Mundial es solo cosmetica.
# ------------------------------------------------------------------
static func medallas() -> Dictionary:
	return {
		"olivar": {
			"nombre": "Medalla del Olivar",
			"region": "espana",
			"bonus": "Puente firme",
			"bonus_descripcion": "Una vez por combate, el juego resalta tu puente (las fichas de la última fila) y te avisa antes de hacer una jugada que lo rompería.",
			"cosmetico": false,
		},
		"lobo": {
			"nombre": "Medalla del Lobo Blanco",
			"region": "rusia",
			"bonus": "Aullido",
			"bonus_descripcion": "Una vez por combate, puedes ver qué captura te va a obligar a hacer el rival en su siguiente turno. Es una pista, no una jugada automática.",
			"cosmetico": false,
		},
		"columna": {
			"nombre": "Medalla de la Columna",
			"region": "italia",
			"bonus": "Muralla",
			"bonus_descripcion": "Una vez por combate, el juego resalta las casillas seguras, aquellas en las que una ficha tuya no podría ser capturada en el próximo turno, para que coloques tu muralla.",
			"cosmetico": false,
		},
		"cafe": {
			"nombre": "Medalla del Café de Oro",
			"region": "brasil",
			"bonus": "Tempo",
			"bonus_descripcion": "Una vez por combate, el juego te señala la jugada de espera disponible en la posición actual, si la hay.",
			"cosmetico": false,
		},
		"corona": {
			"nombre": "Medalla de la Corona Mundial",
			"region": "internacional",
			"bonus": "Campeón",
			"bonus_descripcion": "Solo cosmética: tu círculo de invocación ×20 es dorado y tu título en el mapa es «Campeón del Mundo».",
			"cosmetico": true,
		},
	}


static func medalla(id_medalla: String) -> Dictionary:
	var todas: Dictionary = medallas()
	if todas.has(id_medalla):
		return todas[id_medalla]
	return {}


# Nombres legibles de los movimientos aprendidos (para la pantalla de progreso).
static func nombres_movimientos() -> Dictionary:
	return {
		"puente": "El puente de la última fila",
		"dique": "El dique",
		"tiro_2x1": "El tiro 2×1",
		"tiro_3x2": "El tiro 3×2",
		"centro_tempo": "El centro y el tempo",
		"goose_walk": "El Goose Walk (paseo del ganso)",
		"slip_shot": "El Slip Shot y la coronación en cadena",
		"horca": "La horca (Breeches)",
		"pin": "El pin (asfixia)",
		"oposicion_tempo": "La oposición y el tempo",
		"primera_posicion": "La Primera Posición",
		"cambio_correcto": "El cambio correcto",
		"in_and_out": "El In-and-Out Pitch",
		"outposts": "Los puestos avanzados (outposts)",
		"formaciones_bloqueadas": "Las formaciones bloqueadas",
		"sorteo": "Jugar con sorteo de apertura",
		"finales_10x10": "Los finales 10×10",
	}
