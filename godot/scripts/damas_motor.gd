# damas_motor.gd
# Motor de damas por reglamento para "Damas RPG".
# Un solo motor con interruptores por variante (ver damas_reglas.gd).
# Sin class_name: se carga con preload() por ruta.
#
# CONVENCION DEL TABLERO
# ----------------------
# - El tablero es un Array plano de N*N enteros (N = tamano, 8 o 10).
#   indice = fila * N + columna.
# - Fila 0 = fila superior (el fondo de las NEGRAS). Fila N-1 = fila
#   inferior (el fondo de las BLANCAS). Las blancas avanzan hacia la
#   fila 0 (fila decreciente) y las negras hacia la fila N-1.
# - Solo se usan las casillas oscuras: (fila + columna) impar. Con esta
#   convencion, la fila 0 tiene sus piezas negras en las columnas
#   1, 3, 5, 7 (8x8), que corresponden a las casillas numeradas 1-4
#   del sistema clasico 1-32; la fila 7 tiene las blancas en las
#   columnas 0, 2, 4, 6 (casillas 29-32).
# - Valores de pieza: 0 vacia, 1 ficha blanca, 2 rey blanco,
#   3 ficha negra, 4 rey negro.
#
# ESTADO DE PARTIDA
# -----------------
# Un Dictionary con: "reglas" (dict de la variante), "tablero" (Array),
# "turno" (BLANCAS/NEGRAS), "sin_captura_ni_avance" (medias jugadas
# desde la ultima captura o avance de ficha), "historial" (dict
# clave_de_posicion -> veces vista), "jugadas" (medias jugadas totales).
# El estado es un valor: aplicar_jugada() devuelve un estado NUEVO sin
# tocar el original (asi la IA futura puede explorar sin copiar a mano).
#
# JUGADA
# ------
# Un Dictionary con: "desde" (Vector2i fila/col de salida),
# "hasta" (Vector2i fila/col final), "ruta" (Array de Vector2i con
# cada casilla de aterrizaje del multi-salto, en orden),
# "capturadas" (Array de Vector2i con las piezas comidas, en orden),
# "corona" (bool: la pieza termina coronada),
# "pieza_rey" (bool: la pieza ya era rey al empezar la jugada),
# "reyes_capturados" (int: cuantos de los comidos eran reyes).
# Una jugada es siempre una cadena COMPLETA: si desde una casilla de
# aterrizaje quedaba otra captura posible, la cadena continua; pararse
# antes es jugada ilegal en las 5 variantes.
#
# REGLAS DE TABLAS
# ----------------
# - Triple repeticion: la misma posicion (tablero + turno) aparece
#   3 veces.
# - Regla de 40 jugadas: 40 jugadas por bando (80 medias jugadas) sin
#   captura ni avance de ficha. "Avance" = una ficha que se mueve
#   hacia su fila de coronacion; un movimiento de rey nunca reinicia
#   el contador. NOTA: se adopta la cuenta por bando (80 medias
#   jugadas), como la regla de 50 movimientos del ajedrez; queda como
#   decision pendiente de confirmar por Carlos si prefiere 40 medias
#   jugadas en total.
extends RefCounted

const Reglas = preload("res://scripts/damas_reglas.gd")

# Piezas.
const VACIA := 0
const FICHA_BLANCA := 1
const REY_BLANCO := 2
const FICHA_NEGRA := 3
const REY_NEGRO := 4

# Jugadores.
const BLANCAS := 0
const NEGRAS := 1

# Estados de partida.
const EN_CURSO := "en_curso"
const GANA_BLANCAS := "gana_blancas"
const GANA_NEGRAS := "gana_negras"
const TABLAS := "tablas"

# Medias jugadas sin captura ni avance que dan tablas (40 jugadas
# por bando, ver nota en la cabecera).
const LIMITE_TABLAS_PLIES := 80

# Direcciones diagonales (fila, columna).
const DIR_ARR_IZQ := Vector2i(-1, -1)
const DIR_ARR_DER := Vector2i(-1, 1)
const DIR_ABA_IZQ := Vector2i(1, -1)
const DIR_ABA_DER := Vector2i(1, 1)
const DIRECCIONES := [DIR_ARR_IZQ, DIR_ARR_DER, DIR_ABA_IZQ, DIR_ABA_DER]


# ------------------------------------------------------------------
# Utilidades de tablero
# ------------------------------------------------------------------

static func indice(fila: int, columna: int, n: int) -> int:
	return fila * n + columna


static func en_tablero(fila: int, columna: int, n: int) -> bool:
	return fila >= 0 and fila < n and columna >= 0 and columna < n


static func es_oscura(fila: int, columna: int) -> bool:
	return (fila + columna) % 2 == 1


static func es_rey_pieza(pieza: int) -> bool:
	return pieza == REY_BLANCO or pieza == REY_NEGRO


static func es_blanca_pieza(pieza: int) -> bool:
	return pieza == FICHA_BLANCA or pieza == REY_BLANCO


static func jugador_de_pieza(pieza: int) -> int:
	if es_blanca_pieza(pieza):
		return BLANCAS
	return NEGRAS


static func es_enemiga(pieza: int, jugador: int) -> bool:
	if pieza == VACIA:
		return false
	return jugador_de_pieza(pieza) != jugador


static func es_propia(pieza: int, jugador: int) -> bool:
	if pieza == VACIA:
		return false
	return jugador_de_pieza(pieza) == jugador


static func fila_coronacion(jugador: int, n: int) -> int:
	# Fila en la que una ficha del jugador corona.
	if jugador == BLANCAS:
		return 0
	return n - 1


static func direccion_avance(jugador: int) -> int:
	# +1 si el jugador avanza hacia filas crecientes, -1 si decrecientes.
	if jugador == BLANCAS:
		return -1
	return 1


static func tablero_vacio(n: int) -> Array:
	var tablero: Array = []
	tablero.resize(n * n)
	tablero.fill(VACIA)
	return tablero


static func poner(tablero: Array, n: int, fila: int, columna: int, pieza: int) -> void:
	tablero[indice(fila, columna, n)] = pieza


# ------------------------------------------------------------------
# Creacion de estados
# ------------------------------------------------------------------

static func nueva_partida(id_variante: String) -> Dictionary:
	var reglas: Dictionary = Reglas.reglas_de(id_variante)
	var n: int = reglas["tamano"]
	var tablero: Array = tablero_vacio(n)
	# Filas iniciales por bando: piezas / (casillas oscuras por fila).
	var filas_por_bando: int = reglas["piezas_por_bando"] / (n / 2)
	for fila in range(filas_por_bando):
		for columna in range(n):
			if es_oscura(fila, columna):
				poner(tablero, n, fila, columna, FICHA_NEGRA)
	for fila in range(n - filas_por_bando, n):
		for columna in range(n):
			if es_oscura(fila, columna):
				poner(tablero, n, fila, columna, FICHA_BLANCA)
	var turno: int = BLANCAS
	if reglas["primer_movimiento"] == "negras":
		turno = NEGRAS
	var estado: Dictionary = {
		"reglas": reglas,
		"tablero": tablero,
		"turno": turno,
		"sin_captura_ni_avance": 0,
		"historial": {},
		"jugadas": 0,
	}
	estado["historial"][_clave_posicion(estado)] = 1
	return estado


static func estado_personalizado(id_variante: String, tablero: Array, turno: int) -> Dictionary:
	# Posicion arbitraria (para pruebas y para la IA). El tablero se
	# copia; el historial empieza con esta posicion vista 1 vez.
	var reglas: Dictionary = Reglas.reglas_de(id_variante)
	var estado: Dictionary = {
		"reglas": reglas,
		"tablero": tablero.duplicate(),
		"turno": turno,
		"sin_captura_ni_avance": 0,
		"historial": {},
		"jugadas": 0,
	}
	estado["historial"][_clave_posicion(estado)] = 1
	return estado


static func _clave_posicion(estado: Dictionary) -> String:
	return str(estado["tablero"]) + "|" + str(estado["turno"])


static func clonar_estado(estado: Dictionary) -> Dictionary:
	var copia: Dictionary = estado.duplicate()
	copia["tablero"] = estado["tablero"].duplicate()
	copia["historial"] = estado["historial"].duplicate()
	return copia


static func contar_piezas(estado: Dictionary, jugador: int) -> int:
	var total := 0
	for pieza in estado["tablero"]:
		if pieza != VACIA and jugador_de_pieza(pieza) == jugador:
			total += 1
	return total


# ------------------------------------------------------------------
# Generacion de jugadas legales
# ------------------------------------------------------------------

static func jugadas_legales(estado: Dictionary) -> Array:
	var reglas: Dictionary = estado["reglas"]
	var n: int = reglas["tamano"]
	var turno: int = estado["turno"]
	var tablero: Array = estado["tablero"]
	var capturas: Array = []
	for fila in range(n):
		for columna in range(n):
			var pieza: int = tablero[indice(fila, columna, n)]
			if pieza != VACIA and jugador_de_pieza(pieza) == turno:
				capturas.append_array(_capturas_desde(estado, Vector2i(fila, columna)))
	if not capturas.is_empty():
		return _filtrar_capturas(reglas, capturas)
	return _jugadas_tranquilas(estado)


static func _jugadas_tranquilas(estado: Dictionary) -> Array:
	# Movimientos sin captura. Solo se usan cuando no hay ninguna
	# captura disponible (la captura es obligatoria).
	var reglas: Dictionary = estado["reglas"]
	var n: int = reglas["tamano"]
	var turno: int = estado["turno"]
	var tablero: Array = estado["tablero"]
	var jugadas: Array = []
	for fila in range(n):
		for columna in range(n):
			var pieza: int = tablero[indice(fila, columna, n)]
			if pieza == VACIA or jugador_de_pieza(pieza) != turno:
				continue
			var desde := Vector2i(fila, columna)
			var destinos: Array = _destinos_tranquilos(estado, desde)
			for hasta in destinos:
				var corona: bool = (not es_rey_pieza(pieza)
					and hasta.x == fila_coronacion(turno, n))
				jugadas.append(_nueva_jugada(desde, hasta, [hasta], [], corona, es_rey_pieza(pieza), 0))
	return jugadas


static func _destinos_tranquilos(estado: Dictionary, desde: Vector2i) -> Array:
	var reglas: Dictionary = estado["reglas"]
	var n: int = reglas["tamano"]
	var tablero: Array = estado["tablero"]
	var pieza: int = tablero[indice(desde.x, desde.y, n)]
	var turno: int = jugador_de_pieza(pieza)
	var destinos: Array = []
	if es_rey_pieza(pieza) and reglas["rey_volador"]:
		# Rey volador: desliza a cualquier distancia en diagonal.
		for direccion in DIRECCIONES:
			var fila: int = desde.x + direccion.x
			var columna: int = desde.y + direccion.y
			while en_tablero(fila, columna, n) and tablero[indice(fila, columna, n)] == VACIA:
				destinos.append(Vector2i(fila, columna))
				fila += direccion.x
				columna += direccion.y
	elif es_rey_pieza(pieza):
		# Rey corto (Italia): solo 1 casilla en diagonal.
		for direccion in DIRECCIONES:
			var fila: int = desde.x + direccion.x
			var columna: int = desde.y + direccion.y
			if en_tablero(fila, columna, n) and tablero[indice(fila, columna, n)] == VACIA:
				destinos.append(Vector2i(fila, columna))
	else:
		# Ficha: solo 1 casilla hacia adelante.
		var avance: int = direccion_avance(turno)
		for dc in [-1, 1]:
			var fila: int = desde.x + avance
			var columna: int = desde.y + dc
			if en_tablero(fila, columna, n) and tablero[indice(fila, columna, n)] == VACIA:
				destinos.append(Vector2i(fila, columna))
	return destinos


# --- Capturas (multi-salto con la misma pieza) ---

static func _capturas_desde(estado: Dictionary, desde: Vector2i) -> Array:
	var tablero: Array = estado["tablero"]
	var n: int = estado["reglas"]["tamano"]
	var pieza: int = tablero[indice(desde.x, desde.y, n)]
	var resultados: Array = []
	# capturadas: diccionario indice -> true (piezas ya comidas en
	# esta cadena; se tratan como casillas vacias).
	_buscar_capturas(estado, desde, desde, pieza, es_rey_pieza(pieza),
		{}, [], [], false, resultados)
	return resultados


static func _casilla_virtual(estado: Dictionary, idx: int, capturadas: Dictionary,
		origen: Vector2i, ruta: Array) -> int:
	# Valor de una casilla durante una cadena de capturas: las piezas
	# ya capturadas no estan, la casilla de salida esta vacia y las
	# casillas por las que ya paso la pieza tambien.
	var n: int = estado["reglas"]["tamano"]
	if capturadas.has(idx):
		return VACIA
	var fila: int = idx / n
	var columna: int = idx % n
	if Vector2i(fila, columna) == origen:
		return VACIA
	if ruta.has(Vector2i(fila, columna)):
		return VACIA
	return estado["tablero"][idx]


static func _buscar_capturas(estado: Dictionary, origen: Vector2i,
		pos_actual: Vector2i, pieza: int, es_rey_actual: bool,
		capturadas: Dictionary, ruta: Array, caps: Array,
		corono: bool, resultados: Array) -> void:
	# Busqueda en profundidad de todas las cadenas de captura desde
	# pos_actual. Solo se registra una jugada cuando la cadena ya no
	# puede continuar (la cadena es maximal) o cuando la coronacion
	# obliga a terminar el turno ("termina": Espana, Italia).
	var reglas: Dictionary = estado["reglas"]
	var n: int = reglas["tamano"]
	var turno: int = jugador_de_pieza(pieza)
	var candidatos: Array = _saltos_desde(estado, origen, pos_actual,
		pieza, es_rey_actual, capturadas, ruta)
	if candidatos.is_empty():
		if not caps.is_empty():
			# La corona solo vale si la pieza termina el movimiento
			# en la ultima fila (o si ya corono en mitad del salto
			# por la regla rusa "sigue_rey").
			var corona_final: bool = corono or (not es_rey_pieza(pieza)
				and pos_actual.x == fila_coronacion(turno, n))
			resultados.append(_nueva_jugada(origen, pos_actual, ruta,
				caps, corona_final, es_rey_pieza(pieza),
				_contar_reyes_capturados(estado, caps)))
		return
	for salto in candidatos:
		var mid: Vector2i = salto["medio"]
		var aterrizaje: Vector2i = salto["aterrizaje"]
		var nuevas_capturadas: Dictionary = capturadas.duplicate()
		nuevas_capturadas[indice(mid.x, mid.y, n)] = true
		var nueva_ruta: Array = ruta.duplicate()
		nueva_ruta.append(aterrizaje)
		var nuevas_caps: Array = caps.duplicate()
		nuevas_caps.append(mid)
		var es_ultima_fila: bool = aterrizaje.x == fila_coronacion(turno, n)
		if not es_rey_actual and es_ultima_fila:
			match reglas["coronacion_medio_salto"]:
				"termina":
					# Se corona y el movimiento termina aqui.
					resultados.append(_nueva_jugada(origen, aterrizaje,
						nueva_ruta, nuevas_caps, true, es_rey_pieza(pieza),
						_contar_reyes_capturados(estado, nuevas_caps)))
				"sigue_rey":
					# Corona al instante y sigue capturando como rey.
					_buscar_capturas(estado, origen, aterrizaje, pieza,
						true, nuevas_capturadas, nueva_ruta, nuevas_caps,
						true, resultados)
				"sigue_ficha":
					# Sigue como ficha; corona solo si termina ahi
					# (se decide al cerrar la cadena, no aqui).
					_buscar_capturas(estado, origen, aterrizaje, pieza,
						false, nuevas_capturadas, nueva_ruta, nuevas_caps,
						corono, resultados)
		else:
			var nuevo_corono: bool = corono
			if not es_rey_actual and es_ultima_fila:
				nuevo_corono = true
			_buscar_capturas(estado, origen, aterrizaje, pieza,
				es_rey_actual, nuevas_capturadas, nueva_ruta, nuevas_caps,
				nuevo_corono, resultados)


static func _saltos_desde(estado: Dictionary, origen: Vector2i,
		pos_actual: Vector2i, pieza: int, es_rey_actual: bool,
		capturadas: Dictionary, ruta: Array) -> Array:
	# Un salto posible desde pos_actual: {"medio": casilla comida,
	# "aterrizaje": casilla donde cae la pieza}.
	var reglas: Dictionary = estado["reglas"]
	var n: int = reglas["tamano"]
	var turno: int = jugador_de_pieza(pieza)
	var saltos: Array = []
	if es_rey_actual and reglas["rey_volador"]:
		# Rey volador: en cada diagonal, la primera pieza enemiga
		# puede saltarse aterrizando en CUALQUIER casilla vacia
		# detras de ella.
		for direccion in DIRECCIONES:
			var fila: int = pos_actual.x + direccion.x
			var columna: int = pos_actual.y + direccion.y
			while en_tablero(fila, columna, n):
				var idx: int = indice(fila, columna, n)
				var valor: int = _casilla_virtual(estado, idx, capturadas, origen, ruta)
				if valor == VACIA:
					fila += direccion.x
					columna += direccion.y
					continue
				if es_enemiga(valor, turno):
					var lf: int = fila + direccion.x
					var lc: int = columna + direccion.y
					while en_tablero(lf, lc, n):
						var lidx: int = indice(lf, lc, n)
						if _casilla_virtual(estado, lidx, capturadas, origen, ruta) != VACIA:
							break
						saltos.append({"medio": Vector2i(fila, columna),
							"aterrizaje": Vector2i(lf, lc)})
						lf += direccion.x
						lc += direccion.y
				break
	elif es_rey_actual:
		# Rey corto (Italia): como una ficha, pero en las 4 diagonales.
		# El rey SI puede capturar reyes.
		for direccion in DIRECCIONES:
			_agregar_salto_corto(estado, origen, pos_actual, turno,
				direccion, capturadas, ruta, saltos, true)
	else:
		# Ficha: hacia adelante siempre; hacia atras solo si la
		# variante lo permite (Rusia, Brasil, Internacional).
		# Italia: una ficha NUNCA puede capturar un rey.
		var puede_comer_rey: bool = not reglas["prioridad_italiana"]
		var avance: int = direccion_avance(turno)
		var direcciones: Array = [Vector2i(avance, -1), Vector2i(avance, 1)]
		if reglas["ficha_captura_atras"]:
			direcciones.append(Vector2i(-avance, -1))
			direcciones.append(Vector2i(-avance, 1))
		for direccion in direcciones:
			_agregar_salto_corto(estado, origen, pos_actual, turno,
				direccion, capturadas, ruta, saltos, puede_comer_rey)
	return saltos


static func _agregar_salto_corto(estado: Dictionary, origen: Vector2i,
		pos_actual: Vector2i, turno: int, direccion: Vector2i,
		capturadas: Dictionary, ruta: Array, saltos: Array,
		puede_comer_rey: bool) -> void:
	var reglas: Dictionary = estado["reglas"]
	var n: int = reglas["tamano"]
	var mf: int = pos_actual.x + direccion.x
	var mc: int = pos_actual.y + direccion.y
	var lf: int = pos_actual.x + 2 * direccion.x
	var lc: int = pos_actual.y + 2 * direccion.y
	if not en_tablero(mf, mc, n) or not en_tablero(lf, lc, n):
		return
	var midx: int = indice(mf, mc, n)
	var valor_medio: int = _casilla_virtual(estado, midx, capturadas, origen, ruta)
	if not es_enemiga(valor_medio, turno):
		return
	if es_rey_pieza(valor_medio) and not puede_comer_rey:
		return
	var lidx: int = indice(lf, lc, n)
	if _casilla_virtual(estado, lidx, capturadas, origen, ruta) != VACIA:
		return
	saltos.append({"medio": Vector2i(mf, mc), "aterrizaje": Vector2i(lf, lc)})


# --- Filtro de captura mayoritaria / prioridad ---

static func _filtrar_capturas(reglas: Dictionary, capturas: Array) -> Array:
	if reglas["modo_captura"] == "libre":
		# Rusia: el jugador elige que captura hacer.
		return capturas
	var mejores: Array = []
	var mejor_clave: Array = []
	for jugada in capturas:
		var clave: Array = _clave_prioridad(reglas, jugada)
		if mejores.is_empty() or _clave_mayor(clave, mejor_clave):
			mejor_clave = clave
			mejores = [jugada]
		elif clave == mejor_clave:
			mejores.append(jugada)
	return mejores


static func _clave_prioridad(reglas: Dictionary, jugada: Dictionary) -> Array:
	# Clave lexicografica: gana la mayor. Se compara elemento a
	# elemento, en este orden:
	#   1. piezas capturadas (siempre: mayoria obligatoria).
	#   2. Italia: 1 si quien captura es rey, 0 si es ficha.
	#      Espana: reyes capturados (desempate por reyes).
	#   3. Italia: reyes capturados.
	var num_caps: int = (jugada["capturadas"] as Array).size()
	var reyes_caps: int = jugada["reyes_capturados"]
	if reglas["prioridad_italiana"]:
		var mueve_rey: int = 1 if jugada["pieza_rey"] else 0
		return [num_caps, mueve_rey, reyes_caps]
	if reglas["desempate_reyes"]:
		return [num_caps, reyes_caps]
	return [num_caps]


static func _clave_mayor(a: Array, b: Array) -> bool:
	for i in range(a.size()):
		if a[i] != b[i]:
			return a[i] > b[i]
	return false


# ------------------------------------------------------------------
# Aplicar jugadas y estado de la partida
# ------------------------------------------------------------------

static func _nueva_jugada(desde: Vector2i, hasta: Vector2i, ruta: Array,
		capturadas: Array, corona: bool, pieza_rey: bool,
		reyes_capturados: int) -> Dictionary:
	return {
		"desde": desde,
		"hasta": hasta,
		"ruta": ruta,
		"capturadas": capturadas,
		"corona": corona,
		"pieza_rey": pieza_rey,
		"reyes_capturados": reyes_capturados,
	}


static func _contar_reyes_capturados(estado: Dictionary, caps: Array) -> int:
	# Cuantas de las piezas comidas en esta cadena eran reyes.
	# Se lee del tablero original: las piezas capturadas siguen ahi
	# hasta que se aplica la jugada.
	var n: int = estado["reglas"]["tamano"]
	var total := 0
	for cap in caps:
		if es_rey_pieza(estado["tablero"][indice(cap.x, cap.y, n)]):
			total += 1
	return total


static func _misma_jugada(a: Dictionary, b: Dictionary) -> bool:
	return (a["desde"] == b["desde"] and a["hasta"] == b["hasta"]
		and a["ruta"] == b["ruta"] and a["capturadas"] == b["capturadas"])


static func es_jugada_legal(estado: Dictionary, jugada: Dictionary) -> bool:
	for legal in jugadas_legales(estado):
		if _misma_jugada(legal, jugada):
			return true
	return false


static func aplicar_jugada(estado: Dictionary, jugada: Dictionary) -> Variant:
	# Devuelve un estado NUEVO con la jugada aplicada, o null si la
	# jugada no es legal en esta posicion. No modifica el estado dado.
	var legal: Dictionary = {}
	for candidata in jugadas_legales(estado):
		if _misma_jugada(candidata, jugada):
			legal = candidata
			break
	if legal.is_empty():
		return null
	var reglas: Dictionary = estado["reglas"]
	var n: int = reglas["tamano"]
	var nuevo: Dictionary = clonar_estado(estado)
	var tablero: Array = nuevo["tablero"]
	var desde: Vector2i = legal["desde"]
	var hasta: Vector2i = legal["hasta"]
	var pieza: int = tablero[indice(desde.x, desde.y, n)]
	var turno: int = estado["turno"]
	# Contar reyes capturados (para el desempate y el panel).
	var reyes_comidos := 0
	for cap in legal["capturadas"]:
		var valor: int = tablero[indice(cap.x, cap.y, n)]
		if es_rey_pieza(valor):
			reyes_comidos += 1
		tablero[indice(cap.x, cap.y, n)] = VACIA
	tablero[indice(desde.x, desde.y, n)] = VACIA
	if legal["corona"]:
		if turno == BLANCAS:
			pieza = REY_BLANCO
		else:
			pieza = REY_NEGRO
	tablero[indice(hasta.x, hasta.y, n)] = pieza
	# Contador de tablas: se reinicia con captura o con avance de ficha.
	var hubo_captura: bool = not (legal["capturadas"] as Array).is_empty()
	var hubo_avance: bool = _hubo_avance_ficha(estado, legal)
	if hubo_captura or hubo_avance:
		nuevo["sin_captura_ni_avance"] = 0
	else:
		nuevo["sin_captura_ni_avance"] = estado["sin_captura_ni_avance"] + 1
	nuevo["turno"] = NEGRAS if turno == BLANCAS else BLANCAS
	nuevo["jugadas"] = estado["jugadas"] + 1
	var clave: String = _clave_posicion(nuevo)
	var historial: Dictionary = nuevo["historial"]
	historial[clave] = int(historial.get(clave, 0)) + 1
	nuevo["ultima_jugada"] = {
		"desde": desde,
		"hasta": hasta,
		"ruta": legal["ruta"],
		"capturadas": legal["capturadas"],
		"corona": legal["corona"],
		"reyes_capturados": reyes_comidos,
	}
	return nuevo


static func _hubo_avance_ficha(estado: Dictionary, jugada: Dictionary) -> bool:
	# True si alguna ficha se movio hacia su fila de coronacion en
	# algun paso de la jugada. Los reyes no avanzan nunca.
	if jugada["pieza_rey"]:
		return false
	var turno: int = estado["turno"]
	var avance: int = direccion_avance(turno)
	var previo: Vector2i = jugada["desde"]
	var era_rey := false
	for aterrizaje in jugada["ruta"]:
		if not era_rey and (aterrizaje.x - previo.x) == avance:
			return true
		if aterrizaje.x == fila_coronacion(turno, estado["reglas"]["tamano"]):
			era_rey = true
		previo = aterrizaje
	return false


static func estado_partida(estado: Dictionary) -> String:
	var blancas: int = contar_piezas(estado, BLANCAS)
	var negras: int = contar_piezas(estado, NEGRAS)
	if blancas == 0:
		return GANA_NEGRAS
	if negras == 0:
		return GANA_BLANCAS
	if jugadas_legales(estado).is_empty():
		# Sin jugada legal, el bando al que le toca pierde.
		if estado["turno"] == BLANCAS:
			return GANA_NEGRAS
		return GANA_BLANCAS
	if int(estado["historial"].get(_clave_posicion(estado), 0)) >= 3:
		return TABLAS
	if int(estado["sin_captura_ni_avance"]) >= LIMITE_TABLAS_PLIES:
		return TABLAS
	return EN_CURSO
