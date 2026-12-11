# idioma.gd
# Sistema de idioma del RPG de damas (v0.2.8): solo subtitulos.
# - El espanol es la fuente: todos los textos del juego estan en
#   espanol en el codigo y en los datos; el ingles vive solo en
#   datos/textos_en.gd (Dictionary ES -> EN) y se aplica al mostrar.
# - T(texto_es, args) devuelve el texto en el idioma actual; si el
#   idioma es espanol, la clave no existe o el valor ingles esta
#   vacio, devuelve el espanol original (nunca vacio ni "TODO").
# - Las cadenas con formato se traducen como plantilla y se formatean
#   DESPUES: T("Turno: %s · Tú %d · Rival %d", [turno, b, n]).
# - El idioma persiste en el guardado (clave "idioma", por defecto
#   "es"): los guardados viejos sin la clave siguen funcionando.
# - Las voces grabadas NO se traducen: solo los subtitulos (el audio
#   sigue en espanol, como se pidio).
# Sin class_name: se carga con preload() por ruta.
extends RefCounted

const TextosEN = preload("res://datos/textos_en.gd")

# El guardado se carga con load() perezoso (no preload): guardado.gd
# hace preload de este script (resumen() traduce sus textos) y un
# preload en ambos sentidos seria una referencia ciclica.
static func _guardado() -> GDScript:
	return load("res://scripts/guardado.gd")

static var idioma_actual := "es"
static var _inicializado := false


static func idioma() -> String:
	return idioma_actual


# Lee el idioma del guardado (una sola vez por ejecucion; cada escena
# lo llama en _ready por si se entra directo sin pasar por el menu).
static func inicializar() -> void:
	if _inicializado:
		return
	_inicializado = true
	var datos: Dictionary = _guardado().cargar()
	var id: String = String(datos.get("idioma", "es"))
	idioma_actual = id if id == "en" else "es"


# Traduce un texto en espanol al idioma actual. args (opcional) son
# los valores para los %s / %d de la plantilla, en orden.
static func T(texto_es: String, args: Array = []) -> String:
	var texto: String = texto_es
	if idioma_actual == "en":
		var traducido: String = String(TextosEN.TABLA.get(texto_es, ""))
		if traducido != "":
			texto = traducido
	if args.is_empty():
		return texto
	return texto % args


# Cambia el idioma, lo persiste en el guardado y deja que cada escena
# redibuje sus textos (el llamador refresca lo visible tras llamar).
static func cambiar(nuevo_idioma: String) -> void:
	var id: String = nuevo_idioma if nuevo_idioma == "en" else "es"
	idioma_actual = id
	var datos: Dictionary = _guardado().cargar()
	datos["idioma"] = id
	_guardado().guardar(datos)
