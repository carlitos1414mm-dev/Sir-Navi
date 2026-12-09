# voz_cinematica.gd
# Voz grabada de las cinematicas (ronda v0.2.5).
# EL reproductor de voz: esta clase ES un AudioStreamPlayer (un
# solo jugador, hijo "Voz" del reproductor de cinematica), asi que
# solo una voz suena a la vez. Tiene su propio reproductor, asi que
# no interfiere con la musica ni con los efectos de audio.gd (que
# siguen con sus jugadores "Musica" y "Efectos" intactos).
#
# El clip de cada paso DIALOGO se resuelve desde el manifiesto
# datos/voces_cinematica.json (claves "escena_00".."escena_06";
# cada entrada {"indice": n, "archivo": "res://assets/voces/
# cinematica/escena_XX_YY.mp3", "personaje": ..., "voz": ...,
# "velocidad": n, "texto": ...}; las de jefe de escena_03 llevan
# ademas "tierra": "espana"|"rusia"|"italia"|"brasil").
# El indice es 1-based entre los pasos DIALOGO de esa escena, en
# orden de guion. La "velocidad" es un dato de generacion (no se
# aplica al reproducir: un pitch_scale con ese valor deformaria
# la voz).
#
# Si falta el manifiesto o un clip, solo se registra un warning y
# la cinematica sigue sin voz: nunca un crash ni un dialogo
# bloqueado. Sin class_name: se carga por ruta con preload(). La clase ES el
# jugador: el reproductor base la anade como hija "Voz".
extends AudioStreamPlayer

const RUTA_MANIFIESTO := "res://datos/voces_cinematica.json"
const VOLUMEN_VOZ_DB := 0.0

# Manifiesto en cache (estatico: lo comparten las 7 cinematicas y
# los tests; se lee del disco una sola vez por ejecucion).
static var _manifiesto: Dictionary = {}
static var _manifiesto_cargado := false
static var _aviso_manifiesto := false

var _cache_clips := {}


func _ready() -> void:
	volume_db = VOLUMEN_VOZ_DB


# ------------------------------------------------------------------
# Interfaz publica (la usan base_cinematica.gd y escena_01.gd).
# ------------------------------------------------------------------

# Reproduce el clip del paso DIALOGO numero `indice_dialogo`
# (1-based) de la escena `escena_id`. Antes de reproducir detiene
# el clip anterior: solo suena una voz a la vez. Devuelve false si
# no hay clip (manifiesto o archivo ausente): el dialogo sigue sin
# voz, sin bloquear nada.
func reproducir_dialogo(escena_id: String, indice_dialogo: int, tierra: String = "") -> bool:
	detener()
	var ruta := ruta_clip(escena_id, indice_dialogo, tierra)
	if ruta == "":
		return false
	var clip: AudioStream = _clip(ruta)
	if clip == null:
		return false
	stream = clip
	play()
	return true


# Detiene la voz (avance con toque, salto y fin de cinematica).
func detener() -> void:
	stop()


func esta_sonando() -> bool:
	return playing


# ------------------------------------------------------------------
# Manifiesto (estatico: lo usan tambien los tests).
# ------------------------------------------------------------------

static func cargar_manifiesto() -> Dictionary:
	if _manifiesto_cargado:
		return _manifiesto
	_manifiesto_cargado = true
	if not FileAccess.file_exists(RUTA_MANIFIESTO):
		if not _aviso_manifiesto:
			_aviso_manifiesto = true
			push_warning("voz_cinematica.gd: no existe el manifiesto " + RUTA_MANIFIESTO + " (voces pendientes, la cinematica sigue sin voz)")
		return {}
	var texto := FileAccess.get_file_as_string(RUTA_MANIFIESTO)
	var json := JSON.new()
	if json.parse(texto) != OK:
		push_warning("voz_cinematica.gd: manifiesto con JSON invalido: " + RUTA_MANIFIESTO + " (" + json.get_error_message() + ")")
		return {}
	if json.data is Dictionary:
		_manifiesto = json.data
	else:
		push_warning("voz_cinematica.gd: el manifiesto no es un objeto JSON: " + RUTA_MANIFIESTO)
	return _manifiesto


# Entrada del manifiesto para un paso DIALOGO. Acepta que cada
# escena guarde sus entradas como Array o como Dictionary (por
# indice o por tierra): el formato fijo es el Array, pero el
# resolver no se rompe si llega agrupado de otra forma.
static func entrada_clip(escena_id: String, indice_dialogo: int, tierra: String = "") -> Dictionary:
	var man := cargar_manifiesto()
	if not man.has(escena_id):
		return {}
	var lista = man[escena_id]
	var entradas: Array = []
	if lista is Array:
		entradas = lista
	elif lista is Dictionary:
		for valor in lista.values():
			entradas.append(valor)
	else:
		return {}
	for entrada in entradas:
		if not (entrada is Dictionary):
			continue
		if int(entrada.get("indice", -1)) != indice_dialogo:
			continue
		# Escena 03: la ceremonia en curso manda. Si la entrada
		# trae tierra y no coincide, no es su clip.
		if tierra != "" and entrada.has("tierra"):
			var tierra_entrada := String(entrada.get("tierra", ""))
			if tierra_entrada != "" and tierra_entrada != tierra:
				continue
		return entrada
	return {}


static func ruta_clip(escena_id: String, indice_dialogo: int, tierra: String = "") -> String:
	var entrada := entrada_clip(escena_id, indice_dialogo, tierra)
	if entrada.is_empty():
		return ""
	return String(entrada.get("archivo", ""))


# ------------------------------------------------------------------
# Carga de clips (con cache: cada MP3 se carga una sola vez).
# ------------------------------------------------------------------

func _clip(ruta: String) -> AudioStream:
	if _cache_clips.has(ruta):
		return _cache_clips[ruta]
	if not ResourceLoader.exists(ruta):
		push_warning("voz_cinematica.gd: clip de voz ausente: " + ruta)
		return null
	var recurso: Resource = load(ruta)
	if recurso == null or not (recurso is AudioStream):
		push_warning("voz_cinematica.gd: clip de voz no cargable como audio: " + ruta)
		return null
	_cache_clips[ruta] = recurso
	return recurso
