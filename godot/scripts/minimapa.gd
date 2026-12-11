# minimapa.gd
# El mapa del mundo como MINIMAPA (v0.2.1): panel de vista general
# con las 5 regiones en su posicion real, posicion actual, bloqueos
# y entrada por toque. Ya NO es una escena transitable: es un overlay
# Control dentro de un CanvasLayer (capa 10) que se abre encima de la
# escena actual (combate, region o menu principal) y al cerrarse se
# libera sin haber destruido nada.
#
# El fondo es mapa-mundo.png (la composicion aprobada, 2048x1536,
# con los nombres "1 ESPAÑA" etc. ya rotulados): por eso aqui NO se
# pintan etiquetas de nombre, solo el estado de cada region
# ("ESTÁS AQUÍ", "(bloqueado)", "MEDALLA") y el borde dorado de la
# posicion actual.
#
# Uso:
#   var mini = Minimapa.abrir_desde(self, region_actual)
#   mini.region_elegida.connect(_al_region_elegida)
#   mini.cerrado.connect(_al_cerrar_minimapa)
# El minimapa NO navega por si mismo: emite region_elegida(id) y el
# anfitrion decide (ir a esa region o solo cerrar si ya se esta en
# ella). Cerrar: boton "Cerrar", Esc / ui_cancel, o toque fuera del
# panel. Tocar una region bloqueada muestra el aviso y NO entra.
# Sin class_name: se carga con preload() por ruta.
extends Control

signal region_elegida(id_region: String)
signal cerrado

const Datos = preload("res://scripts/regiones_datos.gd")
const Guardado = preload("res://scripts/guardado.gd")
const Idioma = preload("res://scripts/idioma.gd")

const COLOR_TEXTO := Color(1.0, 0.96, 0.85)
const COLOR_DORADO := Color(1.0, 0.84, 0.3)
const COLOR_BLOQUEADO := Color(1.0, 0.6, 0.55)

# Geometria del panel (viewport 1280x720). El mundo mide 32x24 tiles
# x 32 px = 1024x768 px; se muestra a 747x560 (escala 0.7295).
const PANEL_RECT := Rect2(60, 30, 1160, 660)
const MAPA_POS := Vector2(84, 96)
const MAPA_TAM := Vector2(747, 560)
const ESCALA_MAPA := 0.7295
const COLUMNA_POS := Vector2(848, 96)
const COLUMNA_TAM := Vector2(348, 560)

var _datos := {}
var _region_actual := ""
var _seleccionada := ""
var _botones := {}
var _capa: CanvasLayer = null
var _aviso: Label
var _aviso_restante := 0.0
var _detalle_titulo: Label
var _detalle_descripcion: Label
var _detalle_jefe: Label
var _detalle_medalla: Label
var _detalle_entrenadores: Label
var _detalle_progreso: Label
var _detalle_bloqueo: Label


# Crea el minimapa encima de `padre` y lo devuelve. `region_actual`
# es la region en la que se esta ("" = la ultima_region del guardado).
static func abrir_desde(padre: Node, region_actual: String = "") -> Control:
	var capa := CanvasLayer.new()
	capa.name = "CapaMinimapa"
	capa.layer = 10
	padre.add_child(capa)
	var mapa_mini = load("res://scripts/minimapa.gd").new()
	mapa_mini._capa = capa
	mapa_mini._region_actual = region_actual
	capa.add_child(mapa_mini)
	return mapa_mini


func _ready() -> void:
	Idioma.inicializar()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_datos = Guardado.cargar()
	if _region_actual == "":
		_region_actual = String(_datos.get("ultima_region", "espana"))
	_seleccionada = _region_actual
	_construir()


func _construir() -> void:
	# Fondo oscuro a pantalla completa: tapa la escena de detras y
	# consume los toques fuera del panel (cierra el minimapa).
	var fondo := ColorRect.new()
	fondo.color = Color(0, 0, 0, 0.65)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	fondo.gui_input.connect(_al_toque_fondo)
	add_child(fondo)

	var panel := PanelContainer.new()
	panel.position = PANEL_RECT.position
	panel.size = PANEL_RECT.size
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.09, 0.08, 0.12, 0.97)
	estilo.border_color = Color(0.85, 0.72, 0.35)
	estilo.set_border_width_all(3)
	estilo.set_corner_radius_all(10)
	estilo.content_margin_left = 0
	estilo.content_margin_right = 0
	estilo.content_margin_top = 0
	estilo.content_margin_bottom = 0
	panel.add_theme_stylebox_override("panel", estilo)
	add_child(panel)

	var titulo := Label.new()
	titulo.text = Idioma.T("El mundo de las damas")
	titulo.add_theme_font_size_override("font_size", 32)
	titulo.add_theme_color_override("font_color", COLOR_TEXTO)
	titulo.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	titulo.add_theme_constant_override("outline_size", 8)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.position = Vector2(PANEL_RECT.position.x, PANEL_RECT.position.y + 12)
	titulo.size = Vector2(PANEL_RECT.size.x, 44)
	add_child(titulo)

	# Mapa de fondo (la composicion aprobada, con los nombres ya
	# rotulados en la imagen).
	var mapa := TextureRect.new()
	mapa.texture = load("res://assets/mapa_mundo.png")
	mapa.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mapa.stretch_mode = TextureRect.STRETCH_SCALE
	mapa.position = MAPA_POS
	mapa.size = MAPA_TAM
	mapa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mapa)

	for id_region in Datos.ORDEN_REGIONES:
		_crear_boton_region(id_region)

	_construir_detalle()

	_aviso = Label.new()
	_aviso.add_theme_font_size_override("font_size", 20)
	_aviso.add_theme_color_override("font_color", COLOR_TEXTO)
	_aviso.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_aviso.add_theme_constant_override("outline_size", 6)
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso.position = Vector2(MAPA_POS.x, PANEL_RECT.position.y + PANEL_RECT.size.y - 30)
	_aviso.size = Vector2(MAPA_TAM.x, 26)
	_aviso.visible = false
	add_child(_aviso)

	_refrescar_detalle(_seleccionada)


func _rect_region_mapa(id_region: String) -> Rect2:
	var r: Rect2i = Datos.MUNDO_RECTANGULOS[id_region]
	return Rect2(
		MAPA_POS + Vector2(r.position) * Datos.TAM_TILE * ESCALA_MAPA,
		Vector2(r.size) * Datos.TAM_TILE * ESCALA_MAPA)


func _crear_boton_region(id_region: String) -> void:
	var rect: Rect2 = _rect_region_mapa(id_region)
	var boton := Button.new()
	boton.flat = true
	boton.text = ""
	boton.focus_mode = Control.FOCUS_ALL
	boton.position = rect.position
	boton.size = rect.size
	boton.set_meta("region_id", id_region)
	# Sin estilos de fondo: el mapa se tiene que ver a traves.
	var vacio := StyleBoxEmpty.new()
	for estado in ["normal", "hover", "pressed", "focus", "disabled"]:
		boton.add_theme_stylebox_override(estado, vacio)
	var desbloqueada: bool = Guardado.esta_desbloqueada(_datos, id_region)
	if not desbloqueada:
		# Zona atenuada.
		var velo := ColorRect.new()
		velo.color = Color(0, 0, 0, 0.45)
		velo.set_anchors_preset(Control.PRESET_FULL_RECT)
		velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		boton.add_child(velo)
		var etiqueta := _etiqueta_estado(Idioma.T("(bloqueado)"), rect.size, COLOR_BLOQUEADO, 20)
		etiqueta.position = Vector2(0, rect.size.y * 0.5 - 14)
		boton.add_child(etiqueta)
	else:
		if Guardado.jefe_vencido(_datos, id_region):
			var medalla := _etiqueta_estado(Idioma.T("MEDALLA"), rect.size, COLOR_DORADO, 16)
			medalla.position = Vector2(0, rect.size.y - 26)
			boton.add_child(medalla)
	if id_region == _region_actual:
		# Borde dorado de la posicion actual + "ESTÁS AQUÍ".
		var marco := Panel.new()
		marco.set_anchors_preset(Control.PRESET_FULL_RECT)
		marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var estilo_marco := StyleBoxFlat.new()
		estilo_marco.bg_color = Color(0, 0, 0, 0)
		estilo_marco.border_color = COLOR_DORADO
		estilo_marco.set_border_width_all(4)
		marco.add_theme_stylebox_override("panel", estilo_marco)
		boton.add_child(marco)
		var aqui := _etiqueta_estado(Idioma.T("ESTÁS AQUÍ"), rect.size, COLOR_DORADO, 18)
		aqui.position = Vector2(0, 4)
		boton.add_child(aqui)
	boton.pressed.connect(_al_elegir_region.bind(id_region))
	boton.mouse_entered.connect(_al_seleccionar.bind(id_region))
	boton.focus_entered.connect(_al_seleccionar.bind(id_region))
	add_child(boton)
	_botones[id_region] = boton


func _etiqueta_estado(texto: String, tam_boton: Vector2, tinte: Color, tam_fuente: int) -> Label:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiqueta.add_theme_font_size_override("font_size", tam_fuente)
	etiqueta.add_theme_color_override("font_color", tinte)
	etiqueta.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	etiqueta.add_theme_constant_override("outline_size", 6)
	etiqueta.size = Vector2(tam_boton.x, 28)
	etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return etiqueta


func _construir_detalle() -> void:
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 8)
	columna.position = COLUMNA_POS
	columna.size = Vector2(COLUMNA_TAM.x, COLUMNA_TAM.y - 64)
	add_child(columna)

	_detalle_titulo = _etiqueta_detalle(columna, 26, COLOR_DORADO)
	_detalle_descripcion = _etiqueta_detalle(columna, 18, COLOR_TEXTO)
	_detalle_descripcion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detalle_jefe = _etiqueta_detalle(columna, 20, COLOR_TEXTO)
	_detalle_medalla = _etiqueta_detalle(columna, 20, COLOR_TEXTO)
	_detalle_entrenadores = _etiqueta_detalle(columna, 20, COLOR_TEXTO)
	_detalle_progreso = _etiqueta_detalle(columna, 20, COLOR_TEXTO)
	_detalle_bloqueo = _etiqueta_detalle(columna, 20, COLOR_BLOQUEADO)
	_detalle_bloqueo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var boton_cerrar := Button.new()
	boton_cerrar.text = Idioma.T("Cerrar")
	boton_cerrar.add_theme_font_size_override("font_size", 22)
	boton_cerrar.position = Vector2(COLUMNA_POS.x, COLUMNA_POS.y + COLUMNA_TAM.y - 56)
	boton_cerrar.size = Vector2(COLUMNA_TAM.x, 48)
	boton_cerrar.pressed.connect(_al_cerrar)
	add_child(boton_cerrar)


func _etiqueta_detalle(padre: Control, tam_fuente: int, tinte: Color) -> Label:
	var etiqueta := Label.new()
	etiqueta.add_theme_font_size_override("font_size", tam_fuente)
	etiqueta.add_theme_color_override("font_color", tinte)
	etiqueta.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	etiqueta.add_theme_constant_override("outline_size", 6)
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_OFF
	padre.add_child(etiqueta)
	return etiqueta


func _refrescar_detalle(id_region: String) -> void:
	var datos_r: Dictionary = Datos.datos_region(id_region)
	_detalle_titulo.text = "%d · %s" % [int(datos_r["orden"]), Idioma.T(String(datos_r["nombre"]))]
	_detalle_descripcion.text = Idioma.T(String(datos_r["descripcion"]))
	_detalle_jefe.text = Idioma.T("Jefe: %s", [String((datos_r["jefe"] as Dictionary).get("nombre", ""))])
	if Guardado.jefe_vencido(_datos, id_region):
		_detalle_medalla.text = Idioma.T("Medalla: %s", [Idioma.T(String(datos_r["medalla"]))])
	else:
		_detalle_medalla.text = Idioma.T("Medalla: vence al jefe para conseguirla")
	_detalle_entrenadores.text = Idioma.T("Entrenadores vencidos: %d/4", [Datos.entrenadores_vencidos_en(_datos, id_region)])
	_detalle_progreso.text = Idioma.T("Regiones: %d/5 · Medallas: %d/5", [
		(_datos.get("regiones_desbloqueadas", PackedStringArray()) as PackedStringArray).size(),
		(_datos.get("medallas", PackedStringArray()) as PackedStringArray).size()])
	if Guardado.esta_desbloqueada(_datos, id_region):
		_detalle_bloqueo.text = ""
	else:
		var indice: int = Datos.ORDEN_REGIONES.find(id_region)
		if indice > 0:
			var anterior: String = String((Datos.datos_region(Datos.ORDEN_REGIONES[indice - 1])["jefe"] as Dictionary).get("nombre", ""))
			_detalle_bloqueo.text = Idioma.T("Bloqueado: vence a %s para entrar en %s.", [anterior, Idioma.T(String(datos_r["nombre"]))])
		else:
			_detalle_bloqueo.text = Idioma.T("Bloqueado: %s todavía no está abierta.", [Idioma.T(String(datos_r["nombre"]))])


func _al_seleccionar(id_region: String) -> void:
	_seleccionada = id_region
	_refrescar_detalle(id_region)


func _al_elegir_region(id_region: String) -> void:
	if not Guardado.esta_desbloqueada(_datos, id_region):
		var datos_r: Dictionary = Datos.datos_region(id_region)
		var indice: int = Datos.ORDEN_REGIONES.find(id_region)
		if indice > 0:
			var anterior: String = String((Datos.datos_region(Datos.ORDEN_REGIONES[indice - 1])["jefe"] as Dictionary).get("nombre", ""))
			mostrar_aviso(Idioma.T("Bloqueado: vence a %s para entrar en %s.", [anterior, Idioma.T(String(datos_r["nombre"]))]))
		else:
			mostrar_aviso(Idioma.T("Bloqueado: %s todavía no está abierta.", [Idioma.T(String(datos_r["nombre"]))]))
		_refrescar_detalle(id_region)
		return
	region_elegida.emit(id_region)


func _al_toque_fondo(evento: InputEvent) -> void:
	if evento is InputEventMouseButton:
		var raton: InputEventMouseButton = evento
		if raton.button_index == MOUSE_BUTTON_LEFT and raton.pressed:
			_al_cerrar()
	elif evento is InputEventScreenTouch:
		var toque: InputEventScreenTouch = evento
		if toque.pressed:
			_al_cerrar()


func _al_cerrar() -> void:
	cerrado.emit()
	if _capa != null:
		_capa.queue_free()
	else:
		queue_free()


func mostrar_aviso(texto: String, segundos: float = 3.0) -> void:
	_aviso.text = texto
	_aviso.visible = true
	_aviso_restante = segundos


func _process(delta: float) -> void:
	if _aviso_restante > 0.0:
		_aviso_restante -= delta
		if _aviso_restante <= 0.0:
			_aviso.visible = false


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_cancel"):
		_al_cerrar()
		get_viewport().set_input_as_handled()
	elif evento is InputEventKey:
		var tecla: InputEventKey = evento
		if tecla.pressed and not tecla.echo and tecla.keycode == KEY_ESCAPE:
			_al_cerrar()
			get_viewport().set_input_as_handled()
