# Sir Navi — El Imperio del Tablero (Godot 4, v0.2.3)

RPG 2D estilo Pokémon donde el combate son las damas: Sir Navi, nieto
del último guardián del Imperio del Tablero, recorre 5 tierras, cada
una con su variante local de damas (España, Rusia, Italia, Brasil e
Internacional). El hechizo ×12 multiplica a cada luchador en doce al
entrar en combate; 5 jefes con su estilo propio, 5 medallas, 7
cinemáticas en código y guardado de progreso.

Portada: `portada-sir-navi.png` (raíz del proyecto).

Motor por reglamento + mapa del mundo con las 5 regiones + IA
alfa-beta con libro + animaciones (×12/×20, captura, coronación,
derrota) + diálogos y lecciones + guardado + tableros y audio por
tierra. Sin video.

## Qué hay en v0.2

- **Mapa jugable:** `escenas/mapa_mundo.tscn` (mundo 32×24, puertas
  bloqueadas hasta vencer al jefe anterior) y `escenas/mapa_region.tscn`
  (mapa grande 40×28 por tierra, con casas, vegetación, objetos y
  NPCs). Se camina con flechas/WASD, pad táctil o toque.
- **Combates desde el mapa:** hablar con el NPC inicial explica las
  reglas de la tierra; retar a un entrenador abre su combate (previas
  con la lección) y al vencerlo enseña el movimiento; retar al jefe
  abre su presentación y al vencerlo da la medalla y desbloquea la
  siguiente tierra. La intro de Sir Navi sale la primera vez.
- **IA:** `scripts/damas_ia.gd` (alfa-beta + libro por variante +
  finales exactos por reglamento). Entrenadores profundidad 5-7 con
  4 estilos; jefes a profundidad 10 con su estilo; sorteo de 3
  jugadas solo contra el Sumo Sacerdote Solrac (Internacional).
- **Animaciones:** intro ×12/×20 (pergamino + círculo + copias),
  captura pieza a pieza, coronación (rápida en Rusia), derrota.
  Saltables con toque/clic.
- **Guardado:** `user://damas_rpg_save.cfg` (regiones, medallas,
  movimientos, entrenadores/jefes vencidos, última región, intro).
- **Tableros y audio por tierra:** paletas medidas de los diseños
  (contraste ≥ 2,0) y música/efectos sintetizados en código.
- **Medallas:** un uso por combate, solo ayudas de información
  (puente, aullido, muralla, tempo; la Corona es cosmética).

## Decisiones de proyecto (con razones)

- **Paquete `com.carlos.damasrpg`.** Paquete propio del juego, distinto
  de los demás proyectos de Carlos, para que el APK no choque con
  ningún otro al instalarlo en el teléfono. Vive en
  `export_presets.cfg` (en Godot 4 el paquete es del preset de
  exportación de Android, no de `project.godot`).
- **Godot 4, renderizador GL Compatibility.** Es el renderizador que
  funciona en el teléfono Android de Carlos y el que usa el resto de
  sus proyectos Godot. El proyecto se escribe contra **4.3 como base**
  (`config/features` con "4.3") para que importe limpio en 4.3 y en
  4.7.2; verificado en ambas.
- **Orientación horizontal (landscape), viewport 1280×720.** El
  tablero es cuadrado y centrado, y deja un panel lateral para las
  reglas de la tierra, la medalla (cuando exista), las piezas
  capturadas y el botón de rendirse. Es también la orientación del
  trabajo previo de Carlos en horizontal (launcher y juegos
  adaptados a la Nexus). La escena escala el tablero a la altura de
  la ventana (`main.gd: _actualizar_layout()`).
- **Sin `class_name`, todo con `preload()` por ruta.** En una
  importación limpia en el teléfono no existe todavía
  `.godot/global_script_class_cache.cfg`; las referencias por
  `class_name` fallan ahí. Por eso `damas_motor.gd`,
  `damas_reglas.gd` y `main.gd` se cargan con `preload("res://...")`.
  Verificado borrando la caché en una copia de prueba (0 errores).
- **Tablero dibujado por código, piezas con sprites reales.** El
  tileset de mazmorra de Tiny Tileset es piedra oscura de cripta y
  no distingue bien casilla clara/oscura, así que el tablero se
  dibuja por código con paleta de plaza (tierra/pasto, la de la
  tierra de España). Las piezas SÍ usan los sprites idle reales de
  `top_down_heroes_lite_v2.1`: caballero = blancas (jugador),
  pícaro = negras (rival); el rey se muestra dorado. Los tableros
  diseñados por tierra (`../tableros-diseno/`) se aplicarán en la
  fase de arte.
- **Icono "El Imperio del Tablero"** (`icon.png`, 1600×1600). Sustituye
  al icono generado por código de las versiones anteriores.
- **Regla de 40 jugadas: 40 jugadas por bando (80 medias jugadas).**
  Se adopta la cuenta por bando, como la regla de 50 movimientos
  del ajedrez. Queda como decisión pendiente de confirmar por
  Carlos si prefiere 40 medias jugadas en total.

## Estructura

```
godot/
  project.godot          Nombre "Sir Navi", GL Compatibility, 1280x720 landscape
  export_presets.cfg     Preset Android, paquete com.carlos.damasrpg
  icon.png               Icono "El Imperio del Tablero"
  portada-sir-navi.png   Portada del juego
  main.tscn              Escena principal (Node2D + main.gd)
  scripts/
    damas_reglas.gd      Datos de las 5 variantes (interruptores por tierra)
    damas_motor.gd       Motor de damas (jugadas legales, aplicar, fin, tablas)
    main.gd              Escena principal: dibuja, entrada tactil, rival al azar
  assets/
    knight_idle_down.png Tira idle del caballero (blancas), Tiny Tileset
    rogue_idle_down.png  Tira idle del picaro (negras), Tiny Tileset
```

El autotest NO va dentro del proyecto: está en
`../tools/autotest.gd` (script `SceneTree`, se ejecuta headless).

## Cómo funciona el motor

Ver la cabecera de `scripts/damas_motor.gd`. Resumen:

- **Tablero:** Array plano de N×N enteros, índice `fila * N + columna`.
  Fila 0 = fondo de las negras (arriba), fila N−1 = fondo de las
  blancas (abajo). Las blancas avanzan hacia la fila 0. Solo se usan
  las casillas oscuras (`(fila + columna)` impar): en 8×8 son las
  casillas 1–32 del sistema clásico. Piezas: 0 vacía, 1 ficha blanca,
  2 rey blanco, 3 ficha negra, 4 rey negro.
- **Estado:** Dictionary (`reglas`, `tablero`, `turno`,
  `sin_captura_ni_avance`, `historial`, `jugadas`). `aplicar_jugada`
  devuelve un estado NUEVO sin tocar el original (útil para la IA).
- **Jugada:** Dictionary (`desde`, `hasta`, `ruta`, `capturadas`,
  `corona`, `pieza_rey`, `reyes_capturados`). Una jugada es siempre
  una cadena COMPLETA de multi-salto: pararse antes es ilegal.
- **Reglas por variante** (todas en `damas_reglas.gd`):
  - España: fichas solo adelante, rey volador, mayoría (desempate
    por reyes), corona y termina.
  - Rusia: fichas capturan atrás, rey volador, libre elección,
    corona al instante y sigue capturando como rey.
  - Italia: fichas solo adelante, rey CORTO (1 casilla), mayoría +
    prioridad estricta (rey antes que ficha, reyes antes que fichas,
    una ficha nunca captura un rey), corona y termina.
  - Brasil: fichas capturan atrás, rey volador, mayoría, sigue como
    ficha y solo corona si termina ahí.
  - Internacional: 10×10, 20 piezas, fichas capturan atrás, rey
    volador, mayoría, sigue como ficha y solo corona si termina ahí.
  - Blancas mueven primero en las 5. Captura obligatoria, sin
    huffing. Tablas por triple repetición y por 40 jugadas.
- **Escena:** toca una pieza propia para ver sus destinos legales,
  toca un destino para jugar. El rival juega una jugada legal al
  azar (marcador de posición hasta la IA). Selector de variante en
  el panel lateral.

## Verificación (comandos exactos)

Binarios: `~/workspace/owen-work/tools/g43/Godot_v4.3-stable_linux.x86_64`
y `~/workspace/owen-work/tools/g472/Godot_v4.7.2-stable_linux.x86_64`.
Proyecto: `~/workspace/damas-rpg/godot-v024`.

```sh
# Importacion limpia (0 errores en cada version)
Godot_v4.3-stable_linux.x86_64   --headless --path ~/workspace/damas-rpg/godot-v024 --import
Godot_v4.7.2-stable_linux.x86_64 --headless --path ~/workspace/damas-rpg/godot-v024 --import

# Autotest headless (49 comprobaciones, 0 fallos en cada version)
Godot_v4.3-stable_linux.x86_64   --headless --path ~/workspace/damas-rpg/godot-v024 -s ~/workspace/damas-rpg/tools/autotest.gd
Godot_v4.7.2-stable_linux.x86_64 --headless --path ~/workspace/damas-rpg/godot-v024 -s ~/workspace/damas-rpg/tools/autotest.gd

# Comprobacion sin cache de clases: copia en /tmp, borrar
# .godot/global_script_class_cache.cfg y --check-only por script
# (0 errores en ambas versiones; ver informe de entrega).
```

## Qué quedó pendiente

- Mapa jugable con las 5 regiones, NPC, entrenadores y jefes.
- Sistema de diálogos y lecciones de cada entrenador.
- IA (alfa-beta + libro + finales) con niveles por entrenador/jefe.
- Animación ×12 de inicio de combate (y coronación / derrota).
- Audio y música por tierra.
- Tableros de Italia, Brasil e Internacional con la técnica de
  `tableros-diseno/` (España y Rusia ya diseñados).
- Guardado (progreso, medallas, movimientos aprendidos).
- Efectos de las medallas, hechizo ×20 en Internacional y demás
  decisiones pendientes de `../regiones.md` y `../mecanicas.md` §6.

## Nota para el ZIP

Al empaquetar, excluir `.godot/` y todos los `*.import`: el teléfono
no puede usar la caché de importación de escritorio y los assets
fallarían al importar. El ZIP debe contener solo los archivos fuente
de este proyecto (sin `.godot`, sin `.import`, sin pruebas).
