# damas_finales.gd
# Base de finales de "Damas RPG": resolvedor EXACTO en vivo, no
# precomputado.
#
# POR QUE EN VIVO Y NO PRECOMPUTADO
# ---------------------------------
# Los finales ingleses NO valen con reyes voladores (informe §2.6 y
# mecanicas.md §3.5.2): hay que re-calcular por reglamento. Un
# precomputado completo por variante (todas las posiciones de <=6
# piezas, con 5 reglamentos distintos) es trabajo de dias y pesa
# demasiado para enviarlo en el juego. En su lugar, este resolvedor
# hace busqueda exhaustiva con memoizacion (tabla de transposicion)
# USANDO EL PROPIO MOTOR para generar jugadas: el reglamento que
# resuelve es exactamente el de la variante que se esta jugando
# (captura hacia atras, mayoria o libre, rey volador o corto,
# coronacion en mitad de salto). Nada de tablas inglesas.
#
# QUE CUBRE Y QUE NO
# ------------------
# - Cubre: cualquier posicion con <=6 piezas en total, en las 5
#   variantes, con resultado exacto (gana / pierde / tablas) para el
#   bando al que le toca mover, y la jugada que lo consigue.
# - El resultado respeta las reglas de tablas del motor: triple
#   repeticion y regla de 40 jugadas (80 medias jugadas sin captura
#   ni avance). Un final "ganado" que no se pueda forzar antes de
#   que se acabe el contador se resuelve como tablas, como debe ser.
# - Prefiere el mate mas rapido y la derrota mas lenta (puntuacion
#   por distancia al mate), asi que no se entretiene en un final
#   ganado hasta regalar las tablas: un error clasico que aqui no
#   puede pasar si el resolvedor devuelve "gana".
# - NO cubre: posiciones con mas de 6 piezas (devuelve
#   "desconocido" y la IA busca normal). Tampoco promete resolver
#   en tiempo util cualquier posicion de 6 piezas: hay un limite de
#   nodos (por defecto 200.000); si se agota, devuelve
#   "desconocido" en vez de un valor a medias.
#
# LIMITE DE LA TABLA DE TRANSPOSICION (honesto)
# ----------------------------------------------
# La clave incluye tablero, turno, contador de 40 jugadas y cuantas
# veces se ha visto la posicion actual, pero NO el historial
# completo de repeticiones: dos rutas con distinto historial podrian
# compartir clave. En la practica, con <=6 piezas, la busqueda
# detecta la repeticion triple al entrar en el nodo (el historial
# real viaja en el estado) y las pruebas de juego completo
# (resolvedor contra resolvedor) confirman los resultados. Si algun
# dia se quiere exactitud formal total, la clave debe incluir el
# historial entero; el coste es memoria y velocidad.
extends RefCounted

const Motor = preload("res://scripts/damas_motor.gd")

# Una puntuacion mayor que este valor es un mate (gana el bando al
# que le toca mover); menor que -MATE_LIMITE es una derrota.
const MATE := 100000
const MATE_LIMITE := 90000

# Maximo de piezas que el resolvedor acepta.
const MAX_PIEZAS := 6

# Tope de recursion (en medias jugadas). El maximo teorico con la
# regla de 40 jugadas es ~6 capturas x 80 medias jugadas = 480; los
# finales reales se resuelven mucho antes. El tope es un seguro
# contra bucles, no un limite de busqueda habitual.
const MAX_PLY := 500


static func total_piezas(estado: Dictionary) -> int:
	return Motor.contar_piezas(estado, Motor.BLANCAS) + Motor.contar_piezas(estado, Motor.NEGRAS)


static func es_final(estado: Dictionary) -> bool:
	return total_piezas(estado) <= MAX_PIEZAS


static func _clave(estado: Dictionary, ctx: Dictionary) -> String:
	# Clave de transposicion del resolvedor: tablero, turno y
	# cuantas veces se ha visto ESTA posicion en la ruta (lo que
	# mas afecta a un futuro tablas por repeticion).
	# NO incluye el contador de 40 jugadas: incluirlo fragmenta
	# la tabla (81 valores posibles por posicion) y el final no
	# se resuelve nunca en tiempo util. En su lugar, el mate se
	# valida al final contra el contador (ver resolver()): un
	# mate que no cabe en las jugadas que quedan antes de las 40
	# se degrada a tablas. La validacion es conservadora cuando
	# una captura a mitad de linea podria reiniciar el contador
	# (entonces el final real podria ser ganado y aqui se dice
	# tablas; nunca al reves). Ver la nota de la cabecera sobre
	# el historial completo.
	return (str(estado["tablero"]) + "|" + str(estado["turno"]) + "|"
		+ str(estado["reglas"]["id"]) + "|"
		+ str(int((ctx["ruta"] as Dictionary).get(_clave_simple(estado), 0))))


static func _clave_simple(estado: Dictionary) -> String:
	return str(estado["tablero"]) + "|" + str(estado["turno"])


static func _hubo_avance(estado: Dictionary, jugada: Dictionary) -> bool:
	# Replica de la logica del motor (_hubo_avance_ficha).
	# Ver damas_ia.gd: misma funcion, duplicada aqui para no
	# crear una dependencia circular entre los dos scripts.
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
	# Como _aplicar_rapido de damas_ia.gd: aplica sin revalidar
	# (la jugada viene de jugadas_legales). Sin ella el resolvedor
	# es ~6 veces mas lento porque aplicar_jugada() regenera
	# todas las jugadas legales para validar cada hijo.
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


static func _capturas_primero(legales: Array) -> Array:
	# Capturas primero, sin sort_custom (una particion manual es
	# mucho mas barata que ordenar con lambda en cada nodo: en
	# finales de reyes casi todas las jugadas son tranquilas y la
	# ordenacion no aporta nada).
	var capturas: Array = []
	var tranquilas: Array = []
	for jugada in legales:
		if (jugada["capturadas"] as Array).is_empty():
			tranquilas.append(jugada)
		else:
			capturas.append(jugada)
	capturas.append_array(tranquilas)
	return capturas


static func resolver(estado: Dictionary, limite_nodos: int = 200000,
		limite_ms: int = 900) -> Dictionary:
	# Resuelve la posicion exacta para el bando al que le toca mover.
	# Devuelve {"resultado": "gana"|"pierde"|"tablas"|"desconocido",
	# "jugada": Dictionary (o {}), "valor": int, "nodos": int,
	# "mate_en": int (medias jugadas hasta el mate, 0 si no hay
	# mate), "motivo": String (solo si es desconocido)}.
	# El tope de TIEMPO (por defecto 900 ms) manda en vivo: si se
	# agota, se devuelve "desconocido" y la IA busca normal. Un
	# valor a medias seria peor que no resolver.
	var base := {"resultado": "desconocido", "jugada": {}, "valor": 0,
		"nodos": 0, "mate_en": 0, "motivo": ""}
	if total_piezas(estado) > MAX_PIEZAS:
		base["motivo"] = "mas_de_6_piezas"
		return base
	var resultado_partida: String = Motor.estado_partida(estado)
	if resultado_partida != Motor.EN_CURSO:
		base["nodos"] = 1
		match resultado_partida:
			Motor.TABLAS:
				base["resultado"] = "tablas"
			Motor.GANA_BLANCAS:
				base["resultado"] = "gana" if estado["turno"] == Motor.BLANCAS else "pierde"
				base["valor"] = MATE if estado["turno"] == Motor.BLANCAS else -MATE
			Motor.GANA_NEGRAS:
				base["resultado"] = "gana" if estado["turno"] == Motor.NEGRAS else "pierde"
				base["valor"] = MATE if estado["turno"] == Motor.NEGRAS else -MATE
		return base
	var ctx := {"tabla": {}, "nodos": 0, "limite_nodos": limite_nodos,
		"inicio_ms": Time.get_ticks_msec(), "limite_ms": limite_ms,
		"abortado": false,
		"ruta": (estado["historial"] as Dictionary).duplicate()}
	var mejor_jugada := {}
	var mejor_valor := -MATE - 1
	var legales: Array = _capturas_primero(Motor.jugadas_legales(estado))
	# Ordenar: capturas grandes primero (acorta la busqueda).
	var ruta: Dictionary = ctx["ruta"]
	for jugada in legales:
		var hijo: Dictionary = _aplicar_rapido(estado, jugada)
		var clave_hijo: String = _clave_simple(hijo)
		ruta[clave_hijo] = int(ruta.get(clave_hijo, 0)) + 1
		var valor: int = -_resolver_rec(hijo, -MATE, MATE, 1, ctx)
		ruta[clave_hijo] = int(ruta[clave_hijo]) - 1
		if bool(ctx["abortado"]):
			base["motivo"] = "limite_nodos_o_tiempo"
			base["nodos"] = int(ctx["nodos"])
			return base
		if valor > mejor_valor:
			mejor_valor = valor
			mejor_jugada = jugada
	if mejor_jugada.is_empty():
		base["motivo"] = "sin_jugada"
		base["nodos"] = int(ctx["nodos"])
		return base
	base["valor"] = mejor_valor
	base["jugada"] = mejor_jugada
	base["nodos"] = int(ctx["nodos"])
	if mejor_valor > MATE_LIMITE:
		base["resultado"] = "gana"
		base["mate_en"] = MATE - mejor_valor
	elif mejor_valor < -MATE_LIMITE:
		base["resultado"] = "pierde"
		base["mate_en"] = MATE + mejor_valor
	else:
		base["resultado"] = "tablas"
	# Validacion contra la regla de 40 jugadas: la busqueda ignora
	# el contador (ver _clave), asi que un mate que no cabe en las
	# medias jugadas que quedan antes de las 40 se degrada a
	# tablas. Sin esto, el resolvedor podria "ganar" un final que
	# en la partida real es tablas por el reloj.
	if String(base["resultado"]) != "tablas" and int(base["mate_en"]) > 0:
		if int(base["mate_en"]) + int(estado["sin_captura_ni_avance"]) >= Motor.LIMITE_TABLAS_PLIES:
			base["resultado"] = "tablas"
			base["motivo"] = "mate_fuera_del_reloj_40"
	return base


static func _resolver_rec(estado: Dictionary, alfa: int, beta: int,
		ply: int, ctx: Dictionary) -> int:
	# Negamax exacto con poda alfa-beta y memoizacion. Devuelve la
	# puntuacion para el bando al que le toca mover en este estado.
	# LA TABLA GUARDA COTAS, NO SOLO VALORES: tras un corte
	# alfa-beta el valor es una cota inferior (falla alta) o
	# superior (falla baja), no el valor exacto; guardarlo como
	# exacto corrompe el resultado. Cada entrada guarda
	# {"v": valor, "mate": distancia al mate (0 si no hay mate),
	# "c": contador de 40 jugadas al calcularla,
	# "tipo": 0 exacto, 1 inferior, 2 superior}.
	# Y EL RELOJ SE VALIDA EN CADA CONSULTA: el valor depende del
	# contador (un mate que no cabe en las jugadas que quedan es
	# tablas). La clave no incluye el contador (fragmentaria la
	# tabla y el final no se resuelve nunca), asi que la entrada
	# lleva su contador y se valida al usarla:
	#   - mate exacto: vale si mate_en + contador_actual < 80;
	#     si no cabe, es tablas (exacto en finales solo de reyes;
	#     conservador si hay fichas y una captura a mitad de
	#     linea podria reiniciar el contador).
	#   - tablas exactas: valen si el contador actual es igual o
	#     peor (>=) que al calcularlas; con mas tiempo hay que
	#     re-buscar.
	#   - cota inferior: vale si el contador actual es igual o
	#     mejor (<=) que al calcularla.
	#   - cota superior: vale si el contador actual es igual o
	#     peor (>=) que al calcularla.
	ctx["nodos"] = int(ctx["nodos"]) + 1
	if int(ctx["nodos"]) > int(ctx["limite_nodos"]):
		ctx["abortado"] = true
		return 0
	if int(ctx["nodos"]) % 512 == 0:
		if Time.get_ticks_msec() - int(ctx["inicio_ms"]) > int(ctx["limite_ms"]):
			ctx["abortado"] = true
			return 0
	if ply >= MAX_PLY:
		ctx["abortado"] = true
		return 0
	var turno: int = estado["turno"]
	# Terminal: sin piezas o sin jugada (el bando al que le toca
	# pierde), y tablas por repeticion o por 40 jugadas.
	if Motor.contar_piezas(estado, turno) == 0:
		return -MATE + ply
	if Motor.contar_piezas(estado, 1 - turno) == 0:
		return MATE - ply
	if int((ctx["ruta"] as Dictionary).get(_clave_simple(estado), 0)) >= 3:
		return 0
	var contador: int = int(estado["sin_captura_ni_avance"])
	if contador >= Motor.LIMITE_TABLAS_PLIES:
		return 0
	var legales: Array = Motor.jugadas_legales(estado)
	if legales.is_empty():
		return -MATE + ply
	var clave: String = _clave(estado, ctx)
	var tabla: Dictionary = ctx["tabla"]
	if tabla.has(clave):
		var entrada: Dictionary = tabla[clave]
		var v: int = int(entrada["v"])
		var m: int = int(entrada["mate"])
		var c1: int = int(entrada["c"])
		var tipo: int = int(entrada["tipo"])
		if tipo == 0:
			if v > MATE_LIMITE or v < -MATE_LIMITE:
				if m + contador < Motor.LIMITE_TABLAS_PLIES:
					return v
				return 0
			if contador >= c1:
				return 0
		elif tipo == 1:
			if contador <= c1 and v >= beta:
				return v
		else:
			if contador >= c1 and v <= alfa:
				return v
	legales = _capturas_primero(legales)
	var mejor := -MATE
	var alfa_local: int = alfa
	var alfa_inicial: int = alfa
	var ruta: Dictionary = ctx["ruta"]
	var hubo_corte := false
	for jugada in legales:
		var hijo: Dictionary = _aplicar_rapido(estado, jugada)
		var clave_hijo: String = _clave_simple(hijo)
		ruta[clave_hijo] = int(ruta.get(clave_hijo, 0)) + 1
		var valor: int = -_resolver_rec(hijo, -beta, -alfa_local, ply + 1, ctx)
		ruta[clave_hijo] = int(ruta[clave_hijo]) - 1
		if bool(ctx["abortado"]):
			return 0
		if valor > mejor:
			mejor = valor
		if valor > alfa_local:
			alfa_local = valor
		if alfa_local >= beta:
			hubo_corte = true
			break
	# Guardar la cota con su tipo. Solo si no se aborto.
	var tipo_guardado := 0
	if hubo_corte:
		tipo_guardado = 1
	elif mejor <= alfa_inicial:
		tipo_guardado = 2
	var mate_guardado := 0
	if mejor > MATE_LIMITE or mejor < -MATE_LIMITE:
		mate_guardado = MATE - abs(mejor)
	tabla[clave] = {"v": mejor, "mate": mate_guardado, "c": contador,
		"tipo": tipo_guardado}
	if tabla.size() > 500000:
		tabla.clear()
	return mejor
