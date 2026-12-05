# Garlia — Mapa de refactorización y dependencias

Fecha: 2026-10-04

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

## Siguiente refactor: límites de responsabilidad

La inspección estática de esta rama encontró varios controladores grandes. El tamaño por sí solo no justifica dividirlos: antes hay que conservar el orden de ejecución, las señales, las dependencias y los contratos con las escenas.

| Archivo | Tamaño observado | Diagnóstico inicial | Dirección de refactor |
|---|---:|---|---|
| `gameplay/dialogue/dialogue_system.gd` | 4.569 líneas / 126 funciones | Mezcla ciclo de diálogo, entrada táctil, selección contextual, recuerdos, retratos y construcción visual | Separar primero presentación/entrada de la selección y preparación de diálogos; mantener un único coordinador público |
| `world/npc/npc_conversation_system.gd` | 3.159 líneas / 79 funciones | Agrupa iniciativas, acercamientos, conversaciones de reuniones, reacciones y eventos comunitarios | Extraer módulos de iniciativas/reuniones y reacciones solo después de mapear sus estados compartidos |
| `world/npc/npc_schedule_system.gd` | 3.190 líneas / 91 funciones | Combina selección de rutinas, movimiento, actividad interior, animaciones y agrupación social | Separar presentación/animación de la decisión de rutina y navegación; no duplicar el estado de cada NPC |
| `world/main.gd` | 2.397 líneas / 78 funciones | Coordina arranque, zonas, materialización de NPC, cámara y configuración de sistemas | Mantenerlo como composition root; extraer configuración por subsistema sin trasladar reglas de dominio |
| `creatures/creature_ai.gd` | 3.343 líneas / 141 funciones | Contiene ciclo de decisión, percepción, estados y respuestas ecológicas; ya existen componentes auxiliares de percepción, selección y decisión | Consolidar responsabilidades con los componentes existentes antes de crear otros; evitar una segunda IA paralela |

### Orden y límites

1. **P1 — Diálogo:** mapear quién es dueño de la selección de datos, el estado de conversación y la vista. No mover datos canónicos ni duplicar lógica contextual.
2. **P1 — NPC:** separar decisión de rutina, navegación y presentación; conservar el calendario y las reservas de actividad como una sola fuente runtime.
3. **P1 — CreatureAI:** revisar qué responsabilidades ya están delegadas a `CreaturePerception`, `CreatureTargetSelector`, `CreatureStateDecision` y `CreatureUtilityAI`; evitar una migración cosmética.
4. **P2 — Main:** reducir coordinación solo cuando los puntos de entrada estén identificados y los nodos de escena mantengan sus contratos.
5. Cada extracción debe ser un commit pequeño, conservar UID cuando corresponda y comprobar referencias de scripts, escenas, recursos, autoloads y cargas dinámicas. La validación estática no sustituye una importación y ejecución en Godot.

**No se dividieron estos archivos en esta pasada.** La revisión confirma oportunidades, pero no demuestra todavía límites seguros de extracción; hacer cortes a ciegas podría alterar rutinas NPC, diálogos, IA o rendimiento.

## Criterio

Una carpeta debe existir porque ayuda a responder inmediatamente:

"¿Qué tipo de cosa vive aquí?"

Si la respuesta es solamente "porque en arquitectura sonaba bien", la carpeta debe desaparecer.


### Extracción aplicada: variantes por personalidad y relación

Se creó `scripts/gameplay/dialogue/dialogue_personality_resolver.gd` como servicio `RefCounted` sin estado. Recibe el servicio social, el NPC y las variantes narrativas de la línea; aplica los mismos umbrales, pesos, desempate estable y prioridad de texto de relación que antes estaban dentro de `DialogueSystem`. El controlador conserva `_resolver_texto_por_personalidad()` como fachada para no alterar sus puntos de llamada.

La extracción no modifica los datos de personalidad, las relaciones persistidas ni el contenido narrativo. La variante usada sigue siendo la que llega en cada línea/opción desde los datos ya cargados.


### Extracción aplicada: presentación de conversaciones ambientales

Se creó `scripts/world/npc/npc_conversation_bubble_presenter.gd` (`RefCounted`) para encapsular la caché y creación de burbujas, su ajuste al viewport y su ocultación. `NPCConversationSystem` conserva las funciones anteriores como fachadas y sigue decidiendo cuándo mostrar/ocultar cada intervención. El presenter recibe el viewport desde el controlador; no busca NPC, no avanza temporizadores y no modifica diálogos, relaciones ni rutinas.
