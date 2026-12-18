# Escenas editables en Godot

## Catálogos de vista previa

Abre el proyecto en Godot y usa **Escena > Abrir escena**:

- `scenes/previews/creature_garumi_catalog.tscn`: muestra las criaturas y Garumis que ya tienen sprites exportados, separados por categoría y distribuidos en una cuadrícula centrada por cámara. Cada instancia conserva su escena individual como origen editable.
- `scenes/previews/ui_components_preview.tscn`: muestra componentes reutilizables de inventario y paneles del HUD con datos de muestra locales (iconos, cantidades, equipo y texto contextual), sin modificar catálogos ni datos remotos.
- `scenes/previews/eterium_radial_menu_preview.tscn`: permite inspeccionar el menú radial de Eterium.
- `scenes/ui/character_creation/character_appearance_preview.tscn`: permite inspeccionar las capas visuales de personalización del personaje.
- `scenes/previews/realm_menu_preview.tscn`: muestra el menú de viaje con destinos de ejemplo.
- `scenes/previews/crafting_panel_preview.tscn`: permite inspeccionar la distribución del panel de fabricación.

Para ejecutar una vista previa, abre la escena y pulsa **F6** (Ejecutar escena actual). También puedes inspeccionar y modificar sus nodos directamente en el árbol de escena.

## Plantillas de UI editables

Las estructuras compartidas de las tiendas y servicios ahora tienen escenas propias. Ábrelas directamente para editar nodos, tamaños, márgenes, tipografía, distribución y estilos:

- `scenes/ui/components/shop_header.tscn`: encabezado compartido, con título, acción opcional de diálogo, saldo y cierre.
- `scenes/ui/components/two_panel_catalog.tscn`: selector común de dos paneles, con catálogo en cuadrícula y panel de detalle.
- `scenes/previews/ui_layout_templates_preview.tscn`: muestra ambas plantillas con contenido de ejemplo. Ejecuta con F6 para revisar el resultado.

`ui_header_layout.gd` y `MenuLayout.crear_selector_dos_paneles()` instancian estas escenas y conectan datos o acciones. No reconstruyen su árbol visual. Por eso, los cambios de estructura realizados en las escenas compartidas llegan tanto a las tiendas como a los servicios que reutilizan esas plantillas.

Las pantallas que ya tienen escenas completas también se editan directamente desde el árbol de Godot: `scenes/ui/menus/start_menu.tscn`, `pause_menu.tscn`, `save_selector.tscn`, `scenes/ui/hud/hud.tscn`, `scenes/ui/inventory/inventory.tscn` y `scenes/ui/crafting/crafting_panel.tscn`. Sus scripts conservan acciones, estado y datos de juego.

Regla de separación: la escena define jerarquía, geometría y presentación; el script conecta señales y actualiza datos; los servicios de dominio conservan operaciones, inventario, misiones y transacciones. Las vistas previas usan datos de muestra y no escriben en Supabase.

## Diseños manuales de Abismo

La expedición conserva su generación procedural cuando `layout_autorado` está vacío. Para crear y revisar una variante fija sin alterar la escena jugable:

1. Abre `scenes/dev/abismo_dungeon_workbench.tscn`. Es un banco de trabajo de editor; no forma parte del juego.
2. Duplica `resources/expeditions/abismo_layout_template.tres` en FileSystem y asigna la copia a `Diseño de mazmorra > Layout Autorado` del nodo raíz del banco.
3. Edita la lista `rooms` del recurso. Cada sala permite configurar ID, tipo, posición, semiextensión, módulo visual, rotación y conexiones hacia otros IDs.
4. El viewport muestra salas y enlaces; encima del diseño indica si es válido y, si hay errores, muestra los primeros problemas de validación.
5. Guarda el recurso. Para probarlo en el juego, abre `scenes/world/expeditions/expedicion_abismo.tscn` y asigna ese mismo recurso a `Diseño de mazmorra > Layout Autorado` del nodo raíz `ExpedicionAbismo`.

La validación comprueba IDs únicos, tipos y tamaños válidos, una entrada y una extracción, destinos existentes y que todas las salas sean alcanzables desde la entrada. Las conexiones son dirigidas: declara cada salida desde la sala de origen. El banco de trabajo solo expone datos y previsualización; la composición jugable sigue en `AbismoExpedition`, y la validación del recurso en `AbismoDungeonLayout`.

Si no asignas un recurso en la expedición jugable, se conserva el recorrido procedural actual y su semilla. Un recurso manual inválido genera errores de diagnóstico y la partida vuelve al recorrido procedural para no dejar Abismo sin salas. El editor de diseño no altera Supabase ni el formato de progreso de otras partes del juego.

## Escenas individuales

- Jugador: `scenes/characters/player.tscn` conserva el cuerpo, colisión, cámara y animador; instancia `scenes/characters/player_visual.tscn` para separar el sprite y el marcador de orientación como una pieza visual editable.
- Criaturas: `scenes/creatures/` (una escena por sprite disponible).
- Garumis: `scenes/garumis/`.
- Objetos del mundo: `scenes/world/entities/world_item.tscn` define el icono y la etiqueta de interacción; `scenes/world/entities/world_prop.tscn` contiene el nodo `Sprite` que recibe la textura y transformaciones de `props_game`. Ambas escenas conservan sus datos y lógica de interacción en los scripts. La textura incluida en `world_item.tscn` es solo una referencia visual de editor y se reemplaza al configurar el objeto real.
- Componentes UI: `scenes/ui/mobile/mobile_controls.tscn` define los controles táctiles que instancia el HUD. `scenes/ui/inventory/` contiene el panel, los grupos, las ranuras y el equipo; `scenes/ui/hud/` contiene el HUD principal y sus paneles de misiones, interacción, avisos, calendario, dash, vínculos Garumi y selección de manos. `scenes/ui/eterium/eterium_radial_menu.tscn` contiene el menú radial de Eterium.

## Cómo se relacionan con el runtime

La escena visual del jugador mantiene los nombres de nodo `Visual/Sprite2D` y `Visual/FacingMarker`, por lo que el controlador actual sigue aplicando personalización, dirección, animaciones y efectos sin cambios de lógica. La escena visual no contiene estado de movimiento ni consulta Supabase.

Las escenas de criatura heredan las plantillas existentes `creature.tscn` y `garumi.tscn`. El juego puede seguir reemplazando la textura al configurar la entidad con los datos recibidos en runtime. Las escenas de panel del HUD contienen la estructura y el estilo; el código continúa rellenando misiones, texto y acciones.

`inventory_group.tscn` define el contenedor y la rejilla; el inventario sigue creando los slots según `slot_count`. Esto conserva la capacidad configurable.

`scenes/ui/crafting/crafting_panel.tscn` define el estado de carga, rejilla desplazable de recetas y panel de detalle/ingredientes/acción. `crafting.gd` mantiene la consulta de recetas, el renderizado dinámico de tarjetas y las operaciones de inventario. La escena de preview permite ajustar la composición sin editar el script.

`realm_menu.tscn` define el overlay, panel, cabecera y lista de destinos del menú de viaje; `realm_menu.gd` conserva la consulta de destinos desbloqueados y crea los botones según el estado real. `realm_menu_preview.tscn` añade destinos ficticios solo para inspeccionar el diseño, sin modificar el catálogo remoto.

`character_creation.tscn` contiene la estructura del formulario y utiliza `character_appearance_preview.tscn` para las capas de vista previa. Cada fila de opciones utiliza `character_appearance_option_row.tscn`; el script rellena su catálogo con los archivos disponibles y conecta la selección y el selector de color. Esto deja la geometría, los nodos y los estilos de las piezas editables sin duplicar la lógica de personalización.

## Cobertura pendiente

No todos los assets del repositorio tienen todavía una escena propia: los archivos fuente Aseprite sin exportación PNG no se convierten automáticamente en escenas visuales. Tampoco se han extraído aún todos los paneles y controles construidos dinámicamente por HUD e inventario. La lógica de entrada, minijuego, actualización de vida, selección de objetos y acciones permanece en scripts.

La personalización declara una capa `body`, pero actualmente no existe `assets/art/kingdom/Torres/Personajes/customization/body/`; por eso esa capa queda disponible en la escena pero no ofrece opciones en el catálogo. No se ha inventado ni sustituido ningún sprite corporal.
