# damas_ia.gd
# IA de "Damas RPG" (Godot 4.3, sin class_name).
# Receta Chinook (informe §3, mecanicas.md §3.1):
#   minimax con poda alfa-beta + profundizacion iterativa +
#   ordenacion de jugadas (capturas y coronaciones primero) +
#   extension de quiescencia por cadenas de captura forzada +
#   evaluacion lineal estilo Chinook con pesos POR VARIANTE +
#   libro de aperturas + base de finales exacta en vivo.
#
# No hace trampas: usa solo las jugadas legales del motor, las
# mismas reglas que el jugador, sin informacion oculta. La
# dificultad viene de profundidad + libro + finales, nunca de
# romper reglas (mecanicas.md §3.5.5).
#
# ESTILOS (un estilo = pesos de evaluacion + sesgo en la raiz)
# -----------------------------------------------------------
# Entrenadores (profundidad 5-7 segun estilo):
#   bookkeeper : posicional (centro x3, ultima fila x2, movilidad x2)
#   gambler    : sacrificador (tiro/amenaza x3, carrera de coronacion
#                x3, material x0.7)
#   trapper    : trampero (bonus a crear captura forzada al rival y a
#                casillas que permiten doble salto)
#   closer     : finales (rey x1.3, tempo/oposicion, simplificar si va
#                por delante)
# Jefes (profundidad 10 + libro + finales):
#   old_faithful : Don Alonso, posicional (como bookkeeper)
#   shot_caller  : General Volkov, tactico (gambler + trapper +
#                extension de cadenas forzadas)
#   dyke         : Contessa Vittoria, muralla (cadenas de proteccion
#                mutua, puente hasta el final)
#   kingmaker    : Mestre Antonio, finales (rey x1.4, carrera x3,
#                finales exactos lo antes posible)
#   ballot_master: Sumo Sacerdote Solrac, sorteo (como bookkeeper; el
#                sorteo de 3 jugadas va aparte, ver sorteo_ballot())
#
# El bonus de estilo en la raiz tiene TOPE (15 centipeones = 0,15
# peones, mecanicas.md §3.3): el estilo se nota en que jugada elige
# entre varias casi iguales, nunca en jugar una jugada perdedora
# por sabor.
#
# TIEMPO POR JUGADA
# -----------------
# Profundizacion iterativa con tope de tiempo (por defecto 800 ms
# entrenadores, 12000 ms jefes — decision de Carlos 2026-12-08:
# pensar es parte del juego de estrategia): si se agota el tiempo
# una profundidad, se devuelve la mejor jugada de la profundidad
# anterior completada. En el movil la jugada nunca se dispara.
extends RefCounted

const Motor = preload("res://scripts/damas_motor.gd")
const Libro = preload("res://scripts/libro_aperturas.gd")
const Finales = preload("res://scripts/damas_finales.gd")

# Puntuacion de mate (en centipeones). La evaluacion tipica esta en
# el rango de +-3000, asi que 100000 queda muy por encima.
const MATE := 100000

# Extension maxima de quiescencia (medias jugadas) a traves de
# cadenas de captura forzada. Las capturas siempre quitan piezas,
# asi que la cadena termina sola; el tope es un seguro.
const LIMITE_QUIESCENCIA := 12

# Tope del bonus de estilo en la raiz (centipeones): 0,15 peones.
const BONUS_ESTILO_MAX := 15

# Profundidad fija de los jefes (decision 6 de mecanicas.md).
const PROFUNDIDAD_JEFE := 10

# Tope de tiempo por defecto (ms) para entrenadores y jefes.
const TIEMPO_ENTRENADOR_MS := 800
const TIEMPO_JEFE_MS := 12000


# ------------------------------------------------------------------
# Pesos de evaluacion
# ------------------------------------------------------------------

static func _pesos_base() -> Dictionary:
	# Valores en centipeones. Ficha = 100. El rey VOLADOR vale 280
	# (mucho mas que el 180 ingles: controla diagonales enteras,
	# captura desde lejos y elige su aterrizaje). El rey CORTO
	# italiano vale 170, cerca del ingles. Ver mecanicas.md §3.5.1.
	return {
		"ficha": 100,
		"rey_volador": 280,
		"rey_corto": 170,
		"movilidad": 3,
		"centro": 6,
		"ultima_fila": 5,
		"fugitiva": 10,
		"fugitiva_avance": 5,
		"rey_atrapado": 25,
		"avance": 2,
		"protegido": 0,
		"aislado": 0,
		"simplificar": 0,
		"tempo": 0,
		"bonus_trampa": false,
		"bonus_amenaza": false,
		"bonus_simplificar": false,
		"bonus_muralla": false,
		"extension_forzada": false,
	}


static func _pesos_para(estilo: String) -> Dictionary:
	var pesos: Dictionary = _pesos_base()
	match estilo:
		"bookkeeper", "old_faithful":
			pesos["centro"] = 18
			pesos["ultima_fila"] = 10
			pesos["movilidad"] = 6
		"gambler":
			pesos["ficha"] = 70
			pesos["rey_volador"] = 196
			pesos["rey_corto"] = 119
			pesos["fugitiva"] = 30
			pesos["fugitiva_avance"] = 15
			pesos["bonus_amenaza"] = true
		"trapper":
			pesos["centro"] = 8
			pesos["movilidad"] = 4
			pesos["bonus_trampa"] = true
		"closer":
			pesos["rey_volador"] = 364
			pesos["rey_corto"] = 221
			pesos["fugitiva"] = 15
			pesos["tempo"] = 3
			pesos["simplificar"] = 3
			pesos["bonus_simplificar"] = true
		"shot_caller":
			pesos["ficha"] = 85
			pesos["rey_volador"] = 238
			pesos["rey_corto"] = 145
			pesos["fugitiva"] = 30
			pesos["fugitiva_avance"] = 15
			pesos["bonus_amenaza"] = true
			pesos["bonus_trampa"] = true
			pesos["extension_forzada"] = true
		"dyke":
			pesos["centro"] = 12
			pesos["ultima_fila"] = 12
			pesos["movilidad"] = 5
			pesos["protegido"] = 8
			pesos["aislado"] = 6
			pesos["bonus_muralla"] = true
		"kingmaker":
			pesos["rey_volador"] = 392
			pesos["rey_corto"] = 238
			pesos["fugitiva"] = 30
			pesos["fugitiva_avance"] = 15
			pesos["tempo"] = 4
			pesos["simplificar"] = 4
			pesos["bonus_simplificar"] = true
		"ballot_master":
			pesos["centro"] = 12
			pesos["ultima_fila"] = 8
			pesos["movilidad"] = 5
	return pesos


static func estilos_entrenador() -> Array:
	return ["bookkeeper", "gambler", "trapper", "closer"]


static func estilos_jefe() -> Array:
	return ["old_faithful", "shot_caller", "dyke", "kingmaker", "ballot_master"]


static func profundidad_entrenador(estilo: String) -> int:
	# Profundidad 5-7 segun el puesto del entrenador (decision 6).
	match estilo:
		"bookkeeper":
			return 5
		"gambler":
			return 6
		"trapper":
			return 6
		"closer":
			return 7
	return 6


static func usa_libro(_estilo: String) -> bool:
	# Todos los estilos con nombre usan libro (el facil, que es
	# aleatorio, no pasa por aqui). El libro es el mismo para todos
	# en esta version; libros por estilo quedan como trabajo futuro.
	return true


static func usa_finales(estilo: String) -> bool:
	# Closer y todos los jefes consultan la base de finales exacta
	# en cuanto quedan <=6 piezas. Bookkeeper, Gambler y Trapper no.
	return estilo == "closer" or estilo in estilos_jefe()


# ------------------------------------------------------------------
# Entradas principales
# ------------------------------------------------------------------

static func jugada_aleatoria(estado: Dictionary) -> Dictionary:
	# Nivel Facil: jugada legal al azar (respetando las capturas
	# obligatorias, que ya las impone el motor).
	var legales: Array = Motor.jugadas_legales(estado)
	if legales.is_empty():
		return {}
	return legales[randi() % legales.size()]


static func mejor_jugada(estado: Dictionary, profundidad: int,
		estilo: String = "bookkeeper", limite_ms: int = TIEMPO_ENTRENADOR_MS) -> Dictionary:
	# Devuelve la mejor jugada legal para el bando al que le toca
	# mover, o {} si la partida termino o no hay jugada legal.
	if Motor.estado_partida(estado) != Motor.EN_CURSO:
		return {}
	var legales: Array = Motor.jugadas_legales(estado)
	if legales.is_empty():
		return {}
	# 1. Libro de aperturas (primeros movimientos).
	if usa_libro(estilo) and int(estado["jugadas"]) <= Libro.MAX_JUGADAS_LIBRO:
		var de_libro: Dictionary = Libro.jugada_libro(estado)
		if not de_libro.is_empty():
			return de_libro
	# 2. Base de finales exacta (<=6 piezas).
	if usa_finales(estilo) and Finales.es_final(estado):
		var fin: Dictionary = Finales.resolver(estado)
		if String(fin["resultado"]) != "desconocido" and not (fin["jugada"] as Dictionary).is_empty():
			return fin["jugada"]
	# 3. Busqueda alfa-beta con profundizacion iterativa.
	var pesos: Dictionary = _pesos_para(estilo)
	var ctx := {
		"tabla": {},
		"nodos": 0,
		"inicio_ms": Time.get_ticks_msec(),
		"limite_ms": limite_ms,
		"agotado": false,
		"pesos": pesos,
		# Repeticion por ruta: cuantas veces se ha visto cada
		# posicion en la partida real + en la ruta de busqueda.
		# Se siembra con el historial real y se incrementa /
		# decrementa al bajar / subir en el arbol.
		"ruta": (estado["historial"] as Dictionary).duplicate(),
	}
	var ordenadas: Array = _ordenar_jugadas(estado, legales, {})
	var mejor: Dictionary = ordenadas[0]
	for prof in range(1, profundidad + 1):
		var res: Dictionary = _buscar_raiz(estado, ordenadas, prof, ctx)
		if bool(ctx["agotado"]):
			break
		if res.is_empty():
			break
		mejor = res["jugada"]
		ordenadas = res["ordenadas"]
	return mejor


static func mejor_jugada_entrenador(estado: Dictionary, estilo: String,
		profundidad: int = -1) -> Dictionary:
	# Entrenador: su estilo con su profundidad (5-7). Si se pasa
	# profundidad, manda la pasada (la dificultad base sube de
	# tierra en tierra: el llamador puede pasar 5, 6 o 7).
	if profundidad < 0:
		profundidad = profundidad_entrenador(estilo)
	return mejor_jugada(estado, profundidad, estilo, TIEMPO_ENTRENADOR_MS)


static func mejor_jugada_jefe(estado: Dictionary, estilo_jefe: String) -> Dictionary:
	# Jefe: profundidad 10 + libro + finales, con su estilo.
	return mejor_jugada(estado, PROFUNDIDAD_JEFE, estilo_jefe, TIEMPO_JEFE_MS)


static func jugada_rival(estado: Dictionary, nivel: String, estilo: String) -> Dictionary:
	# Puerta unica recomendada para main.gd:
	#   nivel "facil" -> jugada legal al azar.
	#   nivel "entrenador" -> estilo con profundidad 5-7.
	#   nivel "jefe" -> estilo de jefe a profundidad 10.
	match nivel:
		"facil":
			return jugada_aleatoria(estado)
		"jefe":
			return mejor_jugada_jefe(estado, estilo)
		_:
			return mejor_jugada_entrenador(estado, estilo)


static func jugada_libro(estado: Dictionary) -> Dictionary:
	# Acceso directo al libro (para depurar o para la UI).
	return Libro.jugada_libro(estado)


static func sorteo_ballot(id_variante: String) -> Dictionary:
	# Sorteo de 3 jugadas para el Sumo Sacerdote Solrac: devuelve
	# {"estado": estado tras el sorteo, "jugadas": [j1, j2, j3]}.
	return Libro.sorteo_tres_jugadas(id_variante)


# ------------------------------------------------------------------
# Busqueda
# ------------------------------------------------------------------

static func _clave_posicion(estado: Dictionary) -> String:
	# Igual que la clave del motor (tablero + turno): es la que
	# usa el historial para la triple repeticion.
	return str(estado["tablero"]) + "|" + str(estado["turno"])


static func _total_piezas(estado: Dictionary) -> int:
	return Motor.contar_piezas(estado, Motor.BLANCAS) + Motor.contar_piezas(estado, Motor.NEGRAS)


static func _hubo_avance(estado: Dictionary, jugada: Dictionary) -> bool:
	# Replica de la logica del motor (_hubo_avance_ficha): true si
	# alguna ficha se movio hacia su fila de coronacion en algun
	# paso de la jugada. Los reyes no avanzan nunca. Se copia aqui
	# para no depender de una funcion privada del motor.
	if bool(jugada["pieza_rey"]):
		return false
	var turno: int = int(estado["turno"])
	var avance: int = Motor.direccion_avance(turno)
	var previo: Vector2i = jugada["desde"]
	var era_rey := false
	for aterrizaje in jugada["ruta"]:
		if not era_rey and (int(aterrizaje.x) - int(previo.x)) == avance:
			return true
		if int(aterrizaje.x) == Motor.fila_coronacion(turno, int(estado["reglas"]["tamano"])):
			era_rey = true
		previo = aterrizaje
	return false


static func _aplicar_rapido(estado: Dictionary, jugada: Dictionary) -> Dictionary:
	# Aplica una jugada SIN revalidarla (la jugada viene de
	# jugadas_legales, ya es legal). Motor.aplicar_jugada() vuelve
	# a generar todas las jugadas legales para validar, lo que
	# multiplica el coste de cada nodo por ~8; en busqueda eso es
	# lo que mas pesa (medido: ~3.200 nodos/s con aplicar_jugada
	# frente a ~20.000 nodos/s con esta version). El estado
	# resultante es equivalente al del motor salvo en dos campos
	# que la busqueda no necesita: "historial" (la repeticion se
	# lleva en ctx["ruta"]) y "ultima_jugada". La jugada que se
	# devuelve al juego se aplica luego con Motor.aplicar_jugada
	# sobre el estado real, como siempre.
	var reglas: Dictionary = estado["reglas"]
	var n: int = int(reglas["tamano"])
	var tablero: Array = (estado["tablero"] as Array).duplicate()
	var turno: int = int(estado["turno"])
	var desde: Vector2i = jugada["desde"]
	var hasta: Vector2i = jugada["hasta"]
	var pieza: int = int(tablero[int(desde.x) * n + int(desde.y)])
	for cap in jugada["capturadas"]:
		tablero[int(cap.x) * n + int(cap.y)] = Motor.VACIA
	tablero[int(desde.x) * n + int(desde.y)] = Motor.VACIA
	if bool(jugada["corona"]):
		pieza = Motor.REY_BLANCO if turno == Motor.BLANCAS else Motor.REY_NEGRO
	tablero[int(hasta.x) * n + int(hasta.y)] = pieza
	var hubo_captura: bool = not (jugada["capturadas"] as Array).is_empty()
	var sin: int = 0 if (hubo_captura or _hubo_avance(estado, jugada)) else int(estado["sin_captura_ni_avance"]) + 1
	return {
		"reglas": reglas,
		"tablero": tablero,
		"turno": 1 - turno,
		"sin_captura_ni_avance": sin,
		"historial": {},
		"jugadas": int(estado["jugadas"]) + 1,
	}


static func _ordenar_jugadas(estado: Dictionary, jugadas: Array,
		mejor_previa: Dictionary) -> Array:
	# Capturas grandes primero, luego coronaciones, luego avance.
	# La mejor jugada de la busqueda anterior va la primera.
	var puntos := {}
	var n: int = int(estado["reglas"]["tamano"])
	var turno: int = int(estado["turno"])
	for i in range(jugadas.size()):
		var j: Dictionary = jugadas[i]
		var p := 0
		if not mejor_previa.is_empty() and j["desde"] == mejor_previa["desde"] and j["hasta"] == mejor_previa["hasta"] and j["ruta"] == mejor_previa["ruta"]:
			p += 100000
		p += (j["capturadas"] as Array).size() * 1000
		p += int(j["reyes_capturados"]) * 200
		if bool(j["corona"]):
			p += 500
		if bool(j["pieza_rey"]):
			p += 10
		var fila_destino: int = int((j["hasta"] as Vector2i).x)
		if turno == Motor.BLANCAS:
			p += n - 1 - fila_destino
		else:
			p += fila_destino
		puntos[i] = p
	var indices: Array = []
	for i in range(jugadas.size()):
		indices.append(i)
	indices.sort_custom(func(a: int, b: int) -> bool: return int(puntos[a]) > int(puntos[b]))
	var salida: Array = []
	for i in indices:
		salida.append(jugadas[i])
	return salida


static func _buscar_raiz(estado: Dictionary, jugadas_ordenadas: Array,
		profundidad: int, ctx: Dictionary) -> Dictionary:
	var alfa := -MATE
	var beta := MATE
	var mejor_jugada := {}
	var mejor_puntos := -MATE - 1
	var puntuaciones := {}
	var ruta: Dictionary = ctx["ruta"]
	for i in range(jugadas_ordenadas.size()):
		var jugada: Dictionary = jugadas_ordenadas[i]
		var hijo: Dictionary = _aplicar_rapido(estado, jugada)
		var clave_hijo: String = _clave_posicion(hijo)
		ruta[clave_hijo] = int(ruta.get(clave_hijo, 0)) + 1
		var valor: int = -_buscar(hijo, profundidad - 1, -beta, -alfa,
			LIMITE_QUIESCENCIA, 1, ctx)
		ruta[clave_hijo] = int(ruta[clave_hijo]) - 1
		if bool(ctx["agotado"]):
			return {}
		valor += _bonus_estilo_raiz(estado, jugada, hijo, ctx)
		puntuaciones[i] = valor
		if valor > mejor_puntos:
			mejor_puntos = valor
			mejor_jugada = jugada
		if valor > alfa:
			alfa = valor
	if mejor_jugada.is_empty():
		return {}
	var indices: Array = []
	for i in range(jugadas_ordenadas.size()):
		indices.append(i)
	indices.sort_custom(func(a: int, b: int) -> bool: return int(puntuaciones.get(a, -MATE)) > int(puntuaciones.get(b, -MATE)))
	var ordenadas: Array = []
	for i in indices:
		ordenadas.append(jugadas_ordenadas[i])
	return {"jugada": mejor_jugada, "puntuacion": mejor_puntos, "ordenadas": ordenadas}


static func _buscar(estado: Dictionary, profundidad: int, alfa: int,
		beta: int, quiescencia: int, ply: int, ctx: Dictionary) -> int:
	# Negamax con poda alfa-beta. Puntuacion para el bando al que le
	# toca mover en este estado.
	ctx["nodos"] = int(ctx["nodos"]) + 1
	if int(ctx["nodos"]) % 512 == 0:
		if Time.get_ticks_msec() - int(ctx["inicio_ms"]) > int(ctx["limite_ms"]):
			ctx["agotado"] = true
			return 0
	if bool(ctx["agotado"]):
		return 0
	var turno: int = int(estado["turno"])
	if Motor.contar_piezas(estado, turno) == 0:
		return -MATE + ply
	if Motor.contar_piezas(estado, 1 - turno) == 0:
		return MATE - ply
	# Tablas por triple repeticion (ruta real + ruta de busqueda)
	# o por 40 jugadas sin captura ni avance.
	var clave: String = _clave_posicion(estado)
	if int((ctx["ruta"] as Dictionary).get(clave, 0)) >= 3:
		return 0
	if int(estado["sin_captura_ni_avance"]) >= Motor.LIMITE_TABLAS_PLIES:
		return 0
	var legales: Array = Motor.jugadas_legales(estado)
	if legales.is_empty():
		return -MATE + ply
	var hay_captura: bool = not (legales[0]["capturadas"] as Array).is_empty()
	if profundidad <= 0:
		if not hay_captura or quiescencia <= 0:
			# Posicion tranquila: evaluar. Si hay captura forzada
			# y queda quiescencia, se sigue buscando (nunca se para
			# en mitad de una cadena de capturas).
			return _evaluar(estado, ctx["pesos"])
		quiescencia -= 1
	elif bool((ctx["pesos"] as Dictionary).get("extension_forzada", false)) and legales.size() == 1 and profundidad <= 2 and ply <= 16:
		# Shot-Caller: extender las lineas forzadas (una sola
		# jugada legal). El tope de ply evita extender sin fin.
		profundidad += 1
	# Tabla de transposicion: solo se reutiliza la mejor jugada
	# para ORDENAR, nunca la puntuacion como corte. Asi no se
	# arrastra el error de ignorar el historial de repeticion en
	# la clave (la repeticion se detecta al entrar en el nodo).
	var tabla: Dictionary = ctx["tabla"]
	var clave_tt: String = clave + "|" + str(estado["reglas"]["id"]) + "|" + str(estado["sin_captura_ni_avance"])
	var entrada: Dictionary = tabla.get(clave_tt, {})
	var mejor_previa: Dictionary = entrada.get("mejor", {})
	var ordenadas: Array = _ordenar_jugadas(estado, legales, mejor_previa)
	var mejor := -MATE
	var mejor_jugada: Dictionary = ordenadas[0]
	var alfa_local: int = alfa
	var ruta: Dictionary = ctx["ruta"]
	for jugada in ordenadas:
		var hijo: Dictionary = _aplicar_rapido(estado, jugada)
		var clave_hijo: String = _clave_posicion(hijo)
		ruta[clave_hijo] = int(ruta.get(clave_hijo, 0)) + 1
		var valor: int = -_buscar(hijo, profundidad - 1, -beta, -alfa_local,
			quiescencia, ply + 1, ctx)
		ruta[clave_hijo] = int(ruta[clave_hijo]) - 1
		if bool(ctx["agotado"]):
			return 0
		if valor > mejor:
			mejor = valor
			mejor_jugada = jugada
		if valor > alfa_local:
			alfa_local = valor
		if alfa_local >= beta:
			break
	if tabla.size() > 30000:
		tabla.clear()
	tabla[clave_tt] = {"mejor": mejor_jugada, "profundidad": profundidad}
	return mejor


# ------------------------------------------------------------------
# Bonus de estilo en la raiz (con tope de 0,15 peones)
# ------------------------------------------------------------------

static func _bonus_estilo_raiz(estado: Dictionary, jugada: Dictionary,
		hijo: Dictionary, ctx: Dictionary) -> int:
	var pesos: Dictionary = ctx["pesos"]
	var turno: int = int(estado["turno"])
	var bonus := 0
	if bool(pesos.get("bonus_trampa", false)):
		var legales_hijo: Array = Motor.jugadas_legales(hijo)
		if legales_hijo.size() == 1:
			bonus += 10
		var todas_capturan := true
		for m in legales_hijo:
			if (m["capturadas"] as Array).is_empty():
				todas_capturan = false
		if todas_capturan and not legales_hijo.is_empty():
			bonus += 8
		# La casilla de aterrizaje permite un doble salto en el
		# turno siguiente.
		if _captura_desde(hijo, turno, jugada["hasta"]):
			bonus += 6
	if bool(pesos.get("bonus_amenaza", false)):
		# La jugada crea una amenaza de captura para el turno
		# siguiente.
		if _puede_capturar(hijo, turno):
			bonus += 8
		# Ofrecimiento: jugada tranquila que deja una captura al
		# rival (el Gambler ofrece piezas a proposito).
		if (jugada["capturadas"] as Array).is_empty():
			var legales_hijo: Array = Motor.jugadas_legales(hijo)
			if not legales_hijo.is_empty() and not (legales_hijo[0]["capturadas"] as Array).is_empty():
				bonus += 6
	if bool(pesos.get("bonus_simplificar", false)):
		if _total_piezas(hijo) < _total_piezas(estado):
			var diff: int = _diferencia_material(estado)
			var mias: int = diff if turno == Motor.BLANCAS else -diff
			if mias >= 100:
				bonus += 8
			elif mias <= -100:
				bonus -= 8
	if bool(pesos.get("bonus_muralla", false)):
		if _protegidos(hijo, turno) > _protegidos(estado, turno):
			bonus += 8
	return clampi(bonus, -BONUS_ESTILO_MAX, BONUS_ESTILO_MAX)


static func _puede_capturar(estado: Dictionary, jugador: int) -> bool:
	# True si el jugador tendria alguna captura en esta posicion
	# (se mira con el turno cambiado; las capturas son obligatorias,
	# asi que basta mirar la primera jugada legal).
	var copia: Dictionary = Motor.clonar_estado(estado)
	copia["turno"] = jugador
	var legales: Array = Motor.jugadas_legales(copia)
	if legales.is_empty():
		return false
	return not (legales[0]["capturadas"] as Array).is_empty()


static func _captura_desde(estado: Dictionary, jugador: int, casilla: Vector2i) -> bool:
	# True si el jugador tendria una captura que empiece en la
	# casilla dada (con el turno cambiado a el).
	var copia: Dictionary = Motor.clonar_estado(estado)
	copia["turno"] = jugador
	for jugada in Motor.jugadas_legales(copia):
		if jugada["desde"] == casilla and not (jugada["capturadas"] as Array).is_empty():
			return true
	return false


static func _diferencia_material(estado: Dictionary) -> int:
	# Blancas menos negras, en centipeones (ficha 100, rey segun
	# variante). Solo material, sin posicion.
	var reglas: Dictionary = estado["reglas"]
	var valor_rey: int = int(_pesos_base()["rey_volador"]) if bool(reglas["rey_volador"]) else int(_pesos_base()["rey_corto"])
	var diff := 0
	for pieza in estado["tablero"]:
		match int(pieza):
			Motor.FICHA_BLANCA:
				diff += 100
			Motor.REY_BLANCO:
				diff += valor_rey
			Motor.FICHA_NEGRA:
				diff -= 100
			Motor.REY_NEGRO:
				diff -= valor_rey
	return diff


static func _protegidos(estado: Dictionary, jugador: int) -> int:
	# Fichas del jugador con una pieza propia justo detras en la
	# misma diagonal (la muralla / dique).
	var reglas: Dictionary = estado["reglas"]
	var n: int = int(reglas["tamano"])
	var tablero: Array = estado["tablero"]
	var total := 0
	for fila in range(n):
		for columna in range(n):
			var pieza: int = int(tablero[fila * n + columna])
			if pieza == Motor.VACIA or Motor.jugador_de_pieza(pieza) != jugador:
				continue
			if Motor.es_rey_pieza(pieza):
				continue
			var avance: int = Motor.direccion_avance(jugador)
			for dc in [-1, 1]:
				var f2: int = fila - avance
				var c2: int = columna + dc
				if Motor.en_tablero(f2, c2, n):
					var detras: int = int(tablero[f2 * n + c2])
					if detras != Motor.VACIA and Motor.jugador_de_pieza(detras) == jugador:
						total += 1
						break
	return total


# ------------------------------------------------------------------
# Evaluacion (suma lineal estilo Chinook, pesos por variante)
# ------------------------------------------------------------------

static func evaluar(estado: Dictionary, estilo: String = "bookkeeper") -> int:
	# Puntuacion en centipeones para el bando al que le toca mover.
	return _evaluar(estado, _pesos_para(estilo))


static func _movilidad_pieza(tablero: Array, n: int, fila: int,
		columna: int, pieza: int, rey_volador: bool) -> int:
	# Casillas libres a las que la pieza podria moverse sin
	# capturar (aproximacion barata de la movilidad: no genera
	# jugadas, solo mira el tablero).
	var total := 0
	if Motor.es_rey_pieza(pieza):
		if rey_volador:
			for direccion in Motor.DIRECCIONES:
				var f: int = fila + int(direccion.x)
				var c: int = columna + int(direccion.y)
				var pasos := 0
				while pasos < 3 and Motor.en_tablero(f, c, n) and int(tablero[f * n + c]) == Motor.VACIA:
					total += 1
					pasos += 1
					f += int(direccion.x)
					c += int(direccion.y)
		else:
			for direccion in Motor.DIRECCIONES:
				var f: int = fila + int(direccion.x)
				var c: int = columna + int(direccion.y)
				if Motor.en_tablero(f, c, n) and int(tablero[f * n + c]) == Motor.VACIA:
					total += 1
	else:
		var jugador: int = Motor.jugador_de_pieza(pieza)
		var avance: int = Motor.direccion_avance(jugador)
		for dc in [-1, 1]:
			var f: int = fila + avance
			var c: int = columna + dc
			if Motor.en_tablero(f, c, n) and int(tablero[f * n + c]) == Motor.VACIA:
				total += 1
	return total


static func _fugitiva(tablero: Array, n: int, fila: int,
		columna: int, pieza: int) -> int:
	# Filas ya avanzadas si la ficha tiene una diagonal libre hasta
	# la fila de coronacion (ficha fugitiva / runaway checker).
	# Devuelve 0 si no hay diagonal libre.
	if Motor.es_rey_pieza(pieza):
		return 0
	var jugador: int = Motor.jugador_de_pieza(pieza)
	var avance: int = Motor.direccion_avance(jugador)
	var fila_corona: int = Motor.fila_coronacion(jugador, n)
	for dc in [-1, 1]:
		var f: int = fila + avance
		var c: int = columna + dc
		var libre := true
		while (f - fila_corona) * avance <= 0:
			if not Motor.en_tablero(f, c, n) or int(tablero[f * n + c]) != Motor.VACIA:
				libre = false
				break
			f += avance
			c += dc
		if libre:
			if jugador == Motor.BLANCAS:
				return (n - 1) - fila
			return fila
	return 0


static func _evaluar(estado: Dictionary, pesos: Dictionary) -> int:
	var reglas: Dictionary = estado["reglas"]
	var n: int = int(reglas["tamano"])
	var tablero: Array = estado["tablero"]
	var turno: int = int(estado["turno"])
	var rey_volador: bool = bool(reglas["rey_volador"])
	var valor_rey: int = int(pesos["rey_volador"]) if rey_volador else int(pesos["rey_corto"])
	var total_inicial: int = 2 * int(reglas["piezas_por_bando"])
	var total := 0
	# Acumuladores por bando (0 = blancas, 1 = negras).
	var valor_fichas := [0, 0]
	var valor_reyes := [0, 0]
	var num_fichas := [0, 0]
	var movilidad := [0, 0]
	var centro := [0, 0]
	var ultima := [0, 0]
	var fugitiva := [0, 0]
	var atrapados := [0, 0]
	var avance := [0, 0]
	var protegidos := [0, 0]
	var aislados := [0, 0]
	var fila_centro_1: int = n / 2 - 1
	var fila_centro_2: int = n / 2
	for fila in range(n):
		for columna in range(n):
			var pieza: int = int(tablero[fila * n + columna])
			if pieza == Motor.VACIA:
				continue
			total += 1
			var bando: int = Motor.jugador_de_pieza(pieza)
			var es_rey: bool = Motor.es_rey_pieza(pieza)
			if es_rey:
				valor_reyes[bando] += valor_rey
			else:
				valor_fichas[bando] += int(pesos["ficha"])
				num_fichas[bando] += 1
			var mov: int = _movilidad_pieza(tablero, n, fila, columna, pieza, rey_volador)
			movilidad[bando] += mov
			if es_rey and mov == 0:
				atrapados[bando] += 1
			# Centro: filas centrales, columnas 2..n-3 (casillas
			# oscuras: 14, 15, 18, 19 en 8x8).
			if (fila == fila_centro_1 or fila == fila_centro_2) and columna >= 2 and columna <= n - 3 and Motor.es_oscura(fila, columna):
				centro[bando] += 1
			if not es_rey:
				# Ultima fila propia (el puente).
				if (bando == Motor.BLANCAS and fila == n - 1) or (bando == Motor.NEGRAS and fila == 0):
					ultima[bando] += 1
				# Filas avanzadas desde la fila inicial.
				var filas_avanzadas: int = (n - 1 - fila) if bando == Motor.BLANCAS else fila
				avance[bando] += filas_avanzadas
				# Ficha fugitiva (diagonal libre a coronar).
				var fug: int = _fugitiva(tablero, n, fila, columna, pieza)
				if fug > 0:
					fugitiva[bando] += int(pesos["fugitiva"]) + int(pesos["fugitiva_avance"]) * fug
				# Protegida por una pieza propia justo detras.
				var avance_dir: int = Motor.direccion_avance(bando)
				var protegida := false
				for dc in [-1, 1]:
					var f2: int = fila - avance_dir
					var c2: int = columna + dc
					if Motor.en_tablero(f2, c2, n):
						var detras: int = int(tablero[f2 * n + c2])
						if detras != Motor.VACIA and Motor.jugador_de_pieza(detras) == bando:
							protegida = true
				if protegida:
					protegidos[bando] += 1
				elif filas_avanzadas > n / 2:
					aislados[bando] += 1
	# Fase por numero de piezas (como Chinook: 4 fases; aqui 3).
	var fraccion: float = float(total) / float(total_inicial)
	var mult_rey := 1.0
	var mult_centro := 1.0
	var mult_fugitiva := 1.0
	if fraccion < 0.4:
		mult_rey = 1.15
		mult_centro = 0.5
		mult_fugitiva = 1.5
	elif fraccion < 0.75:
		mult_rey = 1.05
	var puntos := [0.0, 0.0]
	for bando in [0, 1]:
		puntos[bando] = (float(valor_fichas[bando])
			+ float(valor_reyes[bando]) * mult_rey
			+ float(movilidad[bando]) * float(pesos["movilidad"])
			+ float(centro[bando]) * mult_centro * float(pesos["centro"])
			+ float(ultima[bando]) * float(pesos["ultima_fila"])
			+ float(fugitiva[bando]) * mult_fugitiva
			+ float(avance[bando]) * float(pesos["avance"])
			+ float(protegidos[bando]) * float(pesos["protegido"])
			- float(aislados[bando]) * float(pesos["aislado"])
			- float(atrapados[bando]) * float(pesos["rey_atrapado"]))
		# Tempo / oposicion: en finales solo de reyes, la movilidad
		# extra pesa mas (quien tiene que mover pierde terreno).
		if fraccion < 0.4 and num_fichas[0] == 0 and num_fichas[1] == 0:
			puntos[bando] += float(movilidad[bando]) * float(pesos["tempo"])
	# Simplificacion (Closer / Kingmaker): si voy por delante en
	# material, quitar piezas me acerca al final ganado; si voy por
	# detras, cambiar es malo.
	var diff_material: int = (valor_fichas[0] + valor_reyes[0]) - (valor_fichas[1] + valor_reyes[1])
	if int(pesos["simplificar"]) > 0:
		if diff_material >= 100:
			puntos[0] += float(total_inicial - total) * float(pesos["simplificar"])
		elif diff_material <= -100:
			puntos[1] += float(total_inicial - total) * float(pesos["simplificar"])
	var valor: float = puntos[turno] - puntos[1 - turno]
	return int(valor)
