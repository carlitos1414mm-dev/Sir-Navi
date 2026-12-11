# dialogos.gd
# Caja de dialogo del RPG de damas.
# - Nombre del hablante, texto por paginas, avance con toque/clic.
# - Retrato opcional: si se pasa la ruta de una tira idle 4x32x32
#   (como res://assets/knight_idle_down.png) se anima en bucle;
#   si la ruta esta vacia o no carga, la caja sale sin retrato.
# - Una pagina puede ser String o Dictionary {nombre, texto, retrato}:
#   asi una misma secuencia puede cambiar de hablante por pagina.
# - LA CAJA VIVE EN UN CanvasLayer (la crean main.gd / mapa_region.gd):
#   como hija de un Node2D sus anclajes no resolvian tamano (raiz
#   0x0, panel arriba a la izquierda) y el dialogo quedaba atascado.
# - El panel y todo su contenido tienen MOUSE_FILTER_IGNORE: con
#   MOUSE_FILTER_STOP el PanelContainer se tragaba el toque y el
#   _gui_input de la raiz nunca se disparaba (tocar no hacia nada).
#   El avance lo recibe la raiz (toda la pantalla) o el boton grande.
# Sin class_name: se carga con preload() por ruta (ver INTEGRACION.md).
extends Control

signal dialogo_terminado

const Datos = preload("../datos/dialogos_datos.gd")
const Idioma = preload("res://scripts/idioma.gd")

const COLOR_FONDO := Color(0.09, 0.08, 0.12, 0.95)
const COLOR_BORDE := Color(0.85, 0.72, 0.35)
const COLOR_NOMBRE := Color(1.0, 0.85, 0.4)
const COLOR_TEXTO := Color(0.96, 0.94, 0.88)
const COLOR_PISTA := Color(0.7, 0.68, 0.6)

var _paginas: Array = []
var _indice := 0
var _activa := false
# Instante (ms) del ultimo avance: un toque genera tambien un
# evento de raton emulado, y sin este filtro un solo toque pasaria
# DOS paginas. El eco llega en el mismo flush de entrada (<50 ms);
# 120 ms no se come toques deliberados seguidos.
var _ultimo_avance_ms := -1000

var _panel: PanelContainer
var _etiqueta_nombre: Label
var _etiqueta_texto: Label
var _etiqueta_pista: Label
var _boton_continuar: Button
var _retrato: AnimatedSprite2D
var _contenedor_retrato: CenterContainer


func _ready() -> void:
	_construir_si_falta()


# La UI se construye en _ready, pero si alguien llama a mostrar()
# antes de que el nodo entre en el arbol (p. ej. en un test
# headless), se construye aqui. Nunca se construye dos veces.
func _construir_si_falta() -> void:
	if _panel != null:
		return
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_construir_ui()


func _construir_ui() -> void:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = COLOR_FONDO
	estilo.border_color = COLOR_BORDE
	estilo.set_border_width_all(3)
	estilo.set_corner_radius_all(10)
	estilo.content_margin_left = 20
	estilo.content_margin_right = 20
	estilo.content_margin_top = 12
	estilo.content_margin_bottom = 12

	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", estilo)
	_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_panel.offset_left = 24
	_panel.offset_right = -24
	# Hueco de 256 px: el contenido minimo (nombre + texto a 3
	# lineas + pagina + boton de 56) mide ~217 px y con el hueco de
	# 186 px el panel se desbordaba por debajo de la ventana.
	_panel.offset_top = -280
	_panel.offset_bottom = -24
	# El panel NO recibe entrada: si la recibiera (STOP, el valor por
	# defecto), el toque caeria sobre el y el _gui_input de la raiz
	# nunca se dispararia. Con IGNORE el toque pasa a la raiz, que
	# cubre toda la pantalla y avanza la pagina con cualquier toque.
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)

	var margen := MarginContainer.new()
	margen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margen.add_theme_constant_override("margin_left", 8)
	margen.add_theme_constant_override("margin_right", 8)
	_panel.add_child(margen)

	var fila := HBoxContainer.new()
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fila.add_theme_constant_override("separation", 16)
	margen.add_child(fila)

	_contenedor_retrato = CenterContainer.new()
	_contenedor_retrato.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_contenedor_retrato.custom_minimum_size = Vector2(96, 0)
	fila.add_child(_contenedor_retrato)

	_retrato = AnimatedSprite2D.new()
	_retrato.scale = Vector2(3, 3)
	_contenedor_retrato.add_child(_retrato)

	var columna := VBoxContainer.new()
	columna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	columna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(columna)

	_etiqueta_nombre = Label.new()
	_etiqueta_nombre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_etiqueta_nombre.add_theme_font_size_override("font_size", 24)
	_etiqueta_nombre.add_theme_color_override("font_color", COLOR_NOMBRE)
	columna.add_child(_etiqueta_nombre)

	_etiqueta_texto = Label.new()
	_etiqueta_texto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_etiqueta_texto.add_theme_font_size_override("font_size", 22)
	_etiqueta_texto.add_theme_color_override("font_color", COLOR_TEXTO)
	_etiqueta_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_etiqueta_texto.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columna.add_child(_etiqueta_texto)

	_etiqueta_pista = Label.new()
	_etiqueta_pista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_etiqueta_pista.text = "1 / 3"
	_etiqueta_pista.add_theme_font_size_override("font_size", 18)
	_etiqueta_pista.add_theme_color_override("font_color", COLOR_PISTA)
	_etiqueta_pista.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	columna.add_child(_etiqueta_pista)

	# Objetivo de toque grande e inconfundible: ocupa todo el ancho
	# de la caja. Es el unico hijo con MOUSE_FILTER_STOP, asi que el
	# toque sobre el llega a su senal pressed; el resto de la
	# pantalla llega al _gui_input de la raiz. Ambos avanzan.
	_boton_continuar = Button.new()
	_boton_continuar.text = Idioma.T("TOCA PARA CONTINUAR ▸")
	_boton_continuar.add_theme_font_size_override("font_size", 24)
	_boton_continuar.add_theme_color_override("font_color", COLOR_NOMBRE)
	_boton_continuar.custom_minimum_size = Vector2(0, 56)
	_boton_continuar.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	# Fondo propio: con el estilo por defecto el boton se perdia
	# contra el fondo oscuro del panel.
	var estilo_boton := StyleBoxFlat.new()
	estilo_boton.bg_color = Color(0.24, 0.19, 0.09)
	estilo_boton.border_color = COLOR_BORDE
	estilo_boton.set_border_width_all(2)
	estilo_boton.set_corner_radius_all(8)
	_boton_continuar.add_theme_stylebox_override("normal", estilo_boton)
	_boton_continuar.add_theme_stylebox_override("hover", estilo_boton)
	_boton_continuar.add_theme_stylebox_override("pressed", estilo_boton)
	_boton_continuar.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_boton_continuar.pressed.connect(avanzar)
	columna.add_child(_boton_continuar)


# Muestra una secuencia: Dictionary con "nombre", "retrato" y
# "paginas" (Array de String o de Dictionary por pagina), tal como
# las devuelve dialogos_datos.gd.
func mostrar_secuencia(secuencia: Dictionary) -> void:
	var paginas: Array = []
	for p in secuencia.get("paginas", []):
		if p is Dictionary:
			paginas.append(p)
		else:
			paginas.append({
				"nombre": String(secuencia.get("nombre", "")),
				"texto": String(p),
				"retrato": String(secuencia.get("retrato", "")),
			})
	mostrar(paginas)


# Muestra paginas ya normalizadas: Array de Dictionary
# {nombre, texto, retrato}.
func mostrar(paginas: Array) -> void:
	_construir_si_falta()
	if paginas.is_empty():
		return
	_paginas = paginas
	_indice = 0
	_activa = true
	visible = true
	# Si el padre no es un Control (CanvasLayer o, en el peor caso,
	# un Node2D), los anclajes no resuelven el tamano por si solos:
	# la raiz quedaba en 0x0 y el panel salia arriba a la izquierda.
	# Forzar el tamano al viewport lo deja a pantalla completa, que
	# es lo que PRESET_FULL_RECT promete.
	if not (get_parent() is Control):
		size = get_viewport_rect().size
	_mostrar_pagina_actual()


func esta_activa() -> bool:
	return _activa


func pagina_actual() -> int:
	return _indice


func total_paginas() -> int:
	return _paginas.size()


# Avanza una pagina. Al terminar la ultima, cierra la caja y emite
# dialogo_terminado. Devuelve true mientras el dialogo sigue abierto.
func avanzar() -> bool:
	if not _activa:
		return false
	var ahora: int = Time.get_ticks_msec()
	if ahora - _ultimo_avance_ms < 120:
		return true
	_ultimo_avance_ms = ahora
	_indice += 1
	if _indice >= _paginas.size():
		_cerrar()
		return false
	_mostrar_pagina_actual()
	return true


func _mostrar_pagina_actual() -> void:
	var pagina: Dictionary = _paginas[_indice]
	# Nombre y texto pasan por Idioma.T(): aquí se traducen TODOS los
	# diálogos del juego (datos, cinemáticas, datos curiosos, jefes).
	_etiqueta_nombre.text = Idioma.T(String(pagina.get("nombre", "")))
	_etiqueta_nombre.visible = _etiqueta_nombre.text != ""
	_etiqueta_texto.text = Idioma.T(String(pagina.get("texto", "")))
	_etiqueta_pista.text = "%d / %d" % [_indice + 1, _paginas.size()]
	_boton_continuar.text = Idioma.T("TOCA PARA CONTINUAR ▸") if _indice < _paginas.size() - 1 else Idioma.T("TOCA PARA CERRAR ▸")
	_actualizar_retrato(String(pagina.get("retrato", "")))


func _actualizar_retrato(ruta: String) -> void:
	_retrato.stop()
	_retrato.sprite_frames = null
	_contenedor_retrato.visible = false
	if ruta == "":
		return
	var textura: Texture2D = load(ruta)
	if textura == null:
		return
	# Tira idle de 4 frames de 32x32, como en main.gd.
	var frames := SpriteFrames.new()
	frames.add_animation("idle")
	frames.set_animation_speed("idle", 5.0)
	frames.set_animation_loop("idle", true)
	for i in range(4):
		var atlas := AtlasTexture.new()
		atlas.atlas = textura
		atlas.region = Rect2(i * 32, 0, 32, 32)
		frames.add_frame("idle", atlas)
	_retrato.sprite_frames = frames
	_retrato.play("idle")
	_contenedor_retrato.visible = true


func _cerrar() -> void:
	_activa = false
	_paginas = []
	_indice = 0
	visible = false
	_retrato.stop()
	dialogo_terminado.emit()


func _gui_input(evento: InputEvent) -> void:
	if not _activa:
		return
	if evento is InputEventMouseButton:
		var raton: InputEventMouseButton = evento
		if raton.button_index == MOUSE_BUTTON_LEFT and raton.pressed:
			avanzar()
			accept_event()
	elif evento is InputEventScreenTouch:
		var toque: InputEventScreenTouch = evento
		if toque.pressed:
			avanzar()
			accept_event()


func _unhandled_input(evento: InputEvent) -> void:
	if not _activa:
		return
	if evento.is_action_pressed("ui_accept"):
		avanzar()
		get_viewport().set_input_as_handled()
