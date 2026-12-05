# Garlia — Estructura de archivos objetivo v1

Estado: propuesta operativa para la fase de reorganización.
Rama de trabajo: `work/design-and-architecture`.

## 1. Criterios

- Supabase conserva la autoridad sobre el canon, catálogos y datos persistentes.
- Godot conserva ejecución, presentación, simulación y cachés runtime.
- No se crea una carpeta por clase ni por moda arquitectónica.
- Una carpeta física debe agrupar varias piezas relacionadas o representar un límite real.
- Scenes, scripts y assets se organizan por dominio/función; no se exige que cada ruta tenga un espejo exacto.
- Los UID de Godot (`.uid`) se conservan al mover scripts.
- Los movimientos se realizan en lotes pequeños y cada lote debe poder validarse.
- No se elimina código por ausencia de referencias textuales: también se revisan cargas dinámicas, escenas, autoloads, grupos, señales y herramientas.
- No se mezclan cambios de arquitectura con cambios de gameplay, canon o rendimiento.

## 2. Estructura objetivo

La estructura objetivo parte de la organización existente. No implica crear todas las carpetas de inmediato.

```text
/
├── .github/
│   └── workflows/            # Comprobaciones automáticas de Godot y calidad
├── EXPORT/                  # Destino de export_presets.cfg (exportación desde el editor)
├── addons/                  # Plugins de terceros y herramientas de editor
├── assets/
│   ├── art/                 # Arte fuente y exportado
│   ├── fonts/
│   ├── materials/
│   ├── shaders/             # Shaders usados por recursos del juego
│   └── tilesets/
├── data/                    # Snapshots y datos locales distribuibles; nunca canon alternativo
├── dist/                    # Artefactos generados por tools/build_release.*
├── docs/
│   ├── architecture/
│   ├── contracts/
│   ├── gameplay/
│   ├── multiplayer/
│   └── technical/
├── resources/               # Recursos .tres compartidos y datos serializados de Godot
├── scenes/
│   ├── SceneManager.tscn     # Escena singleton/arranque; se mantiene aquí por ser única
│   ├── characters/
│   ├── creatures/
│   ├── dev/
│   ├── garumis/
│   ├── previews/
│   ├── story/
│   ├── ui/
│   │   ├── character_creation/ # Formulario y preview de apariencia
│   │   ├── crafting/           # Fabricación y panel de recetas
│   │   ├── eterium/            # Menú radial de acciones de Eterium
│   │   ├── garumis/            # Enciclopedia y centro de vínculo de Garumis
│   │   ├── hud/                # HUD principal y componentes visuales
│   │   ├── inventory/          # Panel, ranuras, equipo, hotbar y cofres
│   │   ├── ium_lab/            # Simulador visual de IUMs
│   │   ├── menus/              # Menús de arranque, pausa, muerte, reinos y ajustes
│   │   ├── mobile/             # Controles táctiles
│   │   ├── multiplayer/        # Administración de servidores comunitarios
│   │   └── research_lab/       # Laboratorio de investigación
│   └── world/
│       ├── entities/           # Escenas de objetos y props materializados
│       ├── expeditions/
│       ├── first_person/        # Escenas y componentes de exploración 2.5D/3D
│       ├── interiors/           # Escenas de hogares e interiores
│       └── kingdoms/
├── scripts/
│   ├── characters/          # Entidades y presentación/comportamiento del personaje
│   ├── creatures/           # Criaturas y su comportamiento
│   ├── core/                # Contratos y coordinación transversal
│   ├── dev/                 # Debug global, profiling y herramientas de desarrollo
│   ├── gameplay/            # Reglas jugables
│   │   ├── combat/
│   │   ├── cutscenes/          # Director y recursos de secuencia narrativa
│   │   ├── dialogue/           # Control de diálogo y perfiles de voz
│   │   ├── dones/
│   │   ├── interaction/
│   │   ├── inventory/
│   │   ├── ium/                 # Gestión runtime de IUMs
│   │   ├── missions/            # Gestión y persistencia de misiones
│   │   ├── player/
│   │   └── social/              # Relaciones y simulación mental de NPC
│   ├── infrastructure/      # Supabase, repositorios, autenticación, red y persistencia
│   ├── shared/               # Utilidades transversales usadas por varios dominios
│   │   ├── animation/
│   │   └── assets/
│   ├── state/               # Estado runtime y serializable
│   ├── ui/                  # Controladores de presentación
│   │   ├── admin/              # Herramientas de administración del jugador y el inventario
│   │   ├── character_creation/ # Controlador del formulario de personaje
│   │   ├── commerce/            # Tiendas y mercado de NPC
│   │   ├── crafting/           # Controlador de la interfaz de fabricación
│   │   ├── dones/              # Selector, quickbar y panel administrativo de Dones
│   │   ├── eterium/            # Menú radial de acciones y habilidades de Eterium
│   │   ├── garumis/            # Controladores del Garudex y vínculos
│   │   ├── hud/                # Controlador central del HUD
│   │   ├── inventory/          # Inventario, mapa, relaciones y cofres
│   │   ├── ium_lab/            # Controlador del simulador de IUMs
│   │   ├── menus/              # Controladores de pantallas de menú
│   │   ├── mobile/             # Controles táctiles
│   │   ├── multiplayer/        # Administración de servidores comunitarios
│   │   └── research_lab/       # Controlador del laboratorio de investigación
│   └── world/               # Mundo, terreno, streaming, navegación y generación
│       ├── climate/            # Reloj, simulación y presentación del clima
│       ├── entities/           # Gestión y materialización de entidades
│       ├── expeditions/
│       ├── first_person/       # Controladores y componentes de exploración 2.5D/3D
│       ├── interiors/          # Interiores de hogares y edificios
│       ├── kingdoms/
│       ├── npc/                 # Horarios, navegación y conversaciones del mundo
│       ├── procedural/
│       └── render/
├── supabase/                # Migraciones, configuración y contratos backend
├── tests/
├── tools/
└── project.godot
```

## 3. Decisiones de organización

### Scripts

Se conserva la división actual entre `characters`, `creatures`, `core`, `dev`, `gameplay`, `infrastructure`, `shared`, `state`, `ui` y `world`.

No se crea una carpeta física `domain` ni una carpeta genérica `systems`. El concepto de dominio se expresa mediante las carpetas que ya describen la responsabilidad real. `shared/` queda reservado para utilidades transversales concretas, como el controlador de animación de sprites y la biblioteca de recursos; no debe convertirse en un depósito de código sin ubicación definida.

Las subcarpetas se crean cuando hay un grupo de archivos relacionado. No se debe anidar un archivo aislado sólo para que el árbol parezca uniforme.

### Scenes

Las escenas se agrupan por tipo de escena. Los reinos están en `scenes/world/kingdoms/`, las expediciones en `scenes/world/expeditions/` y el conjunto 2.5D/3D en `scenes/world/first_person/`. Los movimientos conservaron los UID presentes y actualizaron las referencias explícitas de runtime, herramientas, pruebas, CI y documentación.

Garumis mantienen su categoría separada de criaturas mientras su modelo de interacción y naturaleza de juego siga siendo distinto.

### Assets y shaders

Inventario confirmado en esta rama:
- `assets/shaders/`: ocho shaders del juego (`agua_marina`, `agua_marina_navegacion`, `bosque_superficie`, `nieve_pisadas`, `pradera_ondas`, `pradera_superficie`, `tierra_superficie`, `vegetacion_viento`) y sus archivos `.uid`.
- `tests/fixtures/rendering/`: `grass_detail_test.gdshader` con su `.uid`, y `grass_overlay_test.svg` con su `.import`. Son recursos de prueba, separados de los shaders y assets de producción.

**Decisión aplicada:** `assets/shaders/` queda como ubicación de los shaders que usan los recursos del juego. Los dos recursos de prueba aislados se agruparon en `tests/fixtures/rendering/`; se conservaron los archivos fuente, el UID del shader y la metadata de importación del SVG, actualizando `source_file` a la nueva ruta. No se eliminó ningún recurso.

Antes de consolidar, revisar referencias en `.tscn`, `.tres`, scripts, materiales y archivos `.import`; conservar los UID y metadata de importación cuando correspondan.

### NPC

El comportamiento NPC está distribuido entre `scripts/world`, `scripts/gameplay` y `scripts/ui`. La auditoría de la rama `work/design-and-architecture` confirmó estas responsabilidades y dependencias:

| Archivo actual | Responsabilidad observada | Dependencias / puntos de entrada | Criterio de ubicación |
|---|---|---|---|
| `scripts/gameplay/social/npc_mind.gd` | Estado mental, necesidades, rasgos, aprendizaje y evaluación de actividades | Autoload `NPCMind` declarado en `project.godot`; usa `GameState` y el guardado runtime | Módulo de simulación social, separado de la navegación y de la UI |
| `scripts/gameplay/social/relationship_system.gd` | Relaciones, recuerdos y reglas sociales | Autoload `RelationshipSystem`; configurado desde `scripts/world/main.gd` mediante repositorio social, GameState y atmósfera | Módulo social; consume el repositorio de `scripts/core/` y permanece separado de UI |
| `scripts/gameplay/dialogue/npc_voice_profile.gd` | Adaptación de voz y variantes de intercambios | Preload desde `dialogue_system.gd` y `npc_conversation_system.gd` | Es lógica de expresión; revisar por separado de los datos de diálogo |
| `scripts/gameplay/dialogue/dialogue_system.gd` | Presentación y flujo de diálogo con el jugador, acciones, respuestas y tienda contextual | Nodo `Systems/DialogueSystem` de la escena principal; configurado desde `main.gd`; carga UI de tiendas y perfil de voz | Su ubicación actual en gameplay mezcla reglas y presentación; no mover hasta separar responsabilidades o definir un destino único |
| `scripts/world/npc/npc_navigation_system.gd` | Malla de navegación, geometría y cálculo de rutas | Nodo `Systems/NPCNavigationSystem`; usado por el sistema de horarios | Pertenece a `scripts/world/npc/`, junto con los sistemas de horarios y conversación |
| `scripts/world/npc/npc_schedule_rules.gd` | Funciones puras para horarios y validación de días/horas | Preload desde `npc_schedule_system.gd`; el sistema principal también consulta ubicaciones y hogares estáticos | Pertenece a `scripts/world/npc/`; las reglas siguen separadas de los datos de horarios que deben venir de Supabase |
| `scripts/world/npc/npc_schedule_system.gd` | Rutinas, destinos, hogares, coordinación de movimiento y actualización periódica | Nodo `Systems/NPCScheduleSystem`; preload desde `main.gd`; depende de navegación, relaciones, atmósfera y zona | Pertenece a `scripts/world/npc/`; su escena y preload de `main.gd` ya apuntan a la ruta agrupada |
| `scripts/world/npc/npc_conversation_system.gd` | Encuentros ambientales, conversaciones entre NPC y activación de acontecimientos narrativos | Nodo `Systems/NPCConversationSystem`; configurado y conectado desde `main.gd`; usa perfil de voz y relaciones | Responsabilidad mixta world/social; permanece junto al módulo de simulación, separado del contenido y del perfil de voz |
| `scripts/ui/inventory/relationships.gd` | Vista de relaciones y selección de habitantes | UI; consume `WorldData` y el servicio de relaciones configurado externamente | Debe permanecer en ui; no trasladar reglas sociales a este controlador |

**Dependencias de escena y arranque confirmadas:**
- `project.godot` registra `RelationshipSystem` y `NPCMind` como autoloads con rutas explícitas.
- `scripts/world/main.gd` obtiene los nodos `Systems/NPCScheduleSystem`, `Systems/NPCNavigationSystem`, `Systems/NPCConversationSystem` y `Systems/DialogueSystem`.
- `main.gd` precarga `npc_schedule_system.gd` para consultar hogares y ubicaciones incluso durante la creación y sincronización de NPC.
- `npc_schedule_system.gd` precarga tanto las reglas de horario como el script de navegación.
- El sistema de conversación y el de diálogo precargan el perfil de voz desde gameplay.

**Límite de alcance:** el grupo se trasladó físicamente a `scripts/world/npc/` después de revisar la escena principal, las referencias serializadas, las pruebas y los workflows. El movimiento no extrae funciones ni altera la simulación. Sigue siendo necesario separar en una tarea independiente las decisiones sobre qué horarios, ubicaciones y expresiones son contenido que debe proceder de Supabase. Las posiciones y hogares que hoy aparecen como constantes en el sistema de horarios no se convertirán automáticamente en canon ni se migrarán a la base de datos como parte de esta reorganización.

Los componentes NPC que permanecen en `gameplay` y `ui` siguen ubicados por responsabilidad y dependencias, no por el prefijo `npc_`.

## 4. Elementos retenidos tras auditoría

| Ubicación actual | Decisión | Motivo |
|---|---|---|
| `scenes/SceneManager.tscn` | Mantener en la raíz de `scenes/` | Es el único recurso de arranque/autoload en esa ubicación; no se crea una carpeta para un solo archivo |
| `scripts/world/npc_*.gd` | Mantener en sus ubicaciones actuales | Sus responsabilidades y dependencias atraviesan gameplay, mundo, UI, autoloads y recursos serializados; moverlos en bloque no sería seguro sin separar primero el acoplamiento |

## 5. Migración aplicada

- `scripts/ai/garumi_brain.gd` y su `.uid` se trasladaron a `scripts/creatures/garumi_brain.gd` y `.uid`.
- `docs/gameplay/garumis_ia_configuracion.md` y `.github/workflows/garumi-encyclopedia-test.yml` apuntan a la nueva ruta.
- El UID `uid://boonuyc1xavn3` se conservó.
- `scenes/kingdom/reino_torres.tscn` y `reino_froslia.tscn` se trasladaron a `scenes/world/kingdoms/`.
- `scenes/world/expedicion_bosque.tscn`, `expedicion_mar.tscn` y `expedicion_saltus.tscn` se trasladaron a `scenes/world/expeditions/`; se actualizaron sus rutas en `ZoneManager` y documentación.
- `combat_system.gd` se trasladó a `scripts/gameplay/combat/`; `interaction_system.gd` y `watering_interactable.gd` a `scripts/gameplay/interaction/`. Se actualizaron escenas, consumidores, pruebas, documentación y triggers de CI, conservando los UID.
- `world_terrain_visual.gd` se trasladó a `scripts/world/render/`; `editor_sprite_fit.gd` a `tools/editor/`. Se actualizaron las escenas de mundo y las referencias de mapas y pruebas, conservando sus UID.
- Los scripts exclusivos de expediciones (bosque, mar y Saltus) se agruparon en `scripts/world/expeditions/`; se actualizaron sus escenas, preloads, pruebas y herramientas, conservando sus UID.
- `building_interior_style.gd` y su `.uid` se agruparon con los controladores de interiores en `scripts/world/interiors/`.
- Las rutas visuales del catálogo de muebles del hogar se corrigieron a `assets/art/kingdom/Torres/Edificios/Muebles/`; `hogar.tscn` también apunta al renderizador actual y a `Casa_Comun.png` en `assets/art/kingdom/Torres/Edificios/`, conservando el UID de la textura.
- `hogar_zone.gd` y `hogar_interior.gd`, junto con sus `.uid`, se agruparon en `scripts/world/interiors/`; la escena pasó a `scenes/world/interiors/hogar.tscn`, y se actualizaron `ZoneManager`, `tests/persistence/test_home_interior_persistence.gd` y `tests/world/test_hogar_calendar_furniture.gd`.
- Los seis controladores de exploración en primera persona se agruparon en `scripts/world/first_person/`, y las seis escenas que forman ese conjunto en `scenes/world/first_person/`; se actualizaron referencias de escenas demo, componentes y sesión, conservando los UID de scripts.
- `casa_prueba.gd`, una herramienta temporal de comprobación visual, se trasladó a `scripts/dev/` y `mundo_abierto.tscn` actualiza su referencia.
- `start_menu.gd`, `pause_menu.gd`, `death_menu.gd`, `realm_menu.gd`, `save_selector.gd` y `settings_panel.gd`, junto con sus `.uid`, se agruparon en `scripts/ui/menus/`; las seis escenas correspondientes se agruparon en `scenes/ui/menus/`, y se actualizaron el arranque en `project.godot`, la escena principal, las vistas previas, los enlaces internos y las pruebas.
- `mobile_controls.gd` y su `.uid` se agruparon en `scripts/ui/mobile/`, junto con `mobile_controls.tscn` en `scenes/ui/mobile/`; se actualizaron el HUD y la prueba de controles táctiles.
- `crafting.gd` y su `.uid` se agruparon en `scripts/ui/crafting/`; `crafting_panel.tscn` pasó a `scenes/ui/crafting/`, y se actualizaron la escena de inventario y la preview de crafting.
- `character_creation.gd` y su `.uid` se agruparon en `scripts/ui/character_creation/`; el formulario, la preview de apariencia y la fila de opciones se agruparon en `scenes/ui/character_creation/`, y se actualizaron las escenas de inicio y selector de partidas.
- `hud.gd` y sus `.uid` se agruparon en `scripts/ui/hud/`; el HUD principal y sus nueve escenas auxiliares se agruparon en `scenes/ui/hud/`, y se actualizaron las referencias de la escena principal, los preloads del controlador y la preview de componentes.
- `dones_admin_panel.gd`, `dones_quickbar.gd` y `dones_selector.gd`, junto con sus `.uid`, se agruparon en `scripts/ui/dones/`; se actualizaron las referencias de `admin_inventory.gd` y las dos pruebas de UI de Dones.
- `inventory.gd`, `inventory_slot.gd`, `inventory_equipment_slot.gd`, `hotbar.gd` y `hogar_chest_inventory.gd`, junto con sus `.uid`, se agruparon en `scripts/ui/inventory/`; las escenas correspondientes se agruparon en `scenes/ui/inventory/` y se actualizaron sus referencias en la escena principal, el interior del hogar y las pruebas.
- `dialogue_system.gd` y `npc_voice_profile.gd`, junto con sus `.uid`, se agruparon en `scripts/gameplay/dialogue/`; se actualizaron la escena principal, la conversación NPC y las pruebas de diálogo.
- `cutscene_director.gd` y `cutscene_sequence.gd`, junto con sus `.uid`, se agruparon en `scripts/gameplay/cutscenes/`; se actualizaron `main.gd`, los cuatro recursos de secuencia y los filtros del workflow.
- `world_atmosphere.gd`, `world_climate_system.gd` y `world_climate_visuals.gd`, junto con sus `.uid`, se agruparon en `scripts/world/climate/`; se actualizaron sus recursos externos en `scenes/world/main.tscn` y los preloads de `tests/world/test_world_climate_system.gd`.
- `world_entity_factory.gd`, `world_entity_manager.gd`, `world_entity_spawner.gd`, `world_spawn_rules.gd`, `world_prop.gd` y `world_item.gd`, junto con sus `.uid`, se agruparon en `scripts/world/entities/`. Las escenas `world_prop.tscn` y `world_item.tscn` se agruparon en `scenes/world/entities/`; se actualizaron `mundo_abierto.tscn`, `GarliaWorldItems`, `WorldEntityFactory` y las pruebas que cargaban los scripts por ruta.
- El componente de colocación manual de criaturas y su escena de editor se trasladaron a `scripts/creatures/creature_placement.gd` y `scenes/creatures/creature_placement.tscn`, conservando el UID del script.
- Los controladores y recursos de reino se agruparon en `scripts/world/kingdoms/`; `torres_muralla_editor.gd` se movió a `tools/editor/` y `world_sprite_occlusion.gd` a `scripts/world/render/`. Se conservaron UID y se actualizaron escenas, preloads, pruebas y CI.
- Se actualizaron referencias explícitas en `ZoneManager`, la herramienta de edición de Torres, pruebas y workflow de CI.
- El UID `uid://dwd4yfnicinhj` de la escena de Torres se conservó sin cambios.
- `shaders/grass_detail_test.gdshader` y `assets/shader/grass_overlay_test.svg` se agruparon en `tests/fixtures/rendering/`, conservando el UID y la metadata de importación.
- `documentacion/ARQUITECTURA_RENDER_GARLIA.md` se trasladó a `docs/architecture/ARQUITECTURA_RENDER_GARLIA.md`.
- `README.txt` y `docs/Estado` se archivaron en `docs/technical/` con una advertencia histórica; se añadió un `README.md` actual en la raíz.
- `ium_lab.tscn` pasó a `scenes/ui/ium_lab/` y su controlador junto con el `.uid` a `scripts/ui/ium_lab/`; se actualizó la referencia serializada en `scenes/world/main.tscn`, conservando el UID `uid://ium_lab_gd`.
- El administrador de servidores comunitarios y su `.uid` pasaron a `scripts/ui/multiplayer/`, con su escena en `scenes/ui/multiplayer/`; se actualizó el preload del menú de inicio y la referencia de script de la escena, conservando el UID original.
- El menú radial de Eterium y su `.uid` pasaron a `scripts/ui/eterium/`, con su escena en `scenes/ui/eterium/`; se actualizaron `main.gd` y las dos previews que lo instancian, conservando el UID original.
- El laboratorio de investigación y su `.uid` pasaron a `scripts/ui/research_lab/`, con su escena en `scenes/ui/research_lab/`; se actualizó la referencia de Torres, conservando el UID original.
- Los controladores del mapa y relaciones, junto con sus `.uid`, pasaron a `scripts/ui/inventory/`; los controladores de administración del jugador y del inventario se agruparon en `scripts/ui/admin/`. Se actualizaron la escena principal, la escena de inventario y la prueba de scroll, conservando los UID originales.
- Los controladores del centro de Historia, navegación y la introducción de Reserva Carmesí, junto con sus `.uid`, pasaron a `scripts/ui/story/`; se actualizaron las escenas narrativas, conservando los UID originales.
- `npc_mind.gd` y `relationship_system.gd`, junto con sus `.uid`, se agruparon en `scripts/gameplay/social/`; se actualizaron los autoloads de `project.godot` y los preloads de `tests/persistence/test_npc_mind_core.gd`, conservando ambos UID y sin alterar la lógica social.
- `mission_manager.gd` y su `.uid` se agruparon en `scripts/gameplay/missions/`; se actualizó el autoload `MissionManager` y su prueba de contrato.
- `ium_manager.gd` y su `.uid` se agruparon en `scripts/gameplay/ium/`; se actualizó su referencia serializada en `scenes/world/main.tscn`.
- Las interfaces de tiendas y mercado de NPC, junto con sus `.uid`, se agruparon en `scripts/ui/commerce/`. Los controladores de servicios de edificios y Archivo Real, junto con sus `.uid`, pasaron a `scripts/ui/services/`; se actualizaron los preloads de Torres y se conservaron los UID originales.

## 6. Orden de migración

1. Congelar el árbol base de esta rama y registrar el commit de partida.
2. Inventariar rutas, UID, autoloads, clases globales, referencias de escenas y cargas dinámicas.
3. Resolver las convenciones de assets, shaders, scenes y scripts.
4. Migrar grupos pequeños conservando los UID.
5. Corregir referencias explícitas y rutas serializadas.
6. Validar importación, parseo, carga de escenas y pruebas afectadas.
7. Actualizar documentación y mapa de rutas.
8. Repetir por dominio hasta completar la migración.

## 7. Validación mínima por lote

- Ninguna referencia `res://` al path anterior queda sin resolver.
- Los `.uid` de scripts movidos se conservan.
- `project.godot` mantiene autoloads, plugins y escena principal válidos.
- Las escenas afectadas se pueden cargar.
- Los recursos importados mantienen sus rutas y metadatos.
- Las pruebas de contrato relacionadas siguen pasando.
- No cambian datos canónicos ni migraciones de Supabase.
- No se introduce trabajo adicional por frame ni carga síncrona nueva.

## 8. Fuera de alcance

Esta fase no rediseña mecánicas, IA, combate, guardado, streaming ni contenido narrativo. Tampoco modifica tablas, políticas o datos de Supabase. Si la auditoría descubre un problema funcional, se documenta y se separa de la migración salvo que impida validar una ruta.

## 9. Fuente de verdad documental

Este archivo define la convención física de carpetas para la migración. Los documentos de arquitectura describen responsabilidades y dependencias; no deben mantener árboles de carpetas contradictorios. Al cerrar cada lote se actualizan los documentos que dependan de las rutas cambiadas.

### Extracción aplicada: normalización de opciones de ocio

En esta iteración se separó la limpieza estructural de las opciones de ocio de la validación de destinos del mundo.

- `NPCScheduleRules.normalizar_opciones_ocio()` descarta entradas que no sean diccionarios o no tengan identificador, normaliza el identificador y la ubicación, aplica `plaza` como destino predeterminado y duplica los datos para no mutar el catálogo de origen.
- `NPCScheduleSystem.filtrar_opciones_ocio_validas()` conserva su punto de entrada, delega la normalización y sigue comprobando que cada destino exista en `POSICIONES`.
- La comprobación de alcanzabilidad permanece en `_filtrar_opciones_ocio_alcanzables()`, donde sí intervienen la posición del NPC, la zona y la malla de navegación.
- La elección final, memoria de decisiones, necesidades, rasgos, hábitos y resultados de actividad permanecen en la capa de simulación. No se ha trasladado esa lógica ni se han alterado los catálogos.

La prueba `tests/world/test_npc_schedule_rules.gd` cubre normalización, descarte de entradas inválidas, destino predeterminado, no mutación del origen y separación entre normalización pura y existencia real del destino.

**Validación:** cambio publicado; pendiente de ejecución con Godot y de una ejecución asociada de GitHub Actions.

### Extracción aplicada: preferencias de mobiliario

En el commit `1a4a63c` se trasladó la clasificación de mobiliario por intención de actividad desde `NPCScheduleSystem` a `NPCScheduleRules`.

- La regla ya no depende del sistema de simulación ni de una escena.
- Se conservaron las mismas categorías, coincidencias de texto y orden de preferencia.
- `NPCScheduleSystem.obtener_preferencias_mueble_actividad()` permanece como punto de compatibilidad y delega en `NPCScheduleRules`.
- La prueba `tests/persistence/test_npc_mind_core.gd` ahora valida la regla directamente, cubre descanso, estudio, trabajo, paseo, sentarse y puesto comercial, y comprueba que el punto de compatibilidad devuelve el mismo resultado.

**Validación:** el cambio está publicado, pero GitHub Actions todavía no ha devuelto una ejecución asociada al commit. No se considera validado por Godot hasta que la prueba de regresión y la compilación del proyecto terminen correctamente.

### Cobertura de pruebas NPC identificada

Antes de mover un archivo NPC, ejecutar y conservar como conjunto mínimo las pruebas existentes relacionadas:

| Área | Pruebas existentes |
|---|---|
| Estado mental y contratos de persistencia | `tests/persistence/test_npc_mind_core.gd` |
| Reglas y selección de horarios | `tests/world/test_npc_schedule_rules.gd`, `tests/world/test_npc_schedule_context.gd` |
| Navegación y límites de Torres | `tests/world/test_npc_navigation_system.gd`, `tests/world/test_npc_schedule_torres_navigation_bounds.gd` |
| Entrada a edificios y colisiones | `tests/world/test_npc_building_entry_collision.gd` |
| Catálogo de habitantes | `tests/world/test_local_npc_catalog.gd` |
| Conversación y presentación | `tests/dialogue/test_dialogue_social_menu.gd`, `tests/ui/test_dialogue_mobile_layout.gd`, `tests/ui/test_mobile_controls_dialogue_touch.gd` |

La escena `scenes/world/main.tscn` serializa directamente los scripts de diálogo, navegación, horarios y conversación como recursos externos y los asigna a nodos hijos de `Systems`. Por tanto, actualizar sólo los `preload()` de GDScript no basta al mover cualquiera de esos cuatro archivos: también debe actualizarse la ruta `res://` en la escena y conservarse el recurso UID correspondiente.

Existe además una auditoría previa de `NPCScheduleSystem` en `docs/architecture/AUDIT_NPC_SCHEDULE_INITIAL.md`. Sus conclusiones sobre el acoplamiento de rutinas, interiores, navegación y estado social deben mantenerse como referencia; esta estructura no autoriza una extracción funcional ni una reescritura del sistema.

### Correcciones de rutas y tipado detectadas por CI

La validación headless detectó rutas antiguas en los preloads de componentes del HUD y del selector/quickbar de Dones, además de dos variables sin tipo inferible en la visibilidad de la pestaña Admin del inventario. Se actualizaron las rutas a sus ubicaciones actuales y se declararon explícitamente los booleanos, sin cambiar el comportamiento de la interfaz.
