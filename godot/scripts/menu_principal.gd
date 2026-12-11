# menu_principal.gd
# Menu principal del RPG de damas (v0.2.1). El juego arranca aqui,
# no directo en el tablero: titulo, tres opciones claras y el
# resumen del guardado si existe.
# - Nueva partida: empieza la historia desde el principio (intro de
#   Sir Navi, guardado nuevo). Si ya existe un guardado, pide
#   confirmacion en un modal con el foco en Cancelar, y el borrado es
#   DIFERIDO: el archivo viejo no se toca hasta que la partida nueva
#   se guarde por primera vez (EstadoJuego.nueva_historia; main.gd
#   arranca con los valores por defecto en memoria).
# - Cargar partida: carga el guardado y abre el minimapa (o la intro
#   si la historia nunca se empezo). Sin guardado, deshabilitada en
#   gris con "(sin partida guardada)".
# - Modo libre (arcade): sin historia ni progreso; se escoge TIERRA
#   (con su tamano de tablero) y DIFICULTAD (entrenador o jefe) y el
#   boton JUGAR abre el tablero directo (combate "arcade": main.gd
#   no escribe progreso al ganar).
# Fondo: la escena del mundo (mapa-mundo.png, tiles del juego), no
# color plano. Sin class_name: se carga con preload() por ruta.
extends Control

const Guardado = preload("res://scripts/guardado.gd")
const Datos = preload("res://scripts/regiones_datos.gd")
const DatosDialogos = preload("res://datos/dialogos_datos.gd")
const EstadoJuego = preload("res://scripts/estado_juego.gd")
const Minimapa = preload("res://scripts/minimapa.gd")
const Idioma = preload("res://scripts/idioma.gd")

const COLOR_TITULO := Color(1.0, 0.85, 0.4)
const COLOR_TEXTO := Color(1.0, 0.96, 0.85)
const COLOR_DORADO := Color(0.85, 0.72, 0.35)

const TAMANO_TABLERO := {"espana": 8, "rusia": 8, "italia": 8, "brasil": 8, "internacional": 10}

var _datos := {}
var _hay_guardado := false
var _minimapa: Control = null

var _boton_nueva: Button
var _boton_cargar: Button
var _boton_libre: Button
var _fila_idioma: HBoxContainer
var _boton_es: Button
var _boton_en: Button
var _subtitulo: Label
var _etiqueta_pie: Label
var _etiqueta_resumen: Label
var _panel_libre: PanelContainer
var _titulo_libre: Label
var _etiqueta_tierra: Label
var _etiqueta_dificultad: Label
var _nota_libre: Label
var _boton_jugar_libre: Button
var _boton_volver_libre: Button
var _selector_tierra: OptionButton
var _selector_dificultad: OptionButton
var _modal: PanelContainer
var _titulo_modal: Label
var _texto_modal: Label
var _boton_borrar_modal: Button
var _boton_cancelar: Button


func _ready() -> void:
	Idioma.inicializar()
	_datos = Guardado.cargar()
	_hay_guardado = _existe_guardado(_datos)
	_construir()
	_actualizar_layout()
	get_viewport().size_changed.connect(_actualizar_layout)


# Hay partida guardada si existe el archivo Y tiene algun progreso
# (historia empezada, medallas, victorias o regiones desbloqueadas).
func _existe_guardado(datos: Dictionary) -> bool:
	if not FileAccess.file_exists(Guardado.RUTA_GUARDADO):
		return false
	if bool(datos.get("intro_vista", false)):
		return true
	# v0.2.3: una partida que solo ha visto el prologo (y entrado
	# en Espana, sin medallas ni victorias) tambien es un guardado:
	# sin esto Cargar quedaba deshabilitada y la historia se perdia.
	if bool(datos.get("prologo_visto", false)):
		return true
	if bool(datos.get("carta_vista", false)):
		return true
	if not (datos.get("medallas", PackedStringArray()) as PackedStringArray).is_empty():
		return true
	if not (datos.get("jefes_vencidos", PackedStringArray()) as PackedStringArray).is_empty():
		return true
	if not (datos.get("entrenadores_vencidos", PackedStringArray()) as PackedStringArray).is_empty():
		return true
	if (datos.get("regiones_desbloqueadas", PackedStringArray()) as PackedStringArray).size() > 1:
		return true
	return String(datos.get("ultima_region", "espana")) != "espana"


func _construir() -> void:
	# Fondo: la escena del mundo con los tiles del juego.
	var fondo := TextureRect.new()
	fondo.texture = load("res://assets/mapa_mundo.png")
	fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fondo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var velo := ColorRect.new()
	velo.color = Color(0, 0, 0, 0.55)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(velo)

	var titulo := Label.new()
	titulo.name = "Titulo"
	titulo.text = "SIR NAVI"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 76)
	titulo.add_theme_color_override("font_color", COLOR_TITULO)
	titulo.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	titulo.add_theme_constant_override("outline_size", 12)
	add_child(titulo)

	var subtitulo := Label.new()
	_subtitulo = subtitulo
	subtitulo.name = "Subtitulo"
	subtitulo.text = Idioma.T("EL IMPERIO DEL TABLERO")
	subtitulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitulo.add_theme_font_size_override("font_size", 28)
	subtitulo.add_theme_color_override("font_color", COLOR_TEXTO)
	subtitulo.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	subtitulo.add_theme_constant_override("outline_size", 8)
	add_child(subtitulo)

	# Beta 1: etiqueta pequena bajo el titulo, mismo dorado del menu.
	var version_beta := Label.new()
	version_beta.name = "VersionBeta"
	version_beta.text = "Beta 1"
	version_beta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	version_beta.add_theme_font_size_override("font_size", 18)
	version_beta.add_theme_color_override("font_color", COLOR_TITULO)
	version_beta.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	version_beta.add_theme_constant_override("outline_size", 6)
	add_child(version_beta)

	_boton_nueva = _crear_boton(Idioma.T("Nueva partida"))
	_boton_nueva.pressed.connect(_al_nueva_partida)
	add_child(_boton_nueva)

	_boton_cargar = _crear_boton(Idioma.T("Cargar partida"))
	_boton_cargar.pressed.connect(_al_cargar_partida)
	if not _hay_guardado:
		_boton_cargar.disabled = true
		_boton_cargar.text = Idioma.T("Cargar partida (sin partida guardada)")
	add_child(_boton_cargar)

	_boton_libre = _crear_boton(Idioma.T("Modo libre"))
	_boton_libre.pressed.connect(_al_modo_libre)
	add_child(_boton_libre)

	# Selector de idioma: dos botones con el nombre de cada idioma
	# (se leen igual en ambos idiomas), visible sin entrar en submenús.
	# El botón del idioma activo va deshabilitado. Al pulsar cambia el
	# idioma, lo guarda y redibuja el menú en el acto.
	_fila_idioma = HBoxContainer.new()
	_fila_idioma.add_theme_constant_override("separation", 16)
	add_child(_fila_idioma)
	_boton_es = Button.new()
	_boton_es.text = Idioma.T("Español")
	_boton_es.add_theme_font_size_override("font_size", 28)
	_boton_es.custom_minimum_size = Vector2(232, 56)
	_boton_es.pressed.connect(_al_idioma_es)
	_fila_idioma.add_child(_boton_es)
	_boton_en = Button.new()
	_boton_en.text = Idioma.T("English")
	_boton_en.add_theme_font_size_override("font_size", 28)
	_boton_en.custom_minimum_size = Vector2(232, 56)
	_boton_en.pressed.connect(_al_idioma_en)
	_fila_idioma.add_child(_boton_en)
	_actualizar_botones_idioma()

	_etiqueta_resumen = Label.new()
	_etiqueta_resumen.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_etiqueta_resumen.add_theme_font_size_override("font_size", 20)
	_etiqueta_resumen.add_theme_color_override("font_color", COLOR_TEXTO)
	_etiqueta_resumen.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_etiqueta_resumen.add_theme_constant_override("outline_size", 6)
	if _hay_guardado:
		_etiqueta_resumen.text = _resumen_guardado()
	add_child(_etiqueta_resumen)

	var pie := Label.new()
	_etiqueta_pie = pie
	pie.name = "Pie"
	pie.text = Idioma.T("Toca una opción o usa las flechas · Enter para confirmar")
	pie.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pie.add_theme_font_size_override("font_size", 18)
	pie.add_theme_color_override("font_color", Color(0.8, 0.78, 0.7))
	pie.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	pie.add_theme_constant_override("outline_size", 6)
	add_child(pie)

	# Derechos al pie, en letra pequena, sin tapar los controles.
	var pie_derechos := Label.new()
	pie_derechos.name = "PieDerechos"
	pie_derechos.text = "© 2026 Carlos Macías — Todos los derechos reservados"
	pie_derechos.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pie_derechos.add_theme_font_size_override("font_size", 14)
	pie_derechos.add_theme_color_override("font_color", Color(0.8, 0.78, 0.7))
	pie_derechos.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	pie_derechos.add_theme_constant_override("outline_size", 6)
	add_child(pie_derechos)

	_construir_panel_libre()
	_construir_modal()
	_boton_nueva.grab_focus()


func _resumen_guardado() -> String:
	var regiones: int = (_datos.get("regiones_desbloqueadas", PackedStringArray()) as PackedStringArray).size()
	var medallas: int = (_datos.get("medallas", PackedStringArray()) as PackedStringArray).size()
	var entrenadores: int = (_datos.get("entrenadores_vencidos", PackedStringArray()) as PackedStringArray).size()
	return Idioma.T("Partida guardada: %d/5 regiones · %d medallas · %d entrenadores vencidos · Última: %s", [
		regiones, medallas, entrenadores,
		Idioma.T(DatosDialogos.nombre_region(String(_datos.get("ultima_region", "espana"))))])


func _crear_boton(texto: String) -> Button:
	var boton := Button.new()
	boton.text = texto
	boton.add_theme_font_size_override("font_size", 28)
	boton.custom_minimum_size = Vector2(480, 64)
	boton.size = Vector2(480, 64)
	return boton


func _actualizar_layout() -> void:
	var vp: Vector2 = get_viewport_rect().size
	for hijo in get_children():
		if hijo.name == "Titulo":
			hijo.position = Vector2(0, 72)
			hijo.size = Vector2(vp.x, 96)
		elif hijo.name == "VersionBeta":
			# Bajo el titulo, antes del subtitulo.
			hijo.position = Vector2(0, 168)
			hijo.size = Vector2(vp.x, 28)
		elif hijo.name == "Subtitulo":
			hijo.position = Vector2(0, 198)
			hijo.size = Vector2(vp.x, 40)
		elif hijo.name == "Pie":
			# Mas arriba que antes: el pie de derechos va debajo y
			# la fuente tiene ascenso/descenso grandes (la caja de
			# una linea de 18 px mide 54 px); asi ni la cola de la
			# "p" de "opción" roza la linea de derechos.
			hijo.position = Vector2(0, vp.y - 92)
			hijo.size = Vector2(vp.x, 30)
		elif hijo.name == "PieDerechos":
			hijo.position = Vector2(0, vp.y - 34)
			hijo.size = Vector2(vp.x, 24)
	var y := 260.0
	for boton in [_boton_nueva, _boton_cargar, _boton_libre]:
		boton.position = Vector2((vp.x - 480) / 2, y)
		boton.size = Vector2(480, 64)
		y += 84.0
	# Selector de idioma: cuarto botón, visible sin submenús.
	_fila_idioma.position = Vector2((vp.x - 480) / 2, y)
	_fila_idioma.size = Vector2(480, 56)
	y += 76.0
	_etiqueta_resumen.position = Vector2(0, y + 8)
	_etiqueta_resumen.size = Vector2(vp.x, 30)
	if _panel_libre != null:
		_panel_libre.position = Vector2((vp.x - 640) / 2, (vp.y - 430) / 2)
		_panel_libre.size = Vector2(640, 430)
	if _modal != null:
		_modal.position = Vector2((vp.x - 560) / 2, (vp.y - 260) / 2)
		_modal.size = Vector2(560, 260)


# --- Cambio de idioma (menú principal) ---

func _al_idioma_es() -> void:
	Idioma.cambiar("es")
	_refrescar_textos()


func _al_idioma_en() -> void:
	Idioma.cambiar("en")
	_refrescar_textos()


# El botón del idioma activo va deshabilitado: así se ve cuál está.
func _actualizar_botones_idioma() -> void:
	_boton_es.disabled = Idioma.idioma() == "es"
	_boton_en.disabled = Idioma.idioma() == "en"


# Redibuja todos los textos del menú en el idioma actual (botones,
# resumen, panel de modo libre y modal). Los selectores se reconstruyen
# para traducir sus items; se conserva la selección.
func _refrescar_textos() -> void:
	_subtitulo.text = Idioma.T("EL IMPERIO DEL TABLERO")
	_boton_nueva.text = Idioma.T("Nueva partida")
	if _hay_guardado:
		_boton_cargar.text = Idioma.T("Cargar partida")
	else:
		_boton_cargar.text = Idioma.T("Cargar partida (sin partida guardada)")
	_boton_libre.text = Idioma.T("Modo libre")
	_actualizar_botones_idioma()
	if _hay_guardado:
		_etiqueta_resumen.text = _resumen_guardado()
	_etiqueta_pie.text = Idioma.T("Toca una opción o usa las flechas · Enter para confirmar")
	if _titulo_libre != null:
		_titulo_libre.text = Idioma.T("Modo libre")
	if _etiqueta_tierra != null:
		_etiqueta_tierra.text = Idioma.T("Tierra (tablero)")
	if _etiqueta_dificultad != null:
		_etiqueta_dificultad.text = Idioma.T("Dificultad")
	if _nota_libre != null:
		_nota_libre.text = Idioma.T("Sin historia ni progreso: una sola partida contra la máquina.")
	if _boton_jugar_libre != null:
		_boton_jugar_libre.text = Idioma.T("JUGAR")
	if _boton_volver_libre != null:
		_boton_volver_libre.text = Idioma.T("Volver")
	if _selector_tierra != null:
		var sel_tierra: int = _selector_tierra.selected
		_selector_tierra.clear()
		for id in Datos.ORDEN_REGIONES:
			var n: int = int(TAMANO_TABLERO[id])
			_selector_tierra.add_item(Idioma.T("%s — tablero %dx%d", [Idioma.T(DatosDialogos.nombre_region(id)), n, n]))
			_selector_tierra.set_item_metadata(_selector_tierra.item_count - 1, id)
		_selector_tierra.selected = sel_tierra
	if _selector_dificultad != null:
		var sel_dif: int = _selector_dificultad.selected
		_selector_dificultad.clear()
		_selector_dificultad.add_item(Idioma.T("Entrenador"))
		_selector_dificultad.set_item_metadata(0, "entrenador")
		_selector_dificultad.add_item(Idioma.T("Jefe"))
		_selector_dificultad.set_item_metadata(1, "jefe")
		_selector_dificultad.selected = sel_dif
	if _titulo_modal != null:
		_titulo_modal.text = Idioma.T("¿Empezar una partida nueva?")
	if _texto_modal != null:
		_texto_modal.text = Idioma.T("Ya tienes una partida guardada. Si empiezas una nueva, ese progreso se perderá cuando la partida nueva se guarde por primera vez.")
	if _boton_cancelar != null:
		_boton_cancelar.text = Idioma.T("Cancelar")
	if _boton_borrar_modal != null:
		_boton_borrar_modal.text = Idioma.T("Borrar y empezar")


# --- Panel de modo libre ---

func _construir_panel_libre() -> void:
	_panel_libre = PanelContainer.new()
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.09, 0.08, 0.12, 0.97)
	estilo.border_color = COLOR_DORADO
	estilo.set_border_width_all(3)
	estilo.set_corner_radius_all(10)
	estilo.content_margin_left = 24
	estilo.content_margin_right = 24
	estilo.content_margin_top = 20
	estilo.content_margin_bottom = 20
	_panel_libre.add_theme_stylebox_override("panel", estilo)
	_panel_libre.visible = false
	add_child(_panel_libre)

	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 12)
	_panel_libre.add_child(columna)

	var titulo := Label.new()
	_titulo_libre = titulo
	titulo.text = Idioma.T("Modo libre")
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 30)
	titulo.add_theme_color_override("font_color", COLOR_TITULO)
	columna.add_child(titulo)

	var etiqueta_tierra := Label.new()
	_etiqueta_tierra = etiqueta_tierra
	etiqueta_tierra.text = Idioma.T("Tierra (tablero)")
	etiqueta_tierra.add_theme_font_size_override("font_size", 22)
	etiqueta_tierra.add_theme_color_override("font_color", COLOR_TEXTO)
	columna.add_child(etiqueta_tierra)

	_selector_tierra = OptionButton.new()
	_selector_tierra.add_theme_font_size_override("font_size", 22)
	for id in Datos.ORDEN_REGIONES:
		var n: int = int(TAMANO_TABLERO[id])
		_selector_tierra.add_item(Idioma.T("%s — tablero %dx%d", [Idioma.T(DatosDialogos.nombre_region(id)), n, n]))
		_selector_tierra.set_item_metadata(_selector_tierra.item_count - 1, id)
	_selector_tierra.selected = 0
	columna.add_child(_selector_tierra)

	var etiqueta_dificultad := Label.new()
	_etiqueta_dificultad = etiqueta_dificultad
	etiqueta_dificultad.text = Idioma.T("Dificultad")
	etiqueta_dificultad.add_theme_font_size_override("font_size", 22)
	etiqueta_dificultad.add_theme_color_override("font_color", COLOR_TEXTO)
	columna.add_child(etiqueta_dificultad)

	_selector_dificultad = OptionButton.new()
	_selector_dificultad.add_theme_font_size_override("font_size", 22)
	_selector_dificultad.add_item(Idioma.T("Entrenador"))
	_selector_dificultad.set_item_metadata(0, "entrenador")
	_selector_dificultad.add_item(Idioma.T("Jefe"))
	_selector_dificultad.set_item_metadata(1, "jefe")
	_selector_dificultad.selected = 0
	columna.add_child(_selector_dificultad)

	var nota := Label.new()
	_nota_libre = nota
	nota.text = Idioma.T("Sin historia ni progreso: una sola partida contra la máquina.")
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nota.add_theme_font_size_override("font_size", 18)
	nota.add_theme_color_override("font_color", Color(0.8, 0.78, 0.7))
	columna.add_child(nota)

	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 16)
	columna.add_child(fila)

	var boton_jugar := Button.new()
	_boton_jugar_libre = boton_jugar
	boton_jugar.text = Idioma.T("JUGAR")
	boton_jugar.add_theme_font_size_override("font_size", 26)
	boton_jugar.custom_minimum_size = Vector2(0, 60)
	boton_jugar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton_jugar.pressed.connect(_al_jugar_libre)
	fila.add_child(boton_jugar)

	var boton_volver := Button.new()
	_boton_volver_libre = boton_volver
	boton_volver.text = Idioma.T("Volver")
	boton_volver.add_theme_font_size_override("font_size", 22)
	boton_volver.custom_minimum_size = Vector2(0, 60)
	boton_volver.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton_volver.pressed.connect(_al_volver_del_libre)
	fila.add_child(boton_volver)


# --- Modal de confirmacion (nueva partida con guardado) ---

func _construir_modal() -> void:
	_modal = PanelContainer.new()
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.09, 0.08, 0.12, 0.97)
	estilo.border_color = COLOR_DORADO
	estilo.set_border_width_all(3)
	estilo.set_corner_radius_all(10)
	estilo.content_margin_left = 24
	estilo.content_margin_right = 24
	estilo.content_margin_top = 20
	estilo.content_margin_bottom = 20
	_modal.add_theme_stylebox_override("panel", estilo)
	_modal.visible = false
	add_child(_modal)

	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 16)
	_modal.add_child(columna)

	var titulo := Label.new()
	_titulo_modal = titulo
	titulo.text = Idioma.T("¿Empezar una partida nueva?")
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 26)
	titulo.add_theme_color_override("font_color", COLOR_TITULO)
	columna.add_child(titulo)

	var texto := Label.new()
	_texto_modal = texto
	texto.text = Idioma.T("Ya tienes una partida guardada. Si empiezas una nueva, ese progreso se perderá cuando la partida nueva se guarde por primera vez.")
	texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texto.add_theme_font_size_override("font_size", 20)
	texto.add_theme_color_override("font_color", COLOR_TEXTO)
	columna.add_child(texto)

	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 16)
	columna.add_child(fila)

	_boton_cancelar = Button.new()
	_boton_cancelar.text = Idioma.T("Cancelar")
	_boton_cancelar.add_theme_font_size_override("font_size", 22)
	_boton_cancelar.custom_minimum_size = Vector2(0, 56)
	_boton_cancelar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boton_cancelar.pressed.connect(_al_cancelar_nueva)
	fila.add_child(_boton_cancelar)

	var boton_borrar := Button.new()
	_boton_borrar_modal = boton_borrar
	boton_borrar.text = Idioma.T("Borrar y empezar")
	boton_borrar.add_theme_font_size_override("font_size", 22)
	boton_borrar.custom_minimum_size = Vector2(0, 56)
	boton_borrar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton_borrar.pressed.connect(_al_confirmar_nueva)
	fila.add_child(boton_borrar)


# --- Acciones ---

func _al_nueva_partida() -> void:
	if not _hay_guardado:
		_empezar_historia()
		return
	_modal.visible = true
	# El foco va a Cancelar: equivocarse con el teclado no borra nada.
	_boton_cancelar.grab_focus()


func _al_cancelar_nueva() -> void:
	_modal.visible = false
	_boton_nueva.grab_focus()


func _al_confirmar_nueva() -> void:
	_modal.visible = false
	_empezar_historia()


func _empezar_historia() -> void:
	# Borrado diferido: el archivo viejo sigue en disco hasta que
	# la partida nueva se guarde por primera vez (al final del
	# prologo, escena 00). Los statics se resetean aqui: sobreviven
	# entre escenas y una segunda Nueva partida heredaria la carta
	# vista y el cofre no apareceria.
	EstadoJuego.nueva_historia = true
	EstadoJuego.limpiar_combate()
	EstadoJuego.prologo_visto = false
	EstadoJuego.prologo_saltado = false
	EstadoJuego.carta_vista = false
	EstadoJuego.hechizo_x12_visto = false
	EstadoJuego.capital_vista = false
	EstadoJuego.capital_saltada = false
	EstadoJuego.gran_hechizo_visto = false
	get_tree().change_scene_to_file("res://escenas/cinematica_escena_00.tscn")


func _al_cargar_partida() -> void:
	if not _hay_guardado:
		return
	if bool(_datos.get("intro_vista", false)) or bool(_datos.get("carta_vista", false)):
		# Historia con la carta vista (o partida vieja con la intro
		# ya vista): minimapa, como hoy.
		_minimapa = Minimapa.abrir_desde(self, String(_datos.get("ultima_region", "espana")))
		_minimapa.region_elegida.connect(_al_region_elegida)
		_minimapa.cerrado.connect(_al_cerrar_minimapa)
		return
	if bool(_datos.get("prologo_visto", false)):
		# Prologo visto, carta pendiente: de vuelta al mapa de
		# Espana, mision del cofre activa.
		EstadoJuego.limpiar_combate()
		EstadoJuego.region_destino = "espana"
		get_tree().change_scene_to_file("res://escenas/mapa_region.tscn")
		return
	# Guardado existe pero la historia nunca empezo (guardado viejo
	# o de pruebas): empezar por el prologo.
	EstadoJuego.limpiar_combate()
	get_tree().change_scene_to_file("res://escenas/cinematica_escena_00.tscn")


func _al_region_elegida(id_region: String) -> void:
	EstadoJuego.region_destino = id_region
	get_tree().change_scene_to_file("res://escenas/mapa_region.tscn")


func _al_cerrar_minimapa() -> void:
	_minimapa = null


func _al_modo_libre() -> void:
	_panel_libre.visible = true
	_boton_nueva.visible = false
	_boton_cargar.visible = false
	_boton_libre.visible = false
	_fila_idioma.visible = false
	_etiqueta_resumen.visible = false
	_selector_tierra.grab_focus()


func _al_volver_del_libre() -> void:
	_panel_libre.visible = false
	_boton_nueva.visible = true
	_boton_cargar.visible = true
	_boton_libre.visible = true
	_fila_idioma.visible = true
	_etiqueta_resumen.visible = true
	_boton_libre.grab_focus()


func _al_jugar_libre() -> void:
	EstadoJuego.combate_pendiente = _oponente_libre()
	get_tree().change_scene_to_file("res://main.tscn")


# El oponente del modo libre (arcade): sin historia ni progreso.
func _oponente_libre() -> Dictionary:
	var id_tierra: String = String(_selector_tierra.get_item_metadata(_selector_tierra.selected))
	var dificultad: String = String(_selector_dificultad.get_item_metadata(_selector_dificultad.selected))
	var es_jefe: bool = dificultad == "jefe"
	return {
		"region_id": id_tierra,
		"variante": id_tierra,
		"oponente_id": "",
		"oponente_nombre": String(DatosDialogos.jefe(id_tierra).get("nombre", "Jefe")) if es_jefe else "Entrenador",
		"rol": "jefe" if es_jefe else "entrenador",
		"nivel": "jefe" if es_jefe else "entrenador",
		"estilo": String(EstadoJuego.ESTILOS_JEFE.get(id_tierra, "old_faithful")) if es_jefe else "bookkeeper",
		# Arcade: main.gd no escribe progreso al ganar este combate.
		"arcade": true,
	}


func _unhandled_input(evento: InputEvent) -> void:
	if _panel_libre.visible and evento.is_action_pressed("ui_cancel"):
		_al_volver_del_libre()
		get_viewport().set_input_as_handled()
