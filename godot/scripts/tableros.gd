# tableros.gd
# Tableros de combate por tierra para "Damas RPG" (Godot 4.3, GL Compatibility).
#
# Este modulo NO dibuja por si solo: devuelve, dada una variante
# ("espana", "rusia", "italia", "brasil", "internacional"), la paleta
# (casilla clara/oscura, marco, fondo, colores de marca) y la lista de
# decoraciones (tipo y posicion relativa al tablero, en celdas) para que
# main.gd las dibuje dentro de su _draw(). Tambien ofrece
# dibujar_tablero(), un ayudante que main.gd puede llamar desde _draw()
# para pintar fondo, decoraciones, marco y casillas de una sola vez.
#
# DECISION DE ARTE (documentada): los previews de
# ~/workspace/damas-rpg/tableros-diseno/ se compusieron con los tiles
# reales de Tiny Tileset (PIL, escala entera). En juego, el tablero se
# dibuja POR CODIGO con la paleta de abajo, no con tiles:
#   - Es mas ligero (cero texturas nuevas, cero importaciones).
#   - El tablero se lee igual en las 5 tierras porque la paleta se
#     controla por numeros, no por el pixel-art del tile.
#   - Las casillas claras/oscuras de los tiles del pack LITE no se
#     distinguen bien (las 4 piedras del dungeon son casi identicas y
#     muy oscuras, ~80,75,99); por eso los previews ya usan recoloreado
#     (snowify/greenify/stone_light/stone_dark) y aqui se usan los
#     colores medios medidos en esos previews.
#   - Las decoraciones tambien se dibujan por codigo (formas simples:
#     arboles, antorchas, casa...). Cada decoracion lleva el campo
#     "tile_fuente" con el tile real de Tiny Tileset del preview, por si
#     el coordinador quiere sustituir la forma por el sprite mas adelante.
# Las paletas se midieron en los previews PNG (media de casillas vacias
# del centro del tablero) y se ajustaron solo donde el contraste era
# insuficiente (ver PRUEBA.md): Espana aclara el camino y oscurece el
# pasto; Rusia oscurece un poco la nieve azul-gris. Los matices son los
# mismos que en los previews.
extends RefCounted

# Ids de variante, en el mismo orden que Reglas.ids().
const IDS := ["espana", "rusia", "italia", "brasil", "internacional"]

# Ratio de contraste WCAG minimo exigido entre casilla clara y oscura.
# (3:1 seria lo ideal para texto; para casillas de tablero, 2:1 con
# diferencia de matiz fuerte se lee bien, y las piezas se apoyan ademas
# en su propio contraste contra la casilla. Ver PRUEBA.md.)
const CONTRASTE_MINIMO := 2.0


static func ids() -> Array:
	return IDS.duplicate()


static func existe(id_variante: String) -> bool:
	return IDS.has(id_variante)


# Paleta completa de una tierra. Si el id no existe, devuelve Espana
# (la tierra inicial) para no dejar nunca el tablero sin dibujar.
static func paleta(id_variante: String) -> Dictionary:
	var id: String = id_variante if IDS.has(id_variante) else "espana"
	match id:
		"espana":
			return {
				"id": "espana",
				"nombre": "España — La Plaza Mayor",
				"tamano": 8,
				# Camino de tierra claro / pasto oscurecido (preview:
				# camino 192,140,88 y pasto 139,183,60; ajustados para
				# llegar a contraste 2.5 manteniendo los matices).
				"clara": Color(0.863, 0.698, 0.455),
				"oscura": Color(0.314, 0.486, 0.173),
				"marco": Color(0.227, 0.157, 0.086),
				"fondo": Color(0.545, 0.718, 0.235),
				"seleccion": Color(1.0, 0.85, 0.3, 0.55),
				"destino": Color(1.0, 0.95, 0.5, 0.85),
				"ultima": Color(0.4, 0.7, 1.0, 0.45),
				"decoraciones": _decoraciones_espana(),
			}
		"rusia":
			return {
				"id": "rusia",
				"nombre": "Rusia — La Aldea Nevada",
				"tamano": 8,
				# Nieve casi blanca / nieve azul-gris (preview: clara
				# 229,233,235 y oscura 166,180,200; la oscura se
				# profundiza un poco para llegar a contraste 2.3).
				"clara": Color(0.910, 0.925, 0.941),
				"oscura": Color(0.557, 0.620, 0.722),
				"marco": Color(0.204, 0.282, 0.369),
				"fondo": Color(0.878, 0.894, 0.902),
				"seleccion": Color(1.0, 0.85, 0.3, 0.55),
				"destino": Color(1.0, 0.95, 0.5, 0.85),
				# Azul mas cerrado que en Espana: sobre nieve clara el
				# azul claro de la ultima jugada se pierde.
				"ultima": Color(0.20, 0.45, 0.90, 0.50),
				"decoraciones": _decoraciones_rusia(),
			}
		"italia":
			return {
				"id": "italia",
				"nombre": "Italia — La Ciudad de las Columnas",
				"tamano": 8,
				# Marmol claro contra piedra azul oscura (preview:
				# claras 183,174,203 y oscuras 70,65,105; contraste
				# 4.5, el mas alto de las 5 tierras). El marco es el
				# muro de piedra que rodea el tablero en el preview.
				"clara": Color(0.718, 0.682, 0.796),
				"oscura": Color(0.275, 0.255, 0.412),
				"marco": Color(0.376, 0.353, 0.463),
				"fondo": Color(0.110, 0.094, 0.165),
				"seleccion": Color(1.0, 0.85, 0.3, 0.55),
				"destino": Color(1.0, 0.95, 0.5, 0.85),
				"ultima": Color(0.4, 0.7, 1.0, 0.45),
				"decoraciones": _decoraciones_italia(),
			}
		"brasil":
			return {
				"id": "brasil",
				"nombre": "Brasil — La Selva y el Café",
				"tamano": 8,
				# Verde selva claro (camino recoloreado) contra verde
				# selva profundo (pasto recoloreado). Preview: clara
				# 106,175,58 y oscura 52,86,37; contraste 3.1.
				"clara": Color(0.416, 0.686, 0.227),
				"oscura": Color(0.204, 0.337, 0.145),
				"marco": Color(0.290, 0.204, 0.118),
				"fondo": Color(0.180, 0.306, 0.129),
				"seleccion": Color(1.0, 0.85, 0.3, 0.55),
				"destino": Color(1.0, 0.95, 0.5, 0.85),
				"ultima": Color(0.4, 0.7, 1.0, 0.45),
				"decoraciones": _decoraciones_brasil(),
			}
		"internacional":
			return {
				"id": "internacional",
				"nombre": "Internacional — La Arena Mundial",
				"tamano": 10,
				# La misma piedra que Italia (el preview usa
				# stone_light/stone_dark en las dos), con marco de
				# camino de tierra rodeando la arena, como en el
				# preview. Tablero 10x10.
				"clara": Color(0.718, 0.682, 0.796),
				"oscura": Color(0.275, 0.255, 0.412),
				"marco": Color(0.753, 0.549, 0.345),
				"fondo": Color(0.157, 0.141, 0.212),
				"seleccion": Color(1.0, 0.85, 0.3, 0.55),
				"destino": Color(1.0, 0.95, 0.5, 0.85),
				"ultima": Color(0.4, 0.7, 1.0, 0.45),
				"decoraciones": _decoraciones_internacional(),
			}
	return paleta("espana")


# ---------------------------------------------------------------------------
# Contraste (WCAG 2.x, luminancia relativa). Sirve para la prueba y para
# que el coordinador pueda validar paletas nuevas sin salir de Godot.
# ---------------------------------------------------------------------------

static func luminancia(color: Color) -> float:
	var r: float = _canal_lineal(color.r)
	var g: float = _canal_lineal(color.g)
	var b: float = _canal_lineal(color.b)
	return 0.2126 * r + 0.7152 * g + 0.0722 * b


static func _canal_lineal(c: float) -> float:
	if c <= 0.04045:
		return c / 12.92
	return pow((c + 0.055) / 1.055, 2.4)


static func contraste(color_a: Color, color_b: Color) -> float:
	var la: float = luminancia(color_a)
	var lb: float = luminancia(color_b)
	var mayor: float = max(la, lb)
	var menor: float = min(la, lb)
	return (mayor + 0.05) / (menor + 0.05)


# ---------------------------------------------------------------------------
# Decoraciones.
#
# Cada decoracion es un Dictionary:
#   "tipo"        : nombre del dibujo (ver _dibujar_decoracion()).
#   "pos"         : Vector2 en CELDAS de tablero, relativo a la esquina
#                   superior izquierda del tablero. Valores negativos
#                   quedan fuera del tablero (margen alrededor).
#   "tamano"      : ancho en celdas.
#   "color"       : Color base del dibujo por codigo.
#   "tile_fuente" : solo documentacion: el tile real de Tiny Tileset
#                   usado en el preview (ruta dentro de
#                   ~/workspace/damas-rpg/assets/tiny-tileset/).
# Las posiciones copian el preview de cada tierra (margen de 2 celdas
# alrededor del tablero, igual que en componer-tableros.py).
# ---------------------------------------------------------------------------

static func _decoracion(tipo: String, pos: Vector2, tamano: float, color: Color, tile_fuente: String) -> Dictionary:
	return {
		"tipo": tipo,
		"pos": pos,
		"tamano": tamano,
		"color": color,
		"tile_fuente": tile_fuente,
	}


static func _decoraciones_espana() -> Array:
	return [
		_decoracion("casita", Vector2(-2.0, -2.0), 3.3, Color(0.93, 0.88, 0.78), "overworld/classic_v1/objects/house_cottage.png"),
		_decoracion("roble", Vector2(7.0, -2.0), 2.0, Color(0.25, 0.55, 0.20), "overworld/classic_v1/objects/tree_oak.png"),
		_decoracion("letrero", Vector2(3.0, -2.0), 0.7, Color(0.55, 0.38, 0.20), "overworld/classic_v1/objects/sign_post.png"),
		_decoracion("flores", Vector2(-2.0, 7.0), 1.0, Color(0.85, 0.25, 0.25), "overworld/classic_v1/objects/flowers_red.png"),
		_decoracion("barril", Vector2(8.0, 7.0), 1.0, Color(0.55, 0.38, 0.20), "overworld/classic_v1/objects/barrel.png"),
		_decoracion("arbusto", Vector2(8.0, 3.0), 1.0, Color(0.30, 0.55, 0.25), "overworld/classic_v1/objects/bush.png"),
	]


static func _decoraciones_rusia() -> Array:
	return [
		_decoracion("pino", Vector2(-2.0, -2.0), 2.0, Color(0.15, 0.45, 0.25), "overworld/classic_v1/objects/tree_pine.png"),
		_decoracion("pino", Vector2(8.0, -2.0), 2.0, Color(0.15, 0.45, 0.25), "overworld/classic_v1/objects/tree_pine.png"),
		_decoracion("pino", Vector2(8.0, 7.0), 2.0, Color(0.15, 0.45, 0.25), "overworld/classic_v1/objects/tree_pine.png"),
		_decoracion("roca", Vector2(3.0, -2.0), 1.0, Color(0.60, 0.62, 0.68), "overworld/classic_v1/objects/rock_small.png"),
		_decoracion("roca", Vector2(-2.0, 8.0), 1.0, Color(0.60, 0.62, 0.68), "overworld/classic_v1/objects/rock_small.png"),
	]


static func _decoraciones_italia() -> Array:
	return [
		_decoracion("marco_muro", Vector2(-1.0, -1.0), 10.0, Color(0.376, 0.353, 0.463), "dungeon/tiles/dungeon_tiles_lite.png (wall_top_*)"),
		_decoracion("antorcha", Vector2(-2.0, -2.0), 1.0, Color(1.0, 0.55, 0.15), "dungeon/props/strips/torch_wall_loop.png"),
		_decoracion("antorcha", Vector2(9.0, -2.0), 1.0, Color(1.0, 0.55, 0.15), "dungeon/props/strips/torch_wall_loop.png"),
		_decoracion("antorcha", Vector2(-2.0, 9.0), 1.0, Color(1.0, 0.55, 0.15), "dungeon/props/strips/torch_wall_loop.png"),
		_decoracion("antorcha", Vector2(9.0, 9.0), 1.0, Color(1.0, 0.55, 0.15), "dungeon/props/strips/torch_wall_loop.png"),
		_decoracion("pilastra", Vector2(-2.0, 0.0), 1.0, Color(0.45, 0.42, 0.55), "dungeon/tiles/dungeon_tiles_lite.png (wall_face_1)"),
		_decoracion("pilastra", Vector2(-2.0, 1.0), 1.0, Color(0.45, 0.42, 0.55), "dungeon/tiles/dungeon_tiles_lite.png (wall_face_2)"),
		_decoracion("pilastra", Vector2(9.0, 0.0), 1.0, Color(0.45, 0.42, 0.55), "dungeon/tiles/dungeon_tiles_lite.png (wall_face_1)"),
		_decoracion("pilastra", Vector2(9.0, 1.0), 1.0, Color(0.45, 0.42, 0.55), "dungeon/tiles/dungeon_tiles_lite.png (wall_face_2)"),
		_decoracion("maceta", Vector2(-2.0, 3.0), 1.0, Color(0.65, 0.42, 0.25), "dungeon/tiles/dungeon_tiles_lite.png (pot)"),
		_decoracion("maceta", Vector2(9.0, 4.0), 1.0, Color(0.65, 0.42, 0.25), "dungeon/tiles/dungeon_tiles_lite.png (pot)"),
		_decoracion("cofre", Vector2(3.0, 9.0), 1.0, Color(0.55, 0.38, 0.20), "dungeon/props/strips/chest_common_idle.png"),
		_decoracion("barril", Vector2(9.0, 8.0), 1.0, Color(0.45, 0.32, 0.18), "dungeon/tiles/dungeon_tiles_lite.png (barrel)"),
	]


static func _decoraciones_brasil() -> Array:
	return [
		_decoracion("laguna", Vector2(-2.0, -2.0), 2.0, Color(0.25, 0.60, 0.95), "overworld/tiles/overworld_lite_tiles.png (water_*)"),
		_decoracion("roble", Vector2(8.0, -2.0), 2.0, Color(0.20, 0.50, 0.18), "overworld/classic_v1/objects/tree_oak.png"),
		_decoracion("roble", Vector2(-2.0, 8.0), 2.0, Color(0.20, 0.50, 0.18), "overworld/classic_v1/objects/tree_oak.png"),
		_decoracion("roble", Vector2(8.0, 7.0), 2.0, Color(0.20, 0.50, 0.18), "overworld/classic_v1/objects/tree_oak.png"),
		_decoracion("roble", Vector2(6.0, 8.0), 2.0, Color(0.20, 0.50, 0.18), "overworld/classic_v1/objects/tree_oak.png"),
		_decoracion("flores", Vector2(3.0, -2.0), 1.0, Color(0.85, 0.25, 0.25), "overworld/classic_v1/objects/flowers_red.png"),
		_decoracion("flores", Vector2(-2.0, 3.0), 1.0, Color(0.85, 0.25, 0.25), "overworld/classic_v1/objects/flowers_red.png"),
		_decoracion("flores", Vector2(9.0, 3.0), 1.0, Color(0.85, 0.25, 0.25), "overworld/classic_v1/objects/flowers_red.png"),
		_decoracion("arbusto", Vector2(3.0, 9.0), 1.0, Color(0.25, 0.48, 0.20), "overworld/classic_v1/objects/bush.png"),
	]


static func _decoraciones_internacional() -> Array:
	return [
		_decoracion("marco_tierra", Vector2(-1.0, -1.0), 12.0, Color(0.753, 0.549, 0.345), "overworld/tiles/overworld_lite_tiles.png (dirt_1)"),
		_decoracion("gradas", Vector2(-2.0, -2.0), 14.0, Color(0.376, 0.353, 0.463), "dungeon/tiles/dungeon_tiles_lite.png (wall_top_mc)"),
		_decoracion("gradas", Vector2(-2.0, 11.0), 14.0, Color(0.376, 0.353, 0.463), "dungeon/tiles/dungeon_tiles_lite.png (wall_top_mc)"),
		_decoracion("antorcha", Vector2(-2.0, -2.0), 1.0, Color(1.0, 0.55, 0.15), "dungeon/props/strips/torch_wall_loop.png"),
		_decoracion("antorcha", Vector2(11.0, -2.0), 1.0, Color(1.0, 0.55, 0.15), "dungeon/props/strips/torch_wall_loop.png"),
		_decoracion("antorcha", Vector2(-2.0, 11.0), 1.0, Color(1.0, 0.55, 0.15), "dungeon/props/strips/torch_wall_loop.png"),
		_decoracion("antorcha", Vector2(11.0, 11.0), 1.0, Color(1.0, 0.55, 0.15), "dungeon/props/strips/torch_wall_loop.png"),
		_decoracion("cofre", Vector2(-2.0, 4.0), 1.0, Color(0.55, 0.38, 0.20), "dungeon/props/strips/chest_common_idle.png"),
		_decoracion("barril", Vector2(11.0, 4.0), 1.0, Color(0.45, 0.32, 0.18), "dungeon/tiles/dungeon_tiles_lite.png (barrel)"),
		_decoracion("maceta", Vector2(-2.0, 5.0), 1.0, Color(0.65, 0.42, 0.25), "dungeon/tiles/dungeon_tiles_lite.png (pot)"),
		_decoracion("maceta", Vector2(11.0, 5.0), 1.0, Color(0.65, 0.42, 0.25), "dungeon/tiles/dungeon_tiles_lite.png (pot)"),
	]


# ---------------------------------------------------------------------------
# Dibujo. Llamar SOLO desde el _draw() de un CanvasItem (por ejemplo el
# _draw() de main.gd): las funciones draw_* solo funcionan durante el
# repintado. Dibuja fondo, decoraciones que quepan en la ventana, marco
# y casillas. Las marcas (seleccion, destinos, ultima jugada) las sigue
# dibujando main.gd con los colores de la paleta.
# ---------------------------------------------------------------------------

static func dibujar_tablero(canvas: CanvasItem, pal: Dictionary, origen: Vector2, celda: float, tamano_ventana: Vector2) -> void:
	var n: int = int(pal["tamano"])
	var lado: float = celda * float(n)
	# Fondo: toda la ventana, para que el margen alrededor del tablero
	# tenga el suelo de la tierra y no el color por defecto.
	canvas.draw_rect(Rect2(Vector2.ZERO, tamano_ventana), pal["fondo"])
	# Decoraciones (solo las que caen dentro de la ventana).
	var ventana := Rect2(Vector2.ZERO, tamano_ventana)
	for deco in pal["decoraciones"]:
		var pos: Vector2 = deco["pos"]
		var tam: float = float(deco["tamano"])
		var rect := Rect2(origen + pos * celda, Vector2(tam, tam) * celda)
		if not ventana.intersects(rect):
			continue
		_dibujar_decoracion(canvas, String(deco["tipo"]), rect, deco["color"])
	# Marco.
	canvas.draw_rect(Rect2(origen - Vector2(6, 6), Vector2(lado + 12, lado + 12)), pal["marco"])
	# Casillas.
	for fila in range(n):
		for columna in range(n):
			var color: Color = pal["oscura"] if (fila + columna) % 2 == 1 else pal["clara"]
			canvas.draw_rect(Rect2(origen + Vector2(columna * celda, fila * celda), Vector2(celda, celda)), color)


static func _dibujar_decoracion(canvas: CanvasItem, tipo: String, rect: Rect2, color: Color) -> void:
	var centro: Vector2 = rect.get_center()
	var w: float = rect.size.x
	var h: float = rect.size.y
	match tipo:
		"casita":
			# Pared crema, tejado rojo triangular y puerta marron.
			canvas.draw_rect(Rect2(rect.position + Vector2(w * 0.1, h * 0.45), Vector2(w * 0.8, h * 0.55)), Color(0.93, 0.88, 0.78))
			canvas.draw_colored_polygon(PackedVector2Array([
				rect.position + Vector2(0, h * 0.5),
				rect.position + Vector2(w * 0.5, 0),
				rect.position + Vector2(w, h * 0.5),
			]), Color(0.72, 0.22, 0.15))
			canvas.draw_rect(Rect2(rect.position + Vector2(w * 0.42, h * 0.68), Vector2(w * 0.16, h * 0.32)), Color(0.35, 0.22, 0.12))
		"roble":
			canvas.draw_rect(Rect2(centro + Vector2(-w * 0.06, h * 0.55), Vector2(w * 0.12, h * 0.45)), Color(0.35, 0.22, 0.12))
			canvas.draw_circle(centro + Vector2(0, -h * 0.1), w * 0.32, color)
			canvas.draw_circle(centro + Vector2(-w * 0.2, h * 0.12), w * 0.24, color.lightened(0.12))
			canvas.draw_circle(centro + Vector2(w * 0.2, h * 0.12), w * 0.24, color.darkened(0.08))
		"pino":
			canvas.draw_rect(Rect2(centro + Vector2(-w * 0.06, h * 0.6), Vector2(w * 0.12, h * 0.4)), Color(0.35, 0.22, 0.12))
			for i in range(3):
				var y0: float = h * (0.05 + 0.2 * i)
				var ancho: float = w * (0.32 + 0.18 * (2 - i))
				canvas.draw_colored_polygon(PackedVector2Array([
					centro + Vector2(0, y0 - h * 0.05),
					centro + Vector2(-ancho * 0.5, y0 + h * 0.25),
					centro + Vector2(ancho * 0.5, y0 + h * 0.25),
				]), color.lightened(0.05 * float(i)))
		"letrero":
			canvas.draw_rect(Rect2(centro + Vector2(-w * 0.06, -h * 0.1), Vector2(w * 0.12, h * 1.1)), Color(0.35, 0.22, 0.12))
			canvas.draw_rect(Rect2(centro + Vector2(-w * 0.45, -h * 0.45), Vector2(w * 0.9, h * 0.35)), color)
		"flores":
			for i in range(5):
				var ang: float = TAU * float(i) / 5.0
				var p: Vector2 = centro + Vector2(cos(ang), sin(ang)) * w * 0.28
				canvas.draw_circle(p, w * 0.11, color)
			canvas.draw_circle(centro, w * 0.1, Color(1.0, 0.85, 0.3))
		"barril":
			canvas.draw_rect(Rect2(rect.position + Vector2(w * 0.15, h * 0.1), Vector2(w * 0.7, h * 0.8)), color)
			canvas.draw_rect(Rect2(rect.position + Vector2(w * 0.15, h * 0.28), Vector2(w * 0.7, h * 0.08)), Color(0.25, 0.16, 0.08))
			canvas.draw_rect(Rect2(rect.position + Vector2(w * 0.15, h * 0.64), Vector2(w * 0.7, h * 0.08)), Color(0.25, 0.16, 0.08))
		"arbusto":
			canvas.draw_circle(centro, w * 0.38, color)
			canvas.draw_circle(centro + Vector2(-w * 0.2, -h * 0.1), w * 0.24, color.lightened(0.1))
		"roca":
			canvas.draw_colored_polygon(PackedVector2Array([
				rect.position + Vector2(w * 0.1, h * 0.85),
				rect.position + Vector2(w * 0.25, h * 0.3),
				rect.position + Vector2(w * 0.65, h * 0.2),
				rect.position + Vector2(w * 0.9, h * 0.7),
				rect.position + Vector2(w * 0.75, h * 0.9),
			]), color)
		"antorcha":
			canvas.draw_rect(Rect2(centro + Vector2(-w * 0.08, h * 0.15), Vector2(w * 0.16, h * 0.75)), Color(0.35, 0.22, 0.12))
			canvas.draw_circle(centro + Vector2(0, -h * 0.1), w * 0.22, color)
			canvas.draw_circle(centro + Vector2(0, -h * 0.08), w * 0.12, Color(1.0, 0.85, 0.3))
		"maceta":
			canvas.draw_colored_polygon(PackedVector2Array([
				rect.position + Vector2(w * 0.2, h * 0.35),
				rect.position + Vector2(w * 0.8, h * 0.35),
				rect.position + Vector2(w * 0.68, h * 0.9),
				rect.position + Vector2(w * 0.32, h * 0.9),
			]), color)
			canvas.draw_circle(centro + Vector2(0, h * 0.15), w * 0.22, Color(0.25, 0.5, 0.2))
		"cofre":
			canvas.draw_rect(Rect2(rect.position + Vector2(w * 0.1, h * 0.35), Vector2(w * 0.8, h * 0.55)), color)
			canvas.draw_rect(Rect2(rect.position + Vector2(w * 0.1, h * 0.2), Vector2(w * 0.8, h * 0.25)), color.lightened(0.15))
			canvas.draw_rect(Rect2(rect.position + Vector2(w * 0.44, h * 0.2), Vector2(w * 0.12, h * 0.7)), Color(1.0, 0.84, 0.25))
		"pilastra":
			canvas.draw_rect(Rect2(rect.position + Vector2(w * 0.2, h * 0.1), Vector2(w * 0.6, h * 0.8)), color)
			canvas.draw_rect(Rect2(rect.position + Vector2(w * 0.1, 0), Vector2(w * 0.8, h * 0.12)), color.lightened(0.15))
			canvas.draw_rect(Rect2(rect.position + Vector2(w * 0.1, h * 0.88), Vector2(w * 0.8, h * 0.12)), color.darkened(0.15))
		"laguna":
			canvas.draw_rect(rect, color)
			canvas.draw_line(rect.position + Vector2(w * 0.15, h * 0.35), rect.position + Vector2(w * 0.6, h * 0.35), Color(1, 1, 1, 0.7), 2.0)
			canvas.draw_line(rect.position + Vector2(w * 0.35, h * 0.65), rect.position + Vector2(w * 0.85, h * 0.65), Color(1, 1, 1, 0.7), 2.0)
		"marco_muro", "marco_tierra":
			# Anillo de 1 celda alrededor del tablero: se dibuja como
			# marco grueso. "rect" cubre tablero + 1 celda por lado.
			canvas.draw_rect(rect, color, false, 6.0)
			canvas.draw_rect(rect, color.darkened(0.25), false, 2.0)
		"gradas":
			# Fila de gradas de piedra: 3 franjas horizontales.
			for i in range(3):
				var y: float = rect.position.y + h * (0.15 + 0.28 * i)
				canvas.draw_rect(Rect2(rect.position.x, y, rect.size.x, h * 0.22), color.lightened(0.08 * float(i)))
		_:
			# Tipo desconocido: un circulo con el color dado, para que
			# nunca quede un hueco invisible.
			canvas.draw_circle(centro, w * 0.3, color)
