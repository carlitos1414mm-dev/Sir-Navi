# audio.gd
# Audio sintetizado por codigo para "Damas RPG" (Godot 4.3, GL Compatibility).
#
# TODO el audio se genera en tiempo de ejecucion como AudioStreamWAV
# (ondas senoidales + armonicos + ruido filtrado). NO hay archivos .wav
# sueltos ni muestras con licencia que verificar: nada que descargar,
# nada que importar, nada que pueda fallar en el telefono por un
# .import perdido. Es la misma tecnica usada en La Viuda.
#
# Uso (el coordinador anade este script como nodo hijo de la escena):
#   const AudioScript = preload("res://scripts/audio.gd")
#   var _audio: Node
#   _audio = AudioScript.new()
#   _audio.name = "Audio"
#   add_child(_audio)
#   _audio.reproducir("captura")
#   _audio.musica_tierra("rusia")
#   _audio.silenciar(true)
#
# Interfaz:
#   reproducir(nombre)      : "mover", "captura", "multisalto",
#                             "coronacion", "victoria", "derrota",
#                             "clic", "error".
#   musica_tierra(id)       : motivo en bucle de la tierra
#                             ("espana", "rusia", "italia", "brasil",
#                             "internacional"). Cambiar de tierra cambia
#                             el motivo; llamar con la misma no reinicia.
#   parar_musica()          : detiene el motivo (sin olvidar la tierra).
#   silenciar(si)           : true apaga efectos y musica; false los
#                             devuelve (la musica vuelve donde estaba).
#   esta_silenciado()       : bool.
#   musica_actual()         : id de la tierra que suena ("" si ninguna).
#   generar_efecto(nombre)  : AudioStreamWAV del efecto (para pruebas).
#   generar_musica(id)      : AudioStreamWAV del motivo (para pruebas).
#   duracion_efecto(nombre) / duracion_musica(id): segundos.
extends Node

# Mezcla a 22050 Hz, mono, 16 bits: suficiente para tonos y motivos,
# la mitad de memoria que 44100 Hz y sin diferencia audible aqui.
const MIX := 22050

const EFECTOS := ["mover", "captura", "multisalto", "coronacion", "victoria", "derrota", "clic", "error"]
const TIERRAS := ["espana", "rusia", "italia", "brasil", "internacional"]

# Volumen moderado: la musica queda de fondo y los efectos se oyen
# sin taparla. El telefono del jugador manda en el volumen final.
const VOLUMEN_EFECTOS_DB := -8.0
const VOLUMEN_MUSICA_DB := -14.0

var _jugador_efectos: AudioStreamPlayer
var _jugador_musica: AudioStreamPlayer
var _silenciado := false
var _musica_actual := ""
var _cache_efectos := {}
var _cache_musica := {}


func _ready() -> void:
	_asegurar_jugadores()


func _asegurar_jugadores() -> void:
	# Los jugadores se crean aqui y no solo en _ready(): si alguien
	# llama a reproducir() antes de que el nodo entre en el arbol
	# (por ejemplo, desde el _init() de una prueba headless), _ready()
	# aun no ha corrido y los jugadores serian nulos.
	if _jugador_efectos == null:
		_jugador_efectos = AudioStreamPlayer.new()
		_jugador_efectos.name = "Efectos"
		_jugador_efectos.volume_db = VOLUMEN_EFECTOS_DB
		add_child(_jugador_efectos)
	if _jugador_musica == null:
		_jugador_musica = AudioStreamPlayer.new()
		_jugador_musica.name = "Musica"
		_jugador_musica.volume_db = VOLUMEN_MUSICA_DB
		add_child(_jugador_musica)


# ---------------------------------------------------------------------------
# Interfaz publica.
# ---------------------------------------------------------------------------

func reproducir(nombre: String) -> void:
	if _silenciado:
		return
	if not EFECTOS.has(nombre):
		push_warning("audio.gd: efecto desconocido: " + nombre)
		return
	_asegurar_jugadores()
	_jugador_efectos.stream = _efecto(nombre)
	_jugador_efectos.play()


func musica_tierra(id_tierra: String) -> void:
	if not TIERRAS.has(id_tierra):
		push_warning("audio.gd: tierra desconocida: " + id_tierra)
		return
	_asegurar_jugadores()
	if _musica_actual == id_tierra and _jugador_musica.playing:
		return
	_musica_actual = id_tierra
	_jugador_musica.stream = _musica(id_tierra)
	if not _silenciado:
		_jugador_musica.play()


func parar_musica() -> void:
	_asegurar_jugadores()
	_jugador_musica.stop()


func silenciar(si: bool) -> void:
	_silenciado = si
	_asegurar_jugadores()
	if si:
		_jugador_efectos.stop()
		_jugador_musica.stop()
	elif _musica_actual != "":
		_jugador_musica.play()


func esta_silenciado() -> bool:
	return _silenciado


func musica_actual() -> String:
	return _musica_actual


# ---------------------------------------------------------------------------
# Generacion (con cache: cada sonido se sintetiza una sola vez).
# ---------------------------------------------------------------------------

func _efecto(nombre: String) -> AudioStreamWAV:
	return generar_efecto(nombre)


func _musica(id_tierra: String) -> AudioStreamWAV:
	return generar_musica(id_tierra)


# generar_efecto/generar_musica son publicos para las pruebas y usan la
# misma cache que reproducir()/musica_tierra(): cada sonido se
# sintetiza una sola vez y las llamadas siguientes devuelven el mismo
# AudioStreamWAV.
func generar_efecto(nombre: String) -> AudioStreamWAV:
	if _cache_efectos.has(nombre):
		return _cache_efectos[nombre]
	var flujo: AudioStreamWAV = _sintetizar_efecto(nombre)
	_cache_efectos[nombre] = flujo
	return flujo


func generar_musica(id_tierra: String) -> AudioStreamWAV:
	if _cache_musica.has(id_tierra):
		return _cache_musica[id_tierra]
	var flujo: AudioStreamWAV = _sintetizar_musica(id_tierra)
	_cache_musica[id_tierra] = flujo
	return flujo


func _sintetizar_efecto(nombre: String) -> AudioStreamWAV:
	match nombre:
		"mover":
			# Golpe corto de madera: ruido grave + tono 160 Hz.
			var buf := _buffer(0.14)
			_mezclar_ruido(buf, 0.0, 0.06, 0.9, 0.25)
			_mezclar_tono(buf, 0.0, 0.09, 160.0, 0.5, 0.6)
			return _a_wav(buf, false)
		"captura":
			# Golpe mas fuerte: ruido + tono 90 Hz + campanita 620 Hz.
			var buf := _buffer(0.32)
			_mezclar_ruido(buf, 0.0, 0.10, 1.0, 0.2)
			_mezclar_tono(buf, 0.0, 0.20, 90.0, 0.9, 0.5)
			_mezclar_tono(buf, 0.05, 0.14, 620.0, 0.35, 0.8)
			return _a_wav(buf, false)
		"multisalto":
			# Tres golpes ascendentes: la cadena de capturas.
			var buf := _buffer(0.5)
			_mezclar_ruido(buf, 0.0, 0.07, 0.9, 0.2)
			_mezclar_tono(buf, 0.0, 0.10, 520.0, 0.5, 0.7)
			_mezclar_tono(buf, 0.11, 0.10, 660.0, 0.5, 0.7)
			_mezclar_tono(buf, 0.22, 0.16, 880.0, 0.55, 0.7)
			return _a_wav(buf, false)
		"coronacion":
			# Arpegio ascendente con brillo: Do Mi Sol Do agudo.
			var buf := _buffer(0.75)
			_mezclar_tono(buf, 0.0, 0.16, 523.25, 0.5, 0.7)
			_mezclar_tono(buf, 0.12, 0.16, 659.25, 0.5, 0.7)
			_mezclar_tono(buf, 0.24, 0.16, 783.99, 0.5, 0.7)
			_mezclar_tono(buf, 0.36, 0.34, 1046.5, 0.55, 0.7)
			_mezclar_tono(buf, 0.36, 0.34, 1568.0, 0.12, 0.9)
			return _a_wav(buf, false)
		"victoria":
			# Fanfarria mayor: Do Mi Sol Do + acorde final.
			var buf := _buffer(1.5)
			_mezclar_tono(buf, 0.0, 0.22, 261.63, 0.5, 0.7)
			_mezclar_tono(buf, 0.22, 0.22, 329.63, 0.5, 0.7)
			_mezclar_tono(buf, 0.44, 0.22, 392.0, 0.5, 0.7)
			_mezclar_tono(buf, 0.66, 0.30, 523.25, 0.55, 0.7)
			_mezclar_tono(buf, 0.96, 0.5, 261.63, 0.4, 0.7)
			_mezclar_tono(buf, 0.96, 0.5, 329.63, 0.4, 0.7)
			_mezclar_tono(buf, 0.96, 0.5, 392.0, 0.4, 0.7)
			_mezclar_tono(buf, 0.96, 0.5, 523.25, 0.45, 0.7)
			return _a_wav(buf, false)
		"derrota":
			# Descenso menor y lento: La Sol Fa Re.
			var buf := _buffer(1.2)
			_mezclar_tono(buf, 0.0, 0.28, 220.0, 0.5, 0.6)
			_mezclar_tono(buf, 0.28, 0.28, 196.0, 0.5, 0.6)
			_mezclar_tono(buf, 0.56, 0.28, 174.61, 0.5, 0.6)
			_mezclar_tono(buf, 0.84, 0.34, 146.83, 0.55, 0.6)
			return _a_wav(buf, false)
		"clic":
			# Blip corto de boton.
			var buf := _buffer(0.07)
			_mezclar_tono(buf, 0.0, 0.06, 880.0, 0.4, 0.9)
			return _a_wav(buf, false)
		"error":
			# Zumbido grave en dos pulsos: jugada no valida.
			var buf := _buffer(0.3)
			_mezclar_tono(buf, 0.0, 0.12, 110.0, 0.55, 0.4)
			_mezclar_tono(buf, 0.0, 0.12, 165.0, 0.25, 0.4)
			_mezclar_tono(buf, 0.15, 0.12, 110.0, 0.55, 0.4)
			_mezclar_tono(buf, 0.15, 0.12, 165.0, 0.25, 0.4)
			return _a_wav(buf, false)
	push_warning("audio.gd: efecto desconocido: " + nombre)
	return _a_wav(_buffer(0.1), false)


func _sintetizar_musica(id_tierra: String) -> AudioStreamWAV:
	var motivo: Dictionary = _motivo(id_tierra)
	var bpm: float = float(motivo["bpm"])
	var notas: Array = motivo["notas"]
	var bajo: Array = motivo["bajo"]
	var percusion: bool = bool(motivo["percusion"])
	var pulso: float = 60.0 / bpm
	var dur_total := 0.0
	for nota in notas:
		dur_total += float(nota[1]) * pulso
	var buf := _buffer(dur_total + 0.3)
	# Melodia: seno + segundo armonico, envolvente suave.
	var t := 0.0
	for nota in notas:
		var frec: float = _midi_a_frec(int(nota[0]))
		var dur: float = float(nota[1]) * pulso
		_mezclar_tono(buf, t, dur, frec, 0.42, 0.55)
		t += dur
	# Bajo: una nota por compas (4 pulsos), mas grave y mas suave.
	t = 0.0
	for nota_bajo in bajo:
		var frec_bajo: float = _midi_a_frec(int(nota_bajo[0]))
		var dur_bajo: float = float(nota_bajo[1]) * pulso
		_mezclar_tono(buf, t, dur_bajo, frec_bajo, 0.30, 0.4)
		t += dur_bajo
	# Percusion suave (solo Brasil): golpecitos de ruido en los
	# contratiempos, como palmas lejanas.
	if percusion:
		var tp := pulso * 0.5
		while tp < dur_total:
			_mezclar_ruido(buf, tp, 0.05, 0.22, 0.6)
			tp += pulso
	return _a_wav(buf, true)


# ---------------------------------------------------------------------------
# Motivos por tierra. "notas": Array de [nota_midi, pulsos].
# "bajo": Array de [nota_midi, pulsos] (un compas = 4 pulsos).
# La suma de pulsos de "notas" y de "bajo" debe coincidir.
# ---------------------------------------------------------------------------

func _motivo(id_tierra: String) -> Dictionary:
	match id_tierra:
		"espana":
			# Aire de plaza alegre: modo mayor, ritmo vivo (132 bpm),
			# melodia que sube y baja como un pasodoble de pueblo.
			return {
				"bpm": 132.0,
				"notas": [[64, 0.5], [67, 0.5], [69, 1.0], [71, 0.5], [69, 0.5], [67, 1.0], [64, 0.5], [62, 0.5], [64, 1.0], [67, 0.5], [69, 0.5], [71, 1.0], [72, 0.5], [71, 0.5], [69, 1.0], [67, 1.0], [64, 0.5], [67, 0.5], [69, 1.0], [71, 0.5], [69, 0.5], [67, 1.0], [71, 0.5], [69, 0.5], [67, 1.0], [64, 2.0]],
				"bajo": [[45, 4.0], [40, 4.0], [45, 4.0], [40, 4.0], [45, 4.0], [40, 4.0]],
				"percusion": false,
			}
		"rusia":
			# Frio y lento (72 bpm): menor, notas largas, como un canto
			# junto al fuego en la aldea nevada.
			return {
				"bpm": 72.0,
				"notas": [[57, 2.0], [60, 1.0], [64, 1.0], [62, 2.0], [60, 1.0], [57, 2.0], [55, 1.0], [57, 1.0], [60, 2.0], [64, 2.0], [65, 1.0], [64, 1.0], [62, 2.0], [60, 2.0]],
				"bajo": [[33, 4.0], [33, 4.0], [36, 4.0], [36, 4.0], [33, 4.0], [36, 4.0]],
				"percusion": false,
			}
		"italia":
			# Ceremonial (96 bpm): arpegios mayores de Do, paso solemne
			# de procesion entre columnas.
			return {
				"bpm": 96.0,
				"notas": [[60, 1.0], [64, 1.0], [67, 1.0], [72, 1.0], [71, 1.0], [67, 1.0], [64, 1.0], [60, 1.0], [65, 1.0], [69, 1.0], [72, 1.0], [69, 1.0], [67, 1.0], [65, 1.0], [64, 2.0], [67, 2.0]],
				"bajo": [[36, 4.0], [36, 4.0], [41, 4.0], [36, 4.0], [43, 4.0]],
				"percusion": false,
			}
		"brasil":
			# Ritmo alegre (120 bpm): pentatonica mayor con sincopa y
			# palmas suaves en los contratiempos.
			return {
				"bpm": 120.0,
				"notas": [[60, 0.5], [64, 0.5], [67, 0.5], [69, 0.5], [72, 1.0], [69, 0.5], [67, 0.5], [64, 0.5], [60, 0.5], [62, 0.5], [64, 0.5], [67, 1.0], [69, 0.5], [67, 0.5], [64, 1.0], [60, 1.0], [67, 0.5], [69, 0.5], [72, 1.0], [69, 0.5], [67, 0.5], [64, 1.0], [67, 1.0], [60, 2.0]],
				"bajo": [[36, 4.0], [36, 4.0], [41, 4.0], [36, 4.0], [41, 4.0]],
				"percusion": true,
			}
		"internacional":
			# Solemne (84 bpm): graves de arena y fanfarria alta al
			# final, el himno del campeonato mundial.
			return {
				"bpm": 84.0,
				"notas": [[48, 2.0], [55, 1.0], [60, 1.0], [64, 2.0], [67, 1.0], [64, 1.0], [60, 2.0], [55, 2.0], [53, 1.0], [57, 1.0], [60, 2.0], [64, 2.0], [67, 2.0], [72, 2.0]],
				"bajo": [[36, 4.0], [36, 4.0], [41, 4.0], [36, 4.0], [41, 4.0], [36, 4.0]],
				"percusion": false,
			}
	return _motivo("espana")


# ---------------------------------------------------------------------------
# Sintesis. Todo en float (-1..1) y al final se pasa a 16 bits.
# ---------------------------------------------------------------------------

func duracion_efecto(nombre: String) -> float:
	if not EFECTOS.has(nombre):
		return 0.0
	return _efecto(nombre).get_length()


func duracion_musica(id_tierra: String) -> float:
	if not TIERRAS.has(id_tierra):
		return 0.0
	return _musica(id_tierra).get_length()


func _midi_a_frec(midi: int) -> float:
	return 440.0 * pow(2.0, float(midi - 69) / 12.0)


func _buffer(segundos: float) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(int(segundos * float(MIX)) + 1)
	return buf


func _mezclar_tono(buf: PackedFloat32Array, inicio: float, dur: float, frec: float, vol: float, brillo: float) -> void:
	# Seno + segundo armonico ("brillo" controla cuanto del segundo).
	# Envolvente: ataque rapido, caida suave hasta el final de la nota.
	var i0: int = int(inicio * float(MIX))
	var n: int = int(dur * float(MIX))
	var ataque: float = 0.012
	for i in range(n):
		var idx: int = i0 + i
		if idx < 0 or idx >= buf.size():
			continue
		var t: float = float(i) / float(MIX)
		var env: float = minf(t / ataque, 1.0) * pow(1.0 - float(i) / float(n), 1.4)
		var fase: float = TAU * frec * t
		var muestra: float = sin(fase) + brillo * 0.5 * sin(fase * 2.0)
		buf[idx] += vol * env * muestra * 0.7


func _mezclar_ruido(buf: PackedFloat32Array, inicio: float, dur: float, vol: float, agudo: float) -> void:
	# Ruido con filtro paso-bajo de un polo ("agudo" 0 = grave, 1 =
	# brillante) y caida exponencial: sirve de golpe y de percusion.
	var i0: int = int(inicio * float(MIX))
	var n: int = int(dur * float(MIX))
	var filtrado := 0.0
	var alfa: float = clampf(agudo, 0.05, 1.0)
	for i in range(n):
		var idx: int = i0 + i
		if idx < 0 or idx >= buf.size():
			continue
		var crudo: float = randf() * 2.0 - 1.0
		filtrado += alfa * (crudo - filtrado)
		var env: float = pow(1.0 - float(i) / float(n), 2.0)
		buf[idx] += vol * env * filtrado


func _a_wav(buf: PackedFloat32Array, en_bucle: bool) -> AudioStreamWAV:
	var datos := PackedByteArray()
	datos.resize(buf.size() * 2)
	for i in range(buf.size()):
		var v: int = int(clampf(buf[i], -1.0, 1.0) * 32767.0)
		datos.encode_s16(i * 2, v)
	var flujo := AudioStreamWAV.new()
	flujo.format = AudioStreamWAV.FORMAT_16_BITS
	flujo.mix_rate = MIX
	flujo.stereo = false
	flujo.data = datos
	if en_bucle:
		flujo.loop_mode = AudioStreamWAV.LOOP_FORWARD
		flujo.loop_begin = 0
		flujo.loop_end = buf.size()
	return flujo
