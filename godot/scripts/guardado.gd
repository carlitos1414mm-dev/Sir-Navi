# guardado.gd
# Guardado del progreso del RPG de damas.
# ConfigFile estandar en user://damas_rpg_save.cfg. Sin cifrado.
# Sobrevive a las actualizaciones de la app: el archivo vive en user://
# y nunca se borra al instalar por encima; reiniciar() solo reescribe
# los valores por defecto, nunca borra el archivo.
# Sin class_name: se carga con preload() por ruta (ver INTEGRACION.md).
extends RefCounted

const Datos = preload("../datos/dialogos_datos.gd")
const Idioma = preload("res://scripts/idioma.gd")

const RUTA_GUARDADO := "user://damas_rpg_save.cfg"
const SECCION := "progreso"


static func orden_regiones() -> Array:
	return Datos.orden_regiones()


static func datos_por_defecto() -> Dictionary:
	return {
		"regiones_desbloqueadas": PackedStringArray(["espana"]),
		"medallas": PackedStringArray([]),
		"movimientos": PackedStringArray([]),
		"entrenadores_vencidos": PackedStringArray([]),
		"jefes_vencidos": PackedStringArray([]),
		"ultima_region": "espana",
		"intro_vista": false,
		# Cinematicas (v0.2.3): ver estado_juego.gd y el plan §3.
		# carta_vista solo se pone al ver la escena 01 ENTERA
		# (saltarla no la marca); el resto se pone tambien al saltar.
		"prologo_visto": false,
		"prologo_saltado": false,
		"carta_vista": false,
		"hechizo_x12_visto": false,
		"capital_vista": false,
		"capital_saltada": false,
		"gran_hechizo_visto": false,
		# Idioma de los subtitulos (v0.2.8): "es" o "en". Los guardados
		# viejos no traen la clave y cargar() les pone este defecto.
		"idioma": "es",
	}


# Carga el progreso. Si no hay archivo (primera vez) devuelve los
# valores por defecto sin escribir nada.
static func cargar() -> Dictionary:
	var datos: Dictionary = datos_por_defecto()
	var cfg := ConfigFile.new()
	var err: int = cfg.load(RUTA_GUARDADO)
	if err != OK:
		return datos
	for clave in datos.keys():
		if cfg.has_section_key(SECCION, clave):
			var valor = cfg.get_value(SECCION, clave)
			# Las listas se guardan como PackedStringArray; si un
			# guardado viejo trae Array, se convierte.
			if datos[clave] is PackedStringArray and valor is Array:
				datos[clave] = PackedStringArray(valor)
			else:
				datos[clave] = valor
	return datos


# Guarda el progreso completo. Devuelve true si se escribio bien.
static func guardar(datos: Dictionary) -> bool:
	var cfg := ConfigFile.new()
	for clave in datos.keys():
		cfg.set_value(SECCION, clave, datos[clave])
	return cfg.save(RUTA_GUARDADO) == OK


# Reinicia el progreso a los valores por defecto. Reescribe el
# archivo; nunca lo borra (asi no se pierde nada si algo falla).
static func reiniciar() -> bool:
	return guardar(datos_por_defecto())


# --- Consultas de progresion (las que usan el mapa y el combate) ---

static func esta_desbloqueada(datos: Dictionary, id_region: String) -> bool:
	return (datos.get("regiones_desbloqueadas", PackedStringArray()) as PackedStringArray).has(id_region)


static func tiene_medalla(datos: Dictionary, id_medalla: String) -> bool:
	return (datos.get("medallas", PackedStringArray()) as PackedStringArray).has(id_medalla)


static func aprendio_movimiento(datos: Dictionary, id_movimiento: String) -> bool:
	return (datos.get("movimientos", PackedStringArray()) as PackedStringArray).has(id_movimiento)


static func entrenador_vencido(datos: Dictionary, id_region: String, id_entrenador: String) -> bool:
	var clave: String = id_region + ":" + id_entrenador
	return (datos.get("entrenadores_vencidos", PackedStringArray()) as PackedStringArray).has(clave)


static func jefe_vencido(datos: Dictionary, id_region: String) -> bool:
	return (datos.get("jefes_vencidos", PackedStringArray()) as PackedStringArray).has(id_region)


static func medalla_de_region(id_region: String) -> String:
	var j: Dictionary = Datos.jefe(id_region)
	return String(j.get("medalla", ""))


static func siguiente_region(id_region: String) -> String:
	var orden: Array = orden_regiones()
	var i: int = orden.find(id_region)
	if i >= 0 and i + 1 < orden.size():
		return String(orden[i + 1])
	return ""


# --- Marcadores (modifican el Dictionary en memoria; hay que llamar
# a guardar(datos) despues para persistir el cambio) ---

static func _anadir(lista: PackedStringArray, valor: String) -> PackedStringArray:
	if not lista.has(valor):
		lista.append(valor)
	return lista


static func marcar_entrenador_vencido(datos: Dictionary, id_region: String, id_entrenador: String) -> Dictionary:
	var e: Dictionary = Datos.entrenador(id_region, id_entrenador)
	if e.is_empty():
		return datos
	var vencidos: PackedStringArray = datos.get("entrenadores_vencidos", PackedStringArray())
	datos["entrenadores_vencidos"] = _anadir(vencidos, id_region + ":" + id_entrenador)
	var movs: PackedStringArray = datos.get("movimientos", PackedStringArray())
	datos["movimientos"] = _anadir(movs, String(e.get("movimiento", "")))
	return datos


static func marcar_jefe_vencido(datos: Dictionary, id_region: String) -> Dictionary:
	var j: Dictionary = Datos.jefe(id_region)
	if j.is_empty():
		return datos
	var jefes: PackedStringArray = datos.get("jefes_vencidos", PackedStringArray())
	datos["jefes_vencidos"] = _anadir(jefes, id_region)
	var medallas: PackedStringArray = datos.get("medallas", PackedStringArray())
	datos["medallas"] = _anadir(medallas, String(j.get("medalla", "")))
	# La medalla desbloquea la siguiente region en el orden fijo.
	var sig: String = siguiente_region(id_region)
	if sig != "":
		var regiones: PackedStringArray = datos.get("regiones_desbloqueadas", PackedStringArray())
		datos["regiones_desbloqueadas"] = _anadir(regiones, sig)
	return datos


static func marcar_ultima_region(datos: Dictionary, id_region: String) -> Dictionary:
	# "Ultima region visitada": se escribe al ENTRAR en una region
	# (mapa_region.gd) ademas de al ganar un combate (main.gd). El
	# minimapa la usa como posicion actual ("ESTÁS AQUÍ").
	datos["ultima_region"] = id_region
	return datos


# Resumen legible para la pantalla de progreso / depuracion.
# Los textos pasan por Idioma.T(): nombres de medalla y de
# movimiento se traducen; los ids del guardado se resuelven a su
# nombre visible antes de traducir.
static func resumen(datos: Dictionary) -> String:
	var lineas: Array = []
	lineas.append(Idioma.T("Regiones desbloqueadas: %d / %d", [
		(datos.get("regiones_desbloqueadas", PackedStringArray()) as PackedStringArray).size(),
		orden_regiones().size()]))
	var nombres_medallas: Array = []
	for id_medalla in datos.get("medallas", PackedStringArray()):
		nombres_medallas.append(Idioma.T(String(Datos.medalla(String(id_medalla)).get("nombre", id_medalla))))
	lineas.append(Idioma.T("Medallas: %s", [", ".join(nombres_medallas)]))
	var movs: Array = []
	for m in datos.get("movimientos", PackedStringArray()):
		movs.append(Idioma.T(String(Datos.nombres_movimientos().get(m, m))))
	lineas.append(Idioma.T("Movimientos aprendidos (%d): %s", [movs.size(), ", ".join(movs)]))
	lineas.append(Idioma.T("Entrenadores vencidos: %d", [(datos.get("entrenadores_vencidos", PackedStringArray()) as PackedStringArray).size()]))
	lineas.append(Idioma.T("Jefes vencidos: %d", [(datos.get("jefes_vencidos", PackedStringArray()) as PackedStringArray).size()]))
	lineas.append(Idioma.T("Última región: %s", [Idioma.T(Datos.nombre_region(String(datos.get("ultima_region", "espana"))))]))
	return "\n".join(lineas)
