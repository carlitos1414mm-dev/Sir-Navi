# mapa_tiles.gd
# Construye el TileSet del mapa con los tiles reales de Tiny Tileset.
# - Suelo base: overworld_lite_tiles.png (pasto, tierra, agua, camino).
# - Piedra: dungeon_tiles_lite.png (floor_1 / floor_2).
# - Nieve (Rusia) y verde intenso (Brasil): PNG ya recoloreados por
#   generar-tiles-recoloreados.py con el mismo metodo de
#   ../componer-mapa.py (snowify / greenify / iceify por pixel).
# No hay .import ni texturas generadas en el editor: todo se carga por
# ruta con load() y se arma en codigo, asi importa limpio en el telefono.
extends RefCounted

const TILE := 32

const RUTA_ATLAS_MUNDO := "res://assets/overworld_lite_tiles.png"
const RUTA_ATLAS_MAZMORRA := "res://assets/dungeon_tiles_lite.png"

# Tiles sueltos recoloreados (32x32 cada uno). El orden de esta lista
# fija su id de fuente en el TileSet: 2 + posicion en la lista.
const RECOLOREADOS_ORDEN := ["nieve1", "nieve2", "nieve_camino", "hielo",
	"brasil_pasto1", "brasil_pasto2", "brasil_flores"]

const RUTAS_RECOLOREADAS := {
	"nieve1": "res://assets/nieve_pasto_1.png",
	"nieve2": "res://assets/nieve_pasto_2.png",
	"nieve_camino": "res://assets/nieve_camino.png",
	"hielo": "res://assets/hielo_agua.png",
	"brasil_pasto1": "res://assets/brasil_pasto_1.png",
	"brasil_pasto2": "res://assets/brasil_pasto_2.png",
	"brasil_flores": "res://assets/brasil_flores.png",
}

# Nombre de tile -> [fuente, columna, fila] en su atlas.
# Fuente 0 = overworld, fuente 1 = mazmorra, fuentes 2+ = recoloreados.
const TILES_ATLAS := {
	"pasto1": [0, 0, 0],
	"pasto2": [0, 1, 0],
	"flores_pasto": [0, 2, 0],
	"tierra": [0, 3, 0],
	"agua": [0, 4, 0],
	"camino": [0, 9, 0],
	"piedra1": [1, 0, 0],
	"piedra2": [1, 1, 0],
	# Piedra oscura del atlas mazmorra, celda (0,1): el muro oscuro
	# que se usa como casilla oscura del damero de piedra (Gran
	# Tablero de las cinematicas). Contraste con piedra1 verificado.
	"piedra_oscura": [1, 0, 1],
	# Ladrillo claro del atlas mazmorra, celda (5,1) verificada a ojo:
	# es la banda de ladrillo que se usa para las gradas de la Arena
	# (Internacional) y para la columna de ladrillo (ver columna_ladrillo).
	"ladrillo": [1, 5, 1],
}

# Objetos (PNG sueltos de classic_v1/objects): textura y huella en tiles.
# Claves opcionales:
# - "tira": ruta de una tira de animacion (frames de 32x32 en horizontal);
#   si esta, el objeto se crea como AnimatedSprite2D en bucle.
# - "frames": cuadros de la tira (6 por defecto en las tiras del pack;
#   el cofre trae 4 y el humo 8).
# - "fps": velocidad de la animacion (8 por defecto).
# - "modulate": tinte del sprite (el olivo es un roble con tinte oliva).
# - "escala": escala del sprite (el pergamino es un icono de 48x48).
const OBJETOS := {
	"casa": {"ruta": "res://assets/house_cottage.png", "tamano": Vector2i(3, 3)},
	"roble": {"ruta": "res://assets/tree_oak.png", "tamano": Vector2i(2, 2)},
	"pino": {"ruta": "res://assets/tree_pine.png", "tamano": Vector2i(2, 2)},
	"barril": {"ruta": "res://assets/barrel.png", "tamano": Vector2i(1, 1)},
	"caja": {"ruta": "res://assets/crate.png", "tamano": Vector2i(1, 1)},
	"poste": {"ruta": "res://assets/sign_post.png", "tamano": Vector2i(1, 1)},
	"roca": {"ruta": "res://assets/rock_small.png", "tamano": Vector2i(1, 1)},
	"arbusto": {"ruta": "res://assets/bush.png", "tamano": Vector2i(1, 1)},
	"flores": {"ruta": "res://assets/flowers_red.png", "tamano": Vector2i(1, 1)},
	"cerca_h": {"ruta": "res://assets/fence_h.png", "tamano": Vector2i(1, 1)},
	"cerca_v": {"ruta": "res://assets/fence_v.png", "tamano": Vector2i(1, 1)},
	"poste_cerca": {"ruta": "res://assets/fence_post.png", "tamano": Vector2i(1, 1)},
	# Llenado v0.2.1 (plan-llenado-mapas-region.md §2.2/§2.4): los
	# recoloreados se generaron con generar-tiles-recoloreados.py
	# (snowify / greenify); la columna es el recorte verificado de
	# la celda (5,1) del atlas mazmorra.
	"olivo": {"ruta": "res://assets/tree_oak.png", "tamano": Vector2i(2, 2),
		"modulate": Color(0.62, 0.66, 0.38)},
	"pino_nieve": {"ruta": "res://assets/pino_nieve.png", "tamano": Vector2i(2, 2)},
	"casa_nieve": {"ruta": "res://assets/casa_nieve.png", "tamano": Vector2i(3, 3)},
	"arbusto_nieve": {"ruta": "res://assets/arbusto_nieve.png", "tamano": Vector2i(1, 1)},
	"arbol_selva": {"ruta": "res://assets/arbol_selva.png", "tamano": Vector2i(2, 2)},
	"arbusto_selva": {"ruta": "res://assets/arbusto_selva.png", "tamano": Vector2i(1, 1)},
	"columna_ladrillo": {"ruta": "res://assets/columna_ladrillo.png", "tamano": Vector2i(1, 1)},
	"fogata": {"ruta": "res://assets/campfire_loop.png", "tamano": Vector2i(1, 1),
		"tira": "res://assets/campfire_loop.png", "frames": 6, "fps": 8.0},
	"antorcha": {"ruta": "res://assets/torch_wall_loop.png", "tamano": Vector2i(1, 1),
		"tira": "res://assets/torch_wall_loop.png", "frames": 6, "fps": 8.0},
	"cofre": {"ruta": "res://assets/chest_common_idle.png", "tamano": Vector2i(1, 1),
		"tira": "res://assets/chest_common_idle.png", "frames": 4, "fps": 4.0},
	"pergamino": {"ruta": "res://assets/pergamino.png", "tamano": Vector2i(1, 1),
		"escala": 0.7},
	"moneda": {"ruta": "res://assets/coin.png", "tamano": Vector2i(1, 1),
		"tira": "res://assets/coin.png", "frames": 6, "fps": 6.0},
	"pocion": {"ruta": "res://assets/potion_red.png", "tamano": Vector2i(1, 1),
		"tira": "res://assets/potion_red.png", "frames": 6, "fps": 6.0},
	"humo": {"ruta": "res://assets/chimney_smoke_loop.png", "tamano": Vector2i(1, 1),
		"tira": "res://assets/chimney_smoke_loop.png", "frames": 8, "fps": 6.0},
}


static func crear_tileset() -> TileSet:
	var conjunto := TileSet.new()
	conjunto.tile_size = Vector2i(TILE, TILE)

	var atlas_mundo: Texture2D = load(RUTA_ATLAS_MUNDO)
	var fuente_mundo := TileSetAtlasSource.new()
	fuente_mundo.texture = atlas_mundo
	fuente_mundo.texture_region_size = Vector2i(TILE, TILE)
	conjunto.add_source(fuente_mundo, 0)

	var atlas_mazmorra: Texture2D = load(RUTA_ATLAS_MAZMORRA)
	var fuente_mazmorra := TileSetAtlasSource.new()
	fuente_mazmorra.texture = atlas_mazmorra
	fuente_mazmorra.texture_region_size = Vector2i(TILE, TILE)
	conjunto.add_source(fuente_mazmorra, 1)

	var siguiente_fuente := 2
	for nombre in RECOLOREADOS_ORDEN:
		var textura: Texture2D = load(RUTAS_RECOLOREADAS[nombre])
		var fuente := TileSetAtlasSource.new()
		fuente.texture = textura
		fuente.texture_region_size = Vector2i(TILE, TILE)
		conjunto.add_source(fuente, siguiente_fuente)
		fuente.create_tile(Vector2i.ZERO)
		siguiente_fuente += 1

	for nombre in TILES_ATLAS:
		var info: Array = TILES_ATLAS[nombre]
		var fuente: TileSetAtlasSource = conjunto.get_source(info[0])
		fuente.create_tile(Vector2i(info[1], info[2]))
	return conjunto


# Devuelve [fuente_id, Vector2i(columna, fila)] para pintar con TileMap.
static func celda_de_tile(nombre: String) -> Array:
	if TILES_ATLAS.has(nombre):
		var info: Array = TILES_ATLAS[nombre]
		return [info[0], Vector2i(info[1], info[2])]
	var indice: int = RECOLOREADOS_ORDEN.find(nombre)
	return [2 + indice, Vector2i.ZERO]


static func datos_objeto(tipo: String) -> Dictionary:
	return OBJETOS[tipo]


static func es_animado(tipo: String) -> bool:
	return OBJETOS[tipo].has("tira")


static func textura_objeto(tipo: String) -> Texture2D:
	return load(OBJETOS[tipo]["ruta"])


static func tamano_objeto(tipo: String) -> Vector2i:
	return OBJETOS[tipo]["tamano"]


# Centro en pixeles del sprite de un objeto cuya esquina
# superior-izquierda esta en la casilla (x, y).
static func centro_objeto(tipo: String, x: int, y: int) -> Vector2:
	var tam: Vector2i = tamano_objeto(tipo)
	return Vector2((float(x) + float(tam.x) * 0.5) * TILE,
		(float(y) + float(tam.y) * 0.5) * TILE)
