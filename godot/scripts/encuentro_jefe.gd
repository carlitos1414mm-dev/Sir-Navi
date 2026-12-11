# encuentro_jefe.gd
# Estructura de encuentro con jefe del RPG de damas.
# - Datos del jefe de cada tierra (nombre, estilo, medalla) y sus
#   dialogos de presentacion y ceremonia, desde dialogos_datos.gd.
# - Bonus de medalla de un solo uso por combate (mecanicas.md §2.3):
#   son ayudas de informacion (avisos y resaltados). NUNCA dan
#   jugadas ilegales, informacion oculta ni rompen las reglas de
#   damas. La Corona Mundial es solo cosmetica (sin uso en combate).
# Sin class_name: se carga con preload() por ruta (ver INTEGRACION.md).
extends RefCounted

const Datos = preload("../datos/dialogos_datos.gd")
const Idioma = preload("res://scripts/idioma.gd")

# El bonus de cada medalla: 1 uso por combate. La Corona (cosmetica)
# no tiene usos: su "bonus" es el circulo dorado y el titulo.
const USOS_POR_COMBATE := 1


# --- Datos del jefe ---

static func datos_jefe(id_region: String) -> Dictionary:
	var j: Dictionary = Datos.jefe(id_region)
	if j.is_empty():
		return {}
	var m: Dictionary = Datos.medalla(String(j.get("medalla", "")))
	return {
		"region": id_region,
		"nombre": String(j.get("nombre", "")),
		"titulo": String(j.get("titulo", "")),
		"estilo": String(j.get("estilo", "")),
		"medalla": String(j.get("medalla", "")),
		"medalla_nombre": String(j.get("medalla_nombre", "")),
		"bonus": String(m.get("bonus", "")),
		"bonus_descripcion": String(m.get("bonus_descripcion", "")),
		"bonus_cosmetico": bool(m.get("cosmetico", false)),
	}


static func presentacion_jefe(id_region: String) -> Dictionary:
	var j: Dictionary = Datos.jefe(id_region)
	if j.is_empty():
		return {}
	return {
		"nombre": String(j.get("nombre", "")),
		"titulo": String(j.get("titulo", "")),
		"retrato": "",
		"paginas": j.get("presentacion", []),
	}


static func ceremonia_medalla(id_region: String) -> Dictionary:
	var j: Dictionary = Datos.jefe(id_region)
	if j.is_empty():
		return {}
	return {
		"nombre": String(j.get("nombre", "")),
		"titulo": String(j.get("titulo", "")),
		"retrato": "",
		"paginas": j.get("ceremonia", []),
	}


# Aviso especial que el juego muestra antes del combate contra un
# jefe (senal legible de su estilo, mecanicas.md §3.4).
static func aviso_jefe(id_region: String) -> String:
	match id_region:
		"espana":
			return Idioma.T("Don Alonso nunca regala nada. Gana por acumulación, jugada a jugada.")
		"rusia":
			return Idioma.T("Volkov calcula cada cadena de capturas hasta el final. Revisa la casilla de aterrizaje antes de aceptar un sacrificio.")
		"italia":
			return Idioma.T("La muralla de Vittoria no se atraviesa: cada ficha avanzada y sola será castigada.")
		"brasil":
			return Idioma.T("Mestre Antônio nunca pierde un final. Hay que ganarle antes de llegar ahí.")
		"internacional":
			return Idioma.T("Solrac juega con sorteo de 3 jugadas: ninguna línea memorizada sirve dos veces. En la revancha, los colores cambian.")
	return ""


# --- Bonus de medalla: un solo uso por combate ---

# Estado de usos para un combate: {id_medalla: usos_restantes}.
# Solo incluye las medallas que el jugador posee y que no son
# cosmeticas. Se crea al empezar cada combate.
static func nuevo_estado_bonus(medallas_poseidas: PackedStringArray) -> Dictionary:
	var estado: Dictionary = {}
	for id_medalla in medallas_poseidas:
		var m: Dictionary = Datos.medalla(id_medalla)
		if m.is_empty() or bool(m.get("cosmetico", false)):
			continue
		estado[id_medalla] = USOS_POR_COMBATE
	return estado


static func bonus_disponible(estado_bonus: Dictionary, id_medalla: String) -> bool:
	return int(estado_bonus.get(id_medalla, 0)) > 0


# Gasta un uso del bonus. Devuelve true si quedaba al menos un uso.
# El efecto concreto (aviso, resaltado o pista) lo aplica la escena
# de combate; aqui solo se lleva la cuenta.
static func gastar_bonus(estado_bonus: Dictionary, id_medalla: String) -> bool:
	if not bonus_disponible(estado_bonus, id_medalla):
		return false
	estado_bonus[id_medalla] = int(estado_bonus[id_medalla]) - 1
	return true


static func usos_restantes(estado_bonus: Dictionary, id_medalla: String) -> int:
	return int(estado_bonus.get(id_medalla, 0))


# Descripcion corta del bonus para el icono de la pantalla de combate.
static func texto_bonus(id_medalla: String) -> String:
	var m: Dictionary = Datos.medalla(id_medalla)
	if m.is_empty():
		return ""
	return "%s — %s" % [Idioma.T(String(m.get("bonus", ""))), Idioma.T(String(m.get("bonus_descripcion", "")))]
