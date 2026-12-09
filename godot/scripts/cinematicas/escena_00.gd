# escena_00.gd
# Cinematica 0 — "Prologo: El linaje y el Imperio" (28 pasos, ver
# ../cinematicas/escena-00-prologo-el-reino-antiguo.md).
# Extiende base_cinematica.gd (mismo contrato que la escena 01).
# El guion paso 28 decia "→ Escena 1": sustituido por decision de
# Carlos (plan §1.3): prologo → mapa de Espana → cofre → carta.
# Sin class_name: se carga por ruta con preload().
extends "res://scripts/cinematicas/base_cinematica.gd"

const RETRATO_NAVI := "res://assets/knight_idle_down.png"

const RUTA_KNIGHT_IDLE_DOWN := "res://assets/knight_idle_down.png"
const RUTA_KNIGHT_WALK_DOWN := "res://assets/knight_walk_down.png"
const RUTA_KNIGHT_WALK_LEFT := "res://assets/knight_walk_left.png"
const RUTA_KNIGHT_WALK_RIGHT := "res://assets/knight_walk_right.png"
const RUTA_KNIGHT_WALK_UP := "res://assets/knight_walk_up.png"
const RUTA_KNIGHT_DEFEND_DOWN := "res://assets/knight_defend_down.png"
const RUTA_ROGUE_IDLE_DOWN := "res://assets/rogue_idle_down.png"
const RUTA_ROGUE_WALK_DOWN := "res://assets/rogue_walk_down.png"
const RUTA_ROGUE_WALK_LEFT := "res://assets/rogue_walk_left.png"
const RUTA_ROGUE_WALK_RIGHT := "res://assets/rogue_walk_right.png"
const RUTA_ROGUE_WALK_UP := "res://assets/rogue_walk_up.png"

# Centro geometrico del Gran Tablero (salon 24x13, tablero x7..16, y2..11).
const CENTRO_TABLERO := Vector2(384, 224)
const CENTRO_SALON := Vector2(384, 208)

var _maestros: Array = []


func _id_escena() -> String:
	return "escena_00"


func _guion() -> Array:
	return [
		{"tipo": "ESCENA", "escena": "salon", "duracion": 0.6},
		{"tipo": "CAMARA", "zoom": 1.7, "centro": CENTRO_SALON, "duracion": 2.0},
		{"tipo": "MUSICA", "accion": "subir"},
		{"tipo": "DIALOGO", "nombre": "Narrador", "retrato": "",
			"texto": "Hace mucho tiempo, el mundo era un solo Imperio: el Imperio del Tablero."},
		{"tipo": "PERSONAJE", "accion": "entrar_maestros", "duracion": 0.5},
		{"tipo": "DIALOGO", "nombre": "Narrador", "retrato": "",
			"texto": "No era un imperio de ejércitos, sino de jugadores. Ninguna disputa se resolvía con guerras: ni una frontera, ni una deuda, ni un trono."},
		{"tipo": "DIALOGO", "nombre": "Maestro del Consejo", "retrato": "",
			"texto": "Todo se decidía en el tablero, con sesenta y cuatro casillas y doce piezas por bando. Quien ganaba en el tablero, ganaba en la vida. Las damas no eran un juego: eran la ley."},
		{"tipo": "EFECTO", "efecto": "pergamino_abrir", "pos": Vector2(384, 176), "duracion": 0.9},
		{"tipo": "DIALOGO", "nombre": "Narrador", "retrato": "",
			"texto": "El Consejo de los Doce escribió las reglas y el hechizo que multiplica al luchador en doce copias, una por cada pieza."},
		{"tipo": "CAMARA", "zoom": 2.4, "centro": CENTRO_TABLERO, "duracion": 1.0},
		{"tipo": "DIALOGO", "nombre": "Narrador", "retrato": "",
			"texto": "Pero el Imperio no cayó por una guerra, sino por una discusión sobre las reglas."},
		{"tipo": "PERSONAJE", "accion": "dividir_maestros", "duracion": 0.5},
		{"tipo": "DIALOGO", "nombre": "Maestro del norte", "retrato": "",
			"texto": "Una ficha ha de poder capturar hacia atrás. Negarlo es negar el juego."},
		{"tipo": "DIALOGO", "nombre": "Maestro del sur", "retrato": "",
			"texto": "Jamás. Una ficha que retrocede traiciona su propio avance."},
		{"tipo": "EFECTO", "efecto": "atenuar_luz", "a": 0.45, "duracion": 1.0},
		{"tipo": "DIALOGO", "nombre": "Narrador", "retrato": "",
			"texto": "La fractura dividió el Imperio en tierras con leyes propias, pero un linaje de guardianes juró sostener el legado de generación en generación."},
		{"tipo": "CAMARA", "zoom": 1.7, "centro": CENTRO_SALON, "duracion": 1.5},
		{"tipo": "ESPERA", "duracion": 1.0},
		{"tipo": "PERSONAJE", "accion": "entrar_guardian", "duracion": 0.5},
		{"tipo": "DIALOGO", "nombre": "Guardián del Linaje", "retrato": RETRATO_NAVI,
			"texto": "Mientras viva nuestra sangre, las reglas no desaparecerán. Por eso sellé el hechizo en este pergamino: solo despertará con nuestra sangre."},
		{"tipo": "EFECTO", "efecto": "pergamino_uso", "pos": Vector2(208, 178),
			"circulo_pos": Vector2(208, 218), "circulo_escala": 2.2, "duracion": 2.6},
		{"tipo": "DIALOGO", "nombre": "Narrador", "retrato": "",
			"texto": "El linaje resistió de generación en generación hasta el abuelo de Navi, el último guardián, que murió protegiendo las reglas y dejó el pergamino aguardando a su nieto."},
		# Paso 23 del guion: fundido a negro (EFECTO, no CAMARA).
		{"tipo": "EFECTO", "efecto": "atenuar_luz", "a": 1.0, "duracion": 1.0},
		{"tipo": "ESCENA", "escena": "plaza", "duracion": 0.6},
		{"tipo": "CAMINAR", "quien": "navi",
			"ruta": [Vector2(80, 144), Vector2(336, 144), Vector2(336, 208)], "velocidad": 85.0},
		{"tipo": "DIALOGO", "nombre": "Narrador", "retrato": "",
			"texto": "En una aldea de España, un joven caballero guarda el recuerdo de su abuelo mientras la caja con su legado lo espera."},
		{"tipo": "TITULO", "duracion": 2.0},
		{"tipo": "ESPERA", "duracion": 2.0},
	]


func _titulo_textos() -> Array:
	return ["EL IMPERIO DEL TABLERO", "Prólogo — El linaje y el Imperio"]


func _nombre_fin() -> String:
	return "Fin del prólogo"


func _musica_id() -> String:
	return "internacional"


func _primera_subescena() -> String:
	return "salon"


func _construir_mundo(nombre: String) -> void:
	_maestros.clear()
	if nombre == "salon":
		_construir_salon(24, 13, 2, true)
		_poner_antorcha(1, 1)
		_poner_antorcha(22, 1)
		_poner_antorcha(1, 11)
		_poner_antorcha(22, 11)
		# Los doce maestros del Consejo: seis caballeros y seis
		# picaros, en dos ordenes. Empiezan en los bordes, invisibles;
		# el paso 5 los hace entrar hasta el tablero.
		for i in range(6):
			var es_caballero: bool = i % 2 == 0
			var id_n: String = "maestro_norte_%d" % i
			_maestros.append({
				"nombre": id_n, "caballero": es_caballero,
				"inicio": Vector2i(1 + i, 1), "final": Vector2i(7 + i, 1),
				"lado": "norte",
			})
			_registrar_maestro(id_n, es_caballero, Vector2i(1 + i, 1))
			var id_s: String = "maestro_sur_%d" % i
			_maestros.append({
				"nombre": id_s, "caballero": not es_caballero,
				"inicio": Vector2i(17 + i, 12), "final": Vector2i(11 + i, 12),
				"lado": "sur",
			})
			_registrar_maestro(id_s, not es_caballero, Vector2i(17 + i, 12))
		# El Guardian del Linaje: entra por el oeste en el paso 19.
		var frames_g: Dictionary = {
			"idle": _crear_frames(RUTA_KNIGHT_IDLE_DOWN, 4, 32, 32, "idle", 5.0, true),
			"caminar": {
				"abajo": _crear_frames(RUTA_KNIGHT_WALK_DOWN, 6, 32, 32, "caminar", 8.0, true),
				"arriba": _crear_frames(RUTA_KNIGHT_WALK_UP, 6, 32, 32, "caminar", 8.0, true),
				"izquierda": _crear_frames(RUTA_KNIGHT_WALK_LEFT, 6, 32, 32, "caminar", 8.0, true),
				"derecha": _crear_frames(RUTA_KNIGHT_WALK_RIGHT, 6, 32, 32, "caminar", 8.0, true),
			},
			"defender": _crear_frames(RUTA_KNIGHT_DEFEND_DOWN, 5, 32, 32, "defender", 4.0, true),
		}
		_registrar_personaje("guardian", frames_g, Vector2(16, 208),
			1.0, Color(1, 1, 1, 0))
	elif nombre == "plaza":
		# La misma plaza de la escena 01, pero de manana (velo claro).
		_construir_plaza(Color(1.0, 0.95, 0.85, 0.10))
		var frames_n: Dictionary = {
			"idle": _crear_frames(RUTA_KNIGHT_IDLE_DOWN, 4, 32, 32, "idle", 5.0, true),
			"caminar": {
				"abajo": _crear_frames(RUTA_KNIGHT_WALK_DOWN, 6, 32, 32, "caminar", 8.0, true),
				"derecha": _crear_frames(RUTA_KNIGHT_WALK_RIGHT, 6, 32, 32, "caminar", 8.0, true),
			},
		}
		_registrar_personaje("navi", frames_n, Vector2(80, 144))


func _registrar_maestro(nombre: String, es_caballero: bool, casilla: Vector2i) -> void:
	var idle_ruta: String = RUTA_KNIGHT_IDLE_DOWN if es_caballero else RUTA_ROGUE_IDLE_DOWN
	var walk_down: String = RUTA_KNIGHT_WALK_DOWN if es_caballero else RUTA_ROGUE_WALK_DOWN
	var walk_left: String = RUTA_KNIGHT_WALK_LEFT if es_caballero else RUTA_ROGUE_WALK_LEFT
	var walk_right: String = RUTA_KNIGHT_WALK_RIGHT if es_caballero else RUTA_ROGUE_WALK_RIGHT
	var walk_up: String = RUTA_KNIGHT_WALK_UP if es_caballero else RUTA_ROGUE_WALK_UP
	var frames: Dictionary = {
		"idle": _crear_frames(idle_ruta, 4, 32, 32, "idle", 5.0, true),
		"caminar": {
			"abajo": _crear_frames(walk_down, 6, 32, 32, "caminar", 8.0, true),
			"arriba": _crear_frames(walk_up, 6, 32, 32, "caminar", 8.0, true),
			"izquierda": _crear_frames(walk_left, 6, 32, 32, "caminar", 8.0, true),
			"derecha": _crear_frames(walk_right, 6, 32, 32, "caminar", 8.0, true),
		},
	}
	_registrar_personaje(nombre, frames, _centro_casilla(casilla.x, casilla.y),
		1.0, Color(1, 1, 1, 0))


func _caminar_maestro(nombre: String, hasta: Vector2, gen: int) -> void:
	var sprite: AnimatedSprite2D = _personajes.get(nombre)
	if sprite == null:
		return
	var direccion: Vector2 = (hasta - sprite.position).normalized()
	sprite.sprite_frames = _frames_caminar(nombre, direccion)
	sprite.play("caminar")
	var duracion: float = sprite.position.distance_to(hasta) / 85.0
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(sprite, "position", hasta, duracion).set_trans(Tween.TRANS_LINEAR)
	tween.tween_property(sprite, "modulate:a", 1.0, 0.6)
	await _esperar(duracion, gen)
	if gen != _generacion:
		return
	_poner_frames(nombre, "idle")


func _accion_personaje_propia(paso: Dictionary, gen: int) -> void:
	match String(paso.get("accion", "")):
		"entrar_maestros":
			# Los doce entran a la vez desde los bordes hasta el
			# tablero (norte a su fila, sur a la suya). 6 casillas
			# a 85 px/s son ~2,3 s: se espera a que lleguen.
			for m in _maestros:
				_caminar_maestro(String(m["nombre"]),
					_centro_casilla(int((m["final"] as Vector2i).x), int((m["final"] as Vector2i).y)), gen)
			await _esperar(2.4, gen)
		"dividir_maestros":
			# Norte vuelve a su inicio (a la izquierda) y sur al
			# suyo (a la derecha): ya no se miran.
			for m in _maestros:
				var destino: Vector2i = m["inicio"]
				_caminar_maestro(String(m["nombre"]),
					_centro_casilla(destino.x, destino.y), gen)
			await _esperar(2.4, gen)
		"entrar_guardian":
			var guardian: AnimatedSprite2D = _personajes.get("guardian")
			if guardian != null:
				var destino := Vector2(208, 208)
				var direccion: Vector2 = (destino - guardian.position).normalized()
				guardian.sprite_frames = _frames_caminar("guardian", direccion)
				guardian.play("caminar")
				var duracion: float = guardian.position.distance_to(destino) / 85.0
				var tween := create_tween()
				tween.set_parallel(true)
				tween.tween_property(guardian, "position", destino, duracion).set_trans(Tween.TRANS_LINEAR)
				tween.tween_property(guardian, "modulate:a", 1.0, 0.6)
				await _esperar(duracion, gen)
				if gen != _generacion:
					return
				_poner_frames("guardian", "defender")


func _al_terminar_integrado() -> void:
	# Primer guardado de la historia nueva: si se empezo con un
	# guardado viejo en disco, se parte de los valores por defecto
	# (si no, resucitarian medallas y regiones borradas, plan §2.1.1).
	EstadoJuego.prologo_visto = true
	if _saltado:
		EstadoJuego.prologo_saltado = true
	var datos: Dictionary = Guardado.datos_por_defecto() if EstadoJuego.nueva_historia else Guardado.cargar()
	if EstadoJuego.nueva_historia:
		EstadoJuego.limpiar_nueva_historia()
	datos["prologo_visto"] = true
	if _saltado:
		datos["prologo_saltado"] = true
	Guardado.guardar(datos)
	EstadoJuego.region_destino = "espana"
	get_tree().change_scene_to_file("res://escenas/mapa_region.tscn")
