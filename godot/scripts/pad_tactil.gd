# pad_tactil.gd
# Pad de direccion en pantalla + boton de accion, para jugar con el
# dedo en el telefono. Teclado (flechas / WASD) y toque conviven: la
# escena lee "direccion" cada frame y la combina con el teclado.
# Los botones son grandes (84 px) para el pulgar, con margen libre
# abajo para que no los tape el borde de la pantalla.
extends CanvasLayer

signal accion_pulsada

const Idioma = preload("res://scripts/idioma.gd")

var direccion := Vector2i.ZERO

var _mantenidas := {}
var _botones := {}
var _boton_accion: Button

const TAM_BOTON := 84
const HUECO := 8
const MARGEN := 20


func _ready() -> void:
	_botones["arriba"] = _crear_boton_direccion("arriba", "↑")
	_botones["abajo"] = _crear_boton_direccion("abajo", "↓")
	_botones["izquierda"] = _crear_boton_direccion("izquierda", "←")
	_botones["derecha"] = _crear_boton_direccion("derecha", "→")

	_boton_accion = Button.new()
	_boton_accion.name = "Accion"
	_boton_accion.text = Idioma.T("Hablar")
	_boton_accion.add_theme_font_size_override("font_size", 26)
	_boton_accion.pressed.connect(func() -> void: accion_pulsada.emit())
	_boton_accion.visible = false
	add_child(_boton_accion)
	_actualizar_layout()
	get_viewport().size_changed.connect(_actualizar_layout)


func _crear_boton_direccion(nombre: String, texto: String) -> Button:
	var boton := Button.new()
	boton.name = "Pad" + nombre.capitalize()
	boton.text = texto
	boton.add_theme_font_size_override("font_size", 40)
	boton.button_down.connect(_al_pulsar.bind(nombre))
	boton.button_up.connect(_al_soltar.bind(nombre))
	add_child(boton)
	return boton


func _al_pulsar(nombre: String) -> void:
	_mantenidas[nombre] = true
	_recalcular_direccion()


func _al_soltar(nombre: String) -> void:
	_mantenidas.erase(nombre)
	_recalcular_direccion()


func _recalcular_direccion() -> void:
	var dir := Vector2i.ZERO
	if _mantenidas.has("arriba"):
		dir.y -= 1
	elif _mantenidas.has("abajo"):
		dir.y += 1
	if _mantenidas.has("izquierda"):
		dir.x -= 1
	elif _mantenidas.has("derecha"):
		dir.x += 1
	direccion = dir


func set_accion_visible(mostrar: bool) -> void:
	_boton_accion.visible = mostrar


func set_accion_texto(texto: String) -> void:
	_boton_accion.text = texto


# Cruceta abajo a la izquierda (arriba / izquierda / derecha en la
# fila del centro, abajo en la fila inferior) y accion abajo a la
# derecha. "distancia_abajo" = hueco entre el borde inferior de la
# pantalla y el borde inferior del boton.
func _actualizar_layout() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var x_centro: float = MARGEN + TAM_BOTON
	var x_izquierda: float = MARGEN
	var x_derecha: float = MARGEN + TAM_BOTON * 2 + HUECO
	_colocar(_botones["abajo"], x_centro, vp.y, MARGEN)
	_colocar(_botones["izquierda"], x_izquierda, vp.y, MARGEN + TAM_BOTON + HUECO)
	_colocar(_botones["derecha"], x_derecha, vp.y, MARGEN + TAM_BOTON + HUECO)
	_colocar(_botones["arriba"], x_centro, vp.y, MARGEN + TAM_BOTON * 2 + HUECO * 2)
	_boton_accion.position = Vector2(vp.x - MARGEN - 170, vp.y - MARGEN - TAM_BOTON)
	_boton_accion.size = Vector2(170, TAM_BOTON)


func _colocar(boton: Button, x: float, alto_ventana: float, distancia_abajo: float) -> void:
	boton.position = Vector2(x, alto_ventana - distancia_abajo - TAM_BOTON)
	boton.size = Vector2(TAM_BOTON, TAM_BOTON)
