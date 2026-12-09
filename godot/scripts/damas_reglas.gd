# damas_reglas.gd
# Datos de las 5 variantes del RPG de damas.
# Fuente de las reglas: ~/workspace/damas-rpg/regiones.md y mecanicas.md
# (que a su vez siguen el informe de variantes).
#
# Cada variante se describe con los mismos interruptores; el motor
# (damas_motor.gd) no tiene ningun caso especial por tierra, solo lee
# estos campos:
#   tamano                 : lado del tablero (8 o 10)
#   piezas_por_bando       : 12 o 20
#   ficha_captura_atras    : la ficha puede capturar hacia atras
#   rey_volador            : el rey mueve/captura a cualquier distancia
#                            (false = rey corto, solo 1 casilla, Italia)
#   modo_captura           : "mayoria" (hay que comer lo maximo) o
#                            "libre" (el jugador elige, Rusia)
#   desempate_reyes        : en empate de piezas, gana la captura que
#                            coma mas reyes (Espana)
#   prioridad_italiana     : mayoria + el rey captura antes que la ficha
#                            + hay que capturar reyes antes que fichas
#                            + una ficha NUNCA captura un rey (Italia)
#   coronacion_medio_salto : que pasa si una ficha llega a la ultima fila
#                            en mitad de un salto:
#                            "termina"     -> se corona y el turno acaba
#                            "sigue_rey"   -> se corona al instante y sigue
#                                             capturando como rey (Rusia)
#                            "sigue_ficha" -> sigue como ficha y solo se
#                                             corona si termina ahi
#                                             (Brasil, Internacional)
#   primer_movimiento      : siempre "blancas" en las 5 tierras.
extends RefCounted


static func ids() -> Array:
	return ["espana", "rusia", "italia", "brasil", "internacional"]


static func reglas_de(id_variante: String) -> Dictionary:
	match id_variante:
		"espana":
			return {
				"id": "espana",
				"nombre": "España — La Plaza Mayor",
				"tamano": 8,
				"piezas_por_bando": 12,
				"ficha_captura_atras": false,
				"rey_volador": true,
				"modo_captura": "mayoria",
				"desempate_reyes": true,
				"prioridad_italiana": false,
				"coronacion_medio_salto": "termina",
				"primer_movimiento": "blancas",
				"resumen": "Fichas solo hacia adelante. Rey volador. Captura mayoritaria (en empate, la que coma mas reyes). Al coronar en mitad de un salto, el turno termina.",
			}
		"rusia":
			return {
				"id": "rusia",
				"nombre": "Rusia — La Aldea Nevada",
				"tamano": 8,
				"piezas_por_bando": 12,
				"ficha_captura_atras": true,
				"rey_volador": true,
				"modo_captura": "libre",
				"desempate_reyes": false,
				"prioridad_italiana": false,
				"coronacion_medio_salto": "sigue_rey",
				"primer_movimiento": "blancas",
				"resumen": "Fichas capturan hacia adelante y hacia atras. Rey volador. Captura obligatoria pero de LIBRE eleccion (sin mayoria). Al coronar en mitad de un salto, sigue capturando como rey.",
			}
		"italia":
			return {
				"id": "italia",
				"nombre": "Italia — La Ciudad de las Columnas",
				"tamano": 8,
				"piezas_por_bando": 12,
				"ficha_captura_atras": false,
				"rey_volador": false,
				"modo_captura": "mayoria",
				"desempate_reyes": false,
				"prioridad_italiana": true,
				"coronacion_medio_salto": "termina",
				"primer_movimiento": "blancas",
				"resumen": "Fichas solo hacia adelante. REY CORTO: mueve y captura solo 1 casilla. Mayoria con prioridad estricta: el rey captura antes que la ficha, hay que capturar reyes antes que fichas, y una ficha NUNCA captura un rey.",
			}
		"brasil":
			return {
				"id": "brasil",
				"nombre": "Brasil — La Selva y el Café",
				"tamano": 8,
				"piezas_por_bando": 12,
				"ficha_captura_atras": true,
				"rey_volador": true,
				"modo_captura": "mayoria",
				"desempate_reyes": false,
				"prioridad_italiana": false,
				"coronacion_medio_salto": "sigue_ficha",
				"primer_movimiento": "blancas",
				"resumen": "Fichas capturan hacia adelante y hacia atras. Rey volador. Captura mayoritaria. Al pasar por la ultima fila en mitad de un salto, sigue como ficha y solo corona si termina ahi.",
			}
		"internacional":
			return {
				"id": "internacional",
				"nombre": "Internacional — La Arena Mundial",
				"tamano": 10,
				"piezas_por_bando": 20,
				"ficha_captura_atras": true,
				"rey_volador": true,
				"modo_captura": "mayoria",
				"desempate_reyes": false,
				"prioridad_italiana": false,
				"coronacion_medio_salto": "sigue_ficha",
				"primer_movimiento": "blancas",
				"resumen": "Tablero 10x10, 20 piezas por bando. Fichas capturan hacia adelante y hacia atras. Rey volador. Captura mayoritaria. La ficha sigue como ficha al pasar por la ultima fila y solo corona si termina ahi.",
			}
	return {}
