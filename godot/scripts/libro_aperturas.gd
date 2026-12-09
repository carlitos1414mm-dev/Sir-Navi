# libro_aperturas.gd
# Libro de aperturas de "Damas RPG": datos, no codigo especial.
# Las lineas son las del informe de estrategia (teoria inglesa clasica:
# Old Faithful, Dyke, Glasgow, White Doctor, Goose Walk...), guardadas
# en numeracion clasica 1-32 tal como aparecen en los libros (las negras
# mueven primero en la teoria inglesa) y ESPEJADAS al cargar (casilla
# c -> 33-c) porque en este juego mueven las BLANCAS primero.
#
# NUMERACION CLASICA 1-32 <-> MOTOR
# ----------------------------------
# Casilla clasica = fila*4 + (columna//2) + 1 en casillas oscuras.
# Fila 0 = fondo de las negras (casillas 1-4), fila 7 = fondo de las
# blancas (casillas 29-32). Inversa: fila = (c-1)/4;
# columna = 2*((c-1)%4) + (1 si la fila es par, 0 si es impar).
# Ejemplos: 1 -> (0,1) ; 4 -> (0,7) ; 11 -> (2,5) ; 22 -> (5,2) ;
# 29 -> (7,0) ; 32 -> (7,6). Verificado en tools/test_ia.gd.
#
# COMO SE USA
# -----------
# construir_libro(id_variante) juega cada linea con el propio motor
# desde la posicion inicial y guarda, por clave de posicion, la
# siguiente jugada de la linea. Si una jugada de la linea NO es legal
# en esa variante (por mayoria, por prioridad italiana, por captura
# hacia atras...), la linea se trunca ahi: el libro nunca propone una
# jugada ilegal y nunca inventa una continuacion. Por eso el libro es
# POR VARIANTE aunque las lineas de datos sean las mismas.
#
# LIMITES HONESTOS
# ----------------
# - Las lineas vienen de la teoria INGLESA (reyes cortos, fichas solo
#   hacia adelante, captura libre). Sirven como estructura e ideas;
#   el constructor solo verifica LEGALIDAD jugada a jugada en cada
#   variante, no que la linea sea buena en ese reglamento. La
#   revision profunda linea por linea y por variante queda pendiente
#   (ver mecanicas.md §3.5.3).
# - Internacional (10x10) NO tiene libro: la numeracion 1-32 no
#   existe en ese tablero. jugada_libro() devuelve {} siempre ahi.
# - El libro solo se consulta en los primeros movimientos
#   (jugadas <= 8). Si la posicion sale del libro, se busca normal.
# - Souter / Fife / Whilter no se incluyen: la fuente escribe dos
#   veces "22-17" en la continuacion y la segunda no es legal (la
#   ficha ya salio de la 22); queda pendiente verificar la linea real.
extends RefCounted

const Motor = preload("res://scripts/damas_motor.gd")

# El libro solo vale en los primeros movimientos (medias jugadas).
const MAX_JUGADAS_LIBRO := 8

# Cache por variante: id -> {clave_posicion: Array de {desde, hasta}}.
static var _mapas := {}


# ------------------------------------------------------------------
# Numeracion clasica 1-32
# ------------------------------------------------------------------

static func clasica_a_casilla(c: int) -> Vector2i:
	# Casilla clasica 1-32 -> Vector2i(fila, columna) del motor.
	# Devuelve (-1,-1) si c esta fuera de 1-32.
	if c < 1 or c > 32:
		return Vector2i(-1, -1)
	var fila: int = (c - 1) / 4
	var columna: int = 2 * ((c - 1) % 4) + (1 if fila % 2 == 0 else 0)
	return Vector2i(fila, columna)


static func casilla_a_clasica(casilla: Vector2i) -> int:
	# Vector2i(fila, columna) del motor -> casilla clasica 1-32.
	# Devuelve -1 si la casilla no es oscura o esta fuera del 8x8.
	var fila: int = casilla.x
	var columna: int = casilla.y
	if fila < 0 or fila > 7 or columna < 0 or columna > 7:
		return -1
	if (fila + columna) % 2 == 0:
		return -1
	return fila * 4 + (columna / 2) + 1


static func espejo(c: int) -> int:
	# Espejo vertical del tablero clasico: 1 <-> 32, 11 <-> 22...
	# Al espejar una linea inglesa (negras primero) se obtiene la
	# misma linea con las blancas primero, que es como se juega aqui.
	return 33 - c


# ------------------------------------------------------------------
# Datos: lineas con nombre (numeracion clasica, negras primero,
# tal como aparecen en los libros; se espejan al construir).
# Cada jugada es [desde, hasta]; un salto se escribe desde-hasta
# aunque sea multi-salto (el motor resuelve la cadena completa).
# ------------------------------------------------------------------

static func lineas() -> Array:
	return [
		{"nombre": "Old Faithful — 23-19", "jugadas": [[11, 15], [23, 19]]},
		{"nombre": "Old Faithful — 22-18 (Single Corner)", "jugadas": [[11, 15], [22, 18]]},
		{"nombre": "Old Faithful — 22-17", "jugadas": [[11, 15], [22, 17]]},
		{"nombre": "Old Faithful — 23-18 (Cross)", "jugadas": [[11, 15], [23, 18]]},
		{"nombre": "Old Faithful — 24-19 (Second Double Corner)", "jugadas": [[11, 15], [24, 19]]},
		{"nombre": "Old Faithful — 24-20", "jugadas": [[11, 15], [24, 20]]},
		{"nombre": "Old Faithful — 21-17", "jugadas": [[11, 15], [21, 17]]},
		{"nombre": "Kelso", "jugadas": [[10, 15]]},
		{"nombre": "Denny", "jugadas": [[10, 14]]},
		{"nombre": "Dundee", "jugadas": [[12, 16]]},
		{"nombre": "Edinburgh", "jugadas": [[9, 13]]},
		{"nombre": "Bristol", "jugadas": [[11, 16]]},
		{"nombre": "Bristol (Hoyle)", "jugadas": [[11, 16], [24, 20], [16, 19]]},
		{"nombre": "Bristol Cross", "jugadas": [[11, 16], [23, 18]]},
		{"nombre": "Double Corner", "jugadas": [[9, 14], [22, 18]]},
		{"nombre": "Pioneer", "jugadas": [[9, 14], [22, 17]]},
		{"nombre": "Dyke", "jugadas": [[11, 15], [22, 17], [15, 19]]},
		{"nombre": "Glasgow", "jugadas": [[11, 15], [23, 19], [8, 11], [22, 17], [11, 16]]},
		{"nombre": "Old Fourteenth", "jugadas": [[11, 15], [23, 19], [8, 11], [22, 17], [4, 8]]},
		{"nombre": "Alma", "jugadas": [[11, 15], [23, 19], [8, 11], [22, 17], [3, 8]]},
		{"nombre": "Centre", "jugadas": [[11, 15], [23, 19], [8, 11], [22, 17], [15, 18]]},
		{"nombre": "Defiance", "jugadas": [[11, 15], [23, 19], [9, 14], [27, 23]]},
		{"nombre": "Ayrshire Lassie", "jugadas": [[11, 15], [24, 20], [8, 11], [28, 24]]},
		{"nombre": "White Doctor", "jugadas": [[11, 16], [22, 18], [10, 14], [25, 22], [8, 11], [24, 20], [16, 19], [23, 16], [14, 23], [26, 19]]},
		{"nombre": "Laird and Lady (Black Doctor)", "jugadas": [[11, 15], [23, 19], [8, 11], [22, 17], [9, 13], [17, 14]]},
		# Goose Walk: la linea de trampa clasica. La jugada 27-24 de
		# las blancas es el error (?? en la fuente); la refutacion
		# 15-19! y la cadena posterior van incluidas para que el
		# libro sepa rematar si el rival cae en la trampa.
		{"nombre": "Goose Walk (trampa)", "jugadas": [[11, 15], [22, 18], [15, 22], [25, 18], [8, 11], [29, 25], [4, 8], [25, 22], [12, 16], [24, 20], [10, 15], [27, 24], [15, 19], [24, 15], [16, 19], [23, 16], [9, 14], [18, 9], [11, 25], [28, 24], [5, 14]]},
	]


# ------------------------------------------------------------------
# Construccion del libro por variante
# ------------------------------------------------------------------

static func _clave(estado: Dictionary) -> String:
	return str(estado["tablero"]) + "|" + str(estado["turno"])


static func _buscar_legal(legales: Array, desde: Vector2i, hasta: Vector2i) -> Dictionary:
	for jugada in legales:
		if jugada["desde"] == desde and jugada["hasta"] == hasta:
			return jugada
	return {}


static func construir_libro(id_variante: String) -> Dictionary:
	# Juega cada linea con el motor y guarda posicion -> siguiente
	# jugada. Devuelve el mapa. Las lineas ilegales en la variante
	# se truncan en la primera jugada no legal.
	if _mapas.has(id_variante):
		return _mapas[id_variante]
	var mapa := {}
	if id_variante == "internacional":
		# 10x10: no hay numeracion 1-32; libro vacio.
		_mapas[id_variante] = mapa
		return mapa
	for linea in lineas():
		var estado: Dictionary = Motor.nueva_partida(id_variante)
		for par in linea["jugadas"]:
			var desde: Vector2i = clasica_a_casilla(espejo(int(par[0])))
			var hasta: Vector2i = clasica_a_casilla(espejo(int(par[1])))
			var legales: Array = Motor.jugadas_legales(estado)
			var jugada: Dictionary = _buscar_legal(legales, desde, hasta)
			if jugada.is_empty():
				break
			var clave: String = _clave(estado)
			if not mapa.has(clave):
				mapa[clave] = []
			var lista: Array = mapa[clave]
			var ya := false
			for guardada in lista:
				if guardada["desde"] == desde and guardada["hasta"] == hasta:
					ya = true
			if not ya:
				lista.append({"desde": desde, "hasta": hasta})
			estado = Motor.aplicar_jugada(estado, jugada)
			if estado == null:
				break
	_mapas[id_variante] = mapa
	return mapa


static func info_libro(id_variante: String) -> Dictionary:
	# Estadisticas del libro construido (para pruebas y diagnostico).
	var mapa: Dictionary = construir_libro(id_variante)
	var total_jugadas := 0
	for clave in mapa:
		total_jugadas += (mapa[clave] as Array).size()
	return {
		"variante": id_variante,
		"lineas_datos": lineas().size(),
		"posiciones": mapa.size(),
		"jugadas_guardadas": total_jugadas,
	}


static func jugada_libro(estado: Dictionary) -> Dictionary:
	# Jugada de libro para la posicion actual, o {} si no hay.
	# Solo en los primeros movimientos y solo en tablero 8x8.
	if int(estado["jugadas"]) > MAX_JUGADAS_LIBRO:
		return {}
	var reglas: Dictionary = estado["reglas"]
	if int(reglas["tamano"]) != 8:
		return {}
	var mapa: Dictionary = construir_libro(String(reglas["id"]))
	var entradas: Array = mapa.get(_clave(estado), [])
	if entradas.is_empty():
		return {}
	var legales: Array = Motor.jugadas_legales(estado)
	for entrada in entradas:
		var jugada: Dictionary = _buscar_legal(legales, entrada["desde"], entrada["hasta"])
		if not jugada.is_empty():
			return jugada
	return {}


# ------------------------------------------------------------------
# Sorteo de 3 jugadas (Ballot Master, Sumo Sacerdote Solrac)
# ------------------------------------------------------------------

static func sorteo_tres_jugadas(id_variante: String) -> Dictionary:
	# Juega 3 medias jugadas legales al azar desde la posicion
	# inicial (blancas, negras, blancas) y devuelve el estado
	# resultante y las 3 jugadas. Es la version jugable del sorteo
	# de 3 jugadas: ninguna linea memorizada sirve dos veces.
	# NOTA: el sorteo oficial usa una baraja aprobada de 144
	# sorteos; aqui se sortean 3 jugadas legales cualesquiera, que
	# es equivalente a efectos de juego (apertura impredecible).
	# La baraja cerrada de 144 es trabajo futuro, no un bloqueo.
	var estado: Dictionary = Motor.nueva_partida(id_variante)
	var jugadas: Array = []
	for _i in range(3):
		if Motor.estado_partida(estado) != Motor.EN_CURSO:
			break
		var legales: Array = Motor.jugadas_legales(estado)
		if legales.is_empty():
			break
		var jugada: Dictionary = legales[randi() % legales.size()]
		jugadas.append(jugada)
		estado = Motor.aplicar_jugada(estado, jugada)
	return {"estado": estado, "jugadas": jugadas}
