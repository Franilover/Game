# Garlia — Mapa de refactorización y dependencias

Fecha: 2026-12-16

## Objetivo

Reducir la fragmentación del proyecto sin mezclar responsabilidades.

La estructura actual queda deliberadamente pequeña:

```
scripts/
├── characters/       Player, Entity y representación del personaje
├── creatures/        Creature y comportamiento de criaturas
├── core/             contratos y coordinación transversal del juego
├── dev/              herramientas, profiling, debug y editor
├── gameplay/         reglas y sistemas jugables
├── infrastructure/   Supabase, repositorios, autenticación, multiplayer y persistencia
├── state/            estados/runtime persistibles
├── ui/               interfaz
└── world/            generación, terreno, streaming y entidades del mundo
```

No se crean carpetas por una sola clase. Las subcarpetas dentro de gameplay/world se mantienen solo cuando agrupan un sistema real.

## Qué se eliminó de la organización anterior

### globals

Se eliminó como categoría general.

- Entity → `scripts/characters/entity.gd`
- Events → `scripts/core/events.gd`
- GameState → `scripts/core/game_state.gd`
- SceneManager → `scripts/core/scene_manager.gd`
- Auth / Multiplayer / Salas / WorldItems → `scripts/infrastructure/`
- DonesRepository / SocialRepository / IUMRepository → `scripts/infrastructure/`

### domain

Se eliminó como carpeta intermedia.

Los estados puros viven en `scripts/state/`:

- VitalState
- PlayerState
- PlayerRuntime
- PlayerIdentity
- InventoryState
- InventoryEquipment
- InventoryHotbar
- EquipmentState
- WorldState
- WorldRuntime
- DiscoveryState

Esto conserva la separación conceptual sin obligar a navegar por domain/entities/items/player/world.

### systems

Se eliminó como carpeta genérica.

- Supabase → infrastructure
- Mission / Relationship / Dialogue / Interaction → gameplay
- IUM → gameplay
- CombatSystem → gameplay
- El proyectil antiguo queda explícitamente marcado como legacy mientras se termina la migración al nuevo sistema de combate.

### presentation

Se eliminó como capa física separada para el único script que contenía.

- PlayerVisualController → `scripts/characters/`

La UI ya tiene su propia categoría física: `scripts/ui/`.

### debug / editor

Se consolidaron en:

`scripts/dev/`

El servicio global de diagnóstico `GarliaDebug` también vive en `scripts/dev/`; su autoload conserva el nombre público y sólo cambia la ruta física.

## Gameplay

```
scripts/gameplay/
├── combat/       # resolución, control y ciclo temporal del combate
├── cutscenes/    # dirección y secuencias narrativas
├── dialogue/     # diálogo y perfiles de voz
├── dones/        # reglas y efectos de Dones
├── interaction/  # interacción contextual con el mundo
├── inventory/    # runtime y control del inventario
├── ium/          # gestión runtime de IUMs
├── missions/     # gestión de misiones
├── player/       # acciones, movimiento y Eterium del jugador
└── social/       # mente NPC y relaciones
```

Los servicios que comparten una responsabilidad jugable permanecen agrupados; no se crea una carpeta por clase. La sesión de entrenamiento de barracas sigue en la raíz de gameplay porque es un módulo aislado y no justifica otra carpeta.


## World

```
scripts/world/
├── main.gd
├── world_context.gd
├── world_data.gd
├── world_generator.gd
├── world_streamer.gd
├── world_terrain.gd
├── world_terrain_areas.gd
├── zone_manager.gd
├── climate/       # simulación y presentación climática
├── entities/      # creación, gestión y spawn de entidades
├── expeditions/   # servicios de expedición
├── first_person/  # exploración y componentes de primera persona
├── interiors/     # lógica de interiores
├── kingdoms/      # Torres, Froslia y mapas de reino como Reserva Carmesí
├── npc/           # navegación y simulación de NPC del mundo
├── procedural/    # generación procedural
└── render/        # renderizado y visuales del terreno
```

Los coordinadores generales del mundo permanecen en la raíz. Los módulos especializados se agrupan por subsistema; los controladores de mapas propios de un reino viven en `kingdoms/` y conservan sus UID al moverse.


## Scenes

La estructura queda:

```
scenes/
├── SceneManager.tscn
├── characters/
├── creatures/
├── dev/
├── ui/
└── world/
```

Se corrigió el typo histórico `scenes/wold/` → `scenes/world/`.

También se actualizaron las referencias conocidas a esa ruta en GameState, WorldItems y StartMenu.

## Flujo de dependencias

```
Supabase
   ↓
infrastructure
   ↓
state / world data
   ↓
gameplay + world
   ↓
characters / creatures
   ↓
events
   ↓
ui
```

Reglas:

- Supabase sigue siendo la fuente canónica.
- State no conoce UI.
- Entity no conoce Supabase.
- Gameplay no debe modificar internals de UI.
- UI representa estado y emite comandos.
- World no contiene reglas de inventario o combate.
- CreatureAI decide intención; CombatDamage resuelve daño.
- Hotbar y Equipment permanecen separados.
- Input pasa por GameplayInputGate.
- No crear otro sistema si ya existe uno con la misma responsabilidad.

## Compatibilidad

Durante la migración se conservan los UID de los scripts movidos cuando existían archivos `.uid`.

Los movimientos se hicieron a nivel de Git para conservar el historial y evitar copias paralelas.

## Pendientes detectados

1. Revisar y migrar completamente las referencias al antiguo CombatSystem hacia CombatController.
2. La fuente `combat_projectile_legacy.gd` ya no está en el árbol; se retiró su `.uid` huérfano (`uid://ffpl6bxvst8f`) tras confirmar que no tiene referencias.
3. Revisar GameStateFacade y GameState para decidir cuándo puede desaparecer la fachada.
4. Revisar los dos shaders de prueba y los recursos de TileMapDual de desarrollo antes de eliminarlos.
5. Auditar referencias residuales a rutas antiguas mediante una pasada completa del proyecto local/Godot.
6. Mantener `architecture_v2.md` y este mapa sincronizados cuando cambie la estructura física; la sección de estructura v2 ya refleja la organización aplicada en esta rama.

### Extracción aplicada: retratos de diálogo

Se creó `scripts/gameplay/dialogue/dialogue_portrait_resolver.gd` como servicio `RefCounted` sin estado. Su responsabilidad queda limitada a:

- Resolver el NPC correspondiente al nombre del hablante, priorizando la fuente de la conversación.
- Buscar la textura de retrato usando `portrait_path`, `sprite_key`, nombre visual y nombre de registro.
- Mantener las rutas y reglas de búsqueda existentes para Torres y Froslia.

`DialogueSystem` conserva sus métodos de entrada y sigue siendo dueño de los nodos visuales: asigna la textura y decide la visibilidad según el layout. Así se mantiene la compatibilidad de sus llamadas mientras se elimina la búsqueda de recursos del controlador principal. Se añadieron comprobaciones de prioridad de fuente y búsqueda por nombre al test social de diálogo.

## Auditoría de tamaño y responsabilidades — 2026-12-16

El recuento se realizó sobre la rama `work/design-and-architecture`. Las líneas incluyen comentarios y espacios; las funciones cuentan tanto `func` como `static func`. Son señales para inspeccionar, no una medida automática de calidad.

| Archivo | Líneas / funciones | Responsabilidades que concentra | Próximo límite recomendado |
|---|---:|---|---|
| `world/npc/npc_schedule_system.gd` | 4.683 / 149 | Calendario, navegación, interiores, animación, mente, objetivos sociales, encuentros y eventos | Ya se extrajo economía. Seguir separando decisión de rutina y presentación, sin mover reservas ni estado runtime a dos propietarios. |
| `world/kingdoms/reino_torres.gd` | 4.242 / 189 | Construcción del reino, interiores, posada, editor de muebles, iluminación, clima y servicios | Extraer el ciclo de interiores/posada por contrato; conservar la escena como dueña de nodos y señales del reino. |
| `world/npc/npc_conversation_system.gd` | 3.531 / 98 | Iniciativas, acercamientos, observación, reuniones, conversaciones narrativas, reacciones y eventos | Separar selección de iniciativas y construcción de contenido narrativo después de declarar qué sistema posee cada estado. |
| `core/game_state.gd` | 3.121 / 166 | Estado de partida, persistencia, economía doméstica, progreso, mundo y distintas fachadas | Seguir con fachadas/adaptadores pequeños; no reescribir guardado ni cambiar payloads hasta tener contratos de ida y vuelta cubiertos. |
| `ui/services/building_service_ui.gd` | 3.259 / 136 | Construcción de interfaces para distintos servicios, catálogos, recetas, riesgos y expediciones | Extraer presentadores reutilizables por patrón de UI; las reglas de servicio y catálogos siguen fuera de presentación. |
| `ui/admin/admin_inventory.gd` | 2.929 / 127 | Herramientas de administración de criaturas, objetos, aldeanos, diálogos, economía, eventos, dones, edificios y tiempo | Separar paneles por dominio solo si reutilizan un controlador común; no crear un sistema alternativo de administración. |
| `world/main.gd` | 2.780 / 90 | Arranque, zonas, materialización de habitantes, cámara y composición de sistemas | Mantenerlo como composition root; mover configuración repetida a constructores ya existentes, no reglas del mundo. |
| `gameplay/dialogue/dialogue_system.gd` | 2.737 / 105 | Estado de conversación, entrada, presentación, recuerdos, selección de respuestas y acciones | Mantener una fachada pública; revisar selección/preparación contextual y entrada/presentación como límites distintos. |
| `creatures/creature_ai.gd` | 3.450 / 145 | Percepción, selección de objetivos, decisión y comportamiento ecológico | Consolidar con `CreaturePerception`, `CreatureTargetSelector`, `CreatureStateDecision` y `CreatureUtilityAI`; no crear una segunda IA. |

### Extracción aplicada: economía de rutinas NPC

Se creó `scripts/world/npc/npc_schedule_economy_service.gd` (`NPCScheduleEconomyService`, 423 líneas / 12 funciones). Se trasladaron desde `NPCScheduleSystem` las operaciones de:

- Compras de habitantes y consumo doméstico de pan.
- Salarios, bonos y acceso patrimonial.
- Producción por receta, diagnóstico, contabilidad y traslado mayorista.
- Importación diaria de harina y sincronización de existencias de Saira.

El servicio recibe por inyección el catálogo de objetos, la atmósfera, la fecha del mundo y la regla para reconocer hogares. Conserva el estado de importación diaria. `NPCScheduleSystem` mantiene el calendario, los movimientos y el momento en que se llama a estas operaciones; no mantiene una segunda implementación económica.

La extracción redujo `npc_schedule_system.gd` de 5.282 a 4.940 líneas (342 líneas menos en el coordinador). El nuevo servicio contiene la lógica transferida; la mejora principal es que la simulación de horarios ya no posee directamente las transacciones y el flujo de existencias.

### Extracción aplicada: mobiliario de interiores de Torres

Se creó `scripts/world/kingdoms/torres_room_furniture_builder.gd` (`TorresRoomFurnitureBuilder`, 254 líneas / 3 funciones). El constructor recibe la habitación, su tipo, el nodo del reino y un mapa compartido de texturas. Sus disposiciones cubren castillo, panadería, posada, vivero, herbolario, taberna, escuela, forja, archivo, biblioteca, clínica, comercio, cuartel, carpintería, almacenes, corrales, alfarería y viviendas.

La creación real de sprites, colisiones e interacciones sigue en `ReinoTorres`; el builder llama esos métodos existentes mediante el nodo propietario. Así conserva la lógica especial de la posada, el puesto contextual de Saira y las camas decorativas de la clínica, sin duplicar reglas de interacción. El vivero sigue reutilizando `TorresViveroBuilder`.

La extracción redujo `reino_torres.gd` de 4.437 a 4.242 líneas (195 líneas menos en el controlador). Se añadió `test_torres_room_furniture_builder.tscn` y se incorporó a Fast Checks para verificar distribuciones, texturas, posiciones, escalas, estaciones y decoración.

### Limpieza de helpers de AdminInventory

Se retiraron `_obtener_grupo_objeto()` y `_seleccionar_registro_dialogo()` tras confirmar que solo existían como definiciones en la rama y que el flujo actual no contiene referencias directas. Se conservaron `configurar*`, callbacks del motor y funciones de acción conectadas desde botones. El archivo quedó en 2.929 líneas / 127 funciones.

### Catálogo de artículos en BuildingServiceUI

`building_service_ui.gd` tenía cuatro UUID de materiales/armas escritos en el controlador (`Madera`, `Piedra Mediana`, `Espada de Madera`, `Espada de Piedra`). Se eliminaron y se sustituyeron por búsquedas por nombre mediante `GarliaWorldItems.buscar_item_por_nombre()`. La reparación, la carpintería y el selector de armas del cuartel consultan ahora los índices del catálogo cargado; si el artículo falta, las acciones correspondientes quedan deshabilitadas o el artículo se omite.

Se añadió `tests/ui/test_building_service_catalog_resolution.tscn`, que reconstruye el catálogo con IDs diferentes, prueba materiales y armas, y comprueba la ausencia de artículos. Así verifica que no existe una segunda copia local de la identidad de esos artículos.

Los importes del cuartel (espadas 30/60, licencia y reparaciones), clínica y encargo de carpintería siguen siendo tarifas del servicio. El snapshot actual de `items_game` no aporta esos precios como propiedades canónicas. `GarliaCommerceService` también conserva una tabla de precios de referencia para el comercio general; no se fusionaron ambos contextos en esta pasada porque no son la misma regla de venta. La siguiente revisión debe decidir dónde configurar las tarifas de servicio, manteniendo la autoridad de Supabase cuando esos valores se trasladen al catálogo.

### Extracción aplicada: presentación de animaciones NPC

Se creó `scripts/world/npc/npc_schedule_animation_presenter.gd` (`NPCScheduleAnimationPresenter`, 312 líneas / 12 funciones). Ahora posee los ciclos de animación interior de trabajo, descanso y postura, además de los idles exteriores por personalidad. También centraliza el inicio y la cancelación de sus tweens y la restauración de los transforms del sprite.

El presentador recibe por inyección la búsqueda de muebles y la regla que distingue hogares. Reutiliza las preferencias de mobiliario de `NPCScheduleRules`; no busca NPC, no elige rutinas, no decide destinos y no reserva estaciones. El planificador conserva el orden de ejecución y delega la presentación visual.

Los tweens de ocio exterior ahora pertenecen al nodo NPC que animan, de modo que se destruyen junto con la criatura. Se añadió una prueba de ciclo de vida que verifica inicio, cancelación, limpieza de metadata y restauración de posición/rotación en animaciones interiores y exteriores.

Con ambas extracciones, `npc_schedule_system.gd` queda en 4.683 líneas / 149 funciones: 599 líneas menos en el coordinador que al inicio de esta auditoría. Los dos módulos separados suman 735 líneas y contienen responsabilidades que antes estaban mezcladas en el planificador.

### Limpieza de código comprobado como no utilizado

En esta pasada se retiraron únicamente declaraciones cuya referencia en el archivo era la propia declaración:

- El preload de `TORRES_TILEMAP_LAYOUT` en `reino_torres.gd`. La clase `torres_tilemap_layout.gd` se conserva: sigue siendo utilizada por herramientas editoriales.
- Los preloads `TORRES_TILEMAP_LAYOUT` y `TORRES_ART_ROOT` de `reino_torres.gd`; el script de layout se conserva porque lo usan las herramientas editoriales.
- El preload `FONT_PIXEL` de `npc_conversation_system.gd`, después de separar la presentación de burbujas.
- Los campos `_titulo` y `_botones` de `admin_inventory.gd`; los controles de velocidad usan su propia variable `_botones_velocidad_tiempo`.
- El preload `PIXEL_UI_THEME` y el campo `_guardian_dano_tiempo` de `abismo_expedition.gd`.

También se eliminaron tres fachadas privadas del planificador que quedaron sin llamadas después de mover la economía: `_obtener_perfil_economico_npc`, `_abastecer_ingredientes_desde_saira` y `es_actividad_horneado_pan`. La función de horneado permanece en el servicio económico que ahora la utiliza.

Los tres campos exportados de especie que el análisis estático no encontró usados dentro de `creature_ai.gd` se conservaron. Antes de quitarlos hay que confirmar que ningún perfil externo, escena, dato o herramienta de administración los configure.

La prueba `test_offline_world_snapshot.gd` también tenía expectativas antiguas (81 objetos / 30 recetas). El snapshot vigente contiene 82 objetos / 31 recetas, por lo que se actualizó el contrato de test sin cambiar el catálogo.

### Contenido narrativo incrustado en NPCConversationSystem

`npc_conversation_system.gd` conserva los catálogos `ACONTECIMIENTOS_DIARIOS`, `CONVERSACIONES_REUNION_CASTILLO`, `CONVERSACIONES` y `CONVERSACIONES_HABITANTES`. Las referencias internas confirman que se usan tanto al elegir intervenciones del mundo como al construir el catálogo narrativo del panel de administración. Son datos activos, no funciones muertas.

La función `cumple_activacion_historia()` tiene un cuerpo corto; el bloque largo que aparece a continuación son esos catálogos. Por eso no debe contarse como una función de cientos de líneas ni eliminarse al limpiar el controlador. El siguiente paso, cuando se migre este contenido, es definir una única fuente en WorldData/Supabase y conservar una política de fallback/versionado. No copiarlo a otro archivo JSON como segunda autoridad.

### Orden de trabajo recomendado

1. **P1 — NPCScheduleSystem:** dividir primero `_aplicar_rutina` (379 líneas), `_aplicar_variacion_tiempo_libre` (332) y `_actualizar_rutina_interior` (256) por fases puras de selección y fases de aplicación. Antes de extraer, documentar quién posee las reservas de puesto, las rutas y la metadata de cada NPC.
2. **P1 — ReinoTorres:** separar la coordinación de interiores/posada de la construcción y ambiente exterior. La escena debe conservar una sola autoridad para cada nodo y sus colisiones.
3. **P1 — NPCConversationSystem:** delimitar iniciativa autónoma, reunión narrativa y reacción ambiental; reutilizar el presentador de burbujas que ya existe.
4. **P2 — GameState:** mapear métodos por área y migrar hacia repositorios/fachadas específicas sin alterar los payloads de guardado ni la fuente canónica Supabase.
5. **P2 — BuildingServiceUI y AdminInventory:** detectar patrones visuales realmente repetidos antes de crear presentadores comunes.
6. Cada extracción debe traer prueba de contrato o de runtime para la ruta afectada, conservar UID cuando corresponda y revisar referencias en scripts, escenas, recursos, autoloads y llamadas dinámicas.

No se deben borrar funciones solo porque tengan pocas llamadas o moverlas solo para reducir el número de líneas. Una función se elimina cuando no tiene referencias reales, carga dinámica, conexiones por nombre, contrato de escena ni uso desde tests/editor. Una extracción se acepta cuando el servicio tiene entradas/salidas claras y un único dueño del estado.

## Criterio

Una carpeta debe existir porque ayuda a responder inmediatamente:

"¿Qué tipo de cosa vive aquí?"

Si la respuesta es solamente "porque en arquitectura sonaba bien", la carpeta debe desaparecer.


### Extracción aplicada: variantes por personalidad y relación

Se creó `scripts/gameplay/dialogue/dialogue_personality_resolver.gd` como servicio `RefCounted` sin estado. Recibe el servicio social, el NPC y las variantes narrativas de la línea; aplica los mismos umbrales, pesos, desempate estable y prioridad de texto de relación que antes estaban dentro de `DialogueSystem`. El controlador conserva `_resolver_texto_por_personalidad()` como fachada para no alterar sus puntos de llamada.

La extracción no modifica los datos de personalidad, las relaciones persistidas ni el contenido narrativo. La variante usada sigue siendo la que llega en cada línea/opción desde los datos ya cargados.


### Extracción aplicada: presentación de conversaciones ambientales

Se creó `scripts/world/npc/npc_conversation_bubble_presenter.gd` (`RefCounted`) para encapsular la caché y creación de burbujas, su ajuste al viewport y su ocultación. `NPCConversationSystem` conserva las funciones anteriores como fachadas y sigue decidiendo cuándo mostrar/ocultar cada intervención. El presenter recibe el viewport desde el controlador; no busca NPC, no avanza temporizadores y no modifica diálogos, relaciones ni rutinas.
