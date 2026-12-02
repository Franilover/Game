# Garlia — Arquitectura y mapa de responsabilidades

> Documento operativo. Si una funcionalidad falla, este archivo indica dónde buscar antes de tocar otro sistema.

## 1. Regla principal

**SUPABASE MANDA.**

La cadena canónica es:

`Supabase → acceso/adaptación → estado runtime → reglas de gameplay → presentación`

La presentación nunca es fuente de verdad. Un sistema no puede crear una segunda versión de un dato que ya es canónico.

## 2. Capas

### Core
Código transversal y contratos.

- eventos
- input global
- estados/contratos comunes
- ciclo de vida

Core no conoce criaturas, armas concretas, HUD ni tablas.

### Infrastructure
Comunicación externa.

- Supabase
- Auth
- Realtime
- persistencia local
- multiplayer

Infrastructure obtiene/guarda datos; no decide reglas de gameplay.

### Domain
Estado y modelo de Garlia.

- Entity/VitalState
- Player state
- Creature data
- Item data
- Inventory state
- Equipment state
- World data

Domain no conoce UI.

### Gameplay
Reglas.

- Input routing
- locomotion
- interaction
- combat
- inventory
- equipment
- dialogue
- missions
- relationships
- Eterium

Gameplay opera sobre estado del dominio y emite eventos.

### World
Mundo físico/lógico.

- WorldState
- generation
- chunks/streaming
- terrain data
- terrain rendering
- spawning
- atmosphere

World no decide inventario, UI ni daño.

### Presentation
Sólo representación.

- HUD
- inventory UI
- dialogue UI
- menus
- combat feedback
- world/entity visuals

Puede enviar comandos de usuario explícitos, pero no modificar estado interno de otros sistemas.

### Dev
Administración, debug y profiling.

---

## 3. Árbol objetivo

```
Main
├── World
│   ├── WorldGenerator / WorldRuntime
│   ├── Terrain
│   ├── Streaming
│   ├── EntityManager
│   └── Atmosphere
├── Entities
│   └── Player / Creatures / NPCs / Props
├── Gameplay
│   ├── InputRouter
│   ├── Movement
│   ├── Interaction
│   ├── Combat
│   ├── Inventory
│   ├── Equipment
│   ├── Dialogue
│   ├── Missions
│   ├── Relationships
│   └── Eterium
├── Presentation
│   ├── HUD
│   ├── InventoryUI
│   ├── DialogueUI
│   └── Menus
└── Dev
```

El SceneTree debe reflejar relaciones reales. Si un sistema es independiente, debe ser hermano y no hijo de un objeto que sólo coincide espacialmente.

## 4. Contratos

Cada sistema debe poder responder:

1. ¿Qué estado posee?
2. ¿Quién puede modificarlo?
3. ¿Qué recibe?
4. ¿Qué produce?
5. ¿Qué eventos emite?
6. ¿De qué sistemas depende?
7. ¿Qué sistemas NO puede conocer?

Si hay dos dueños para el mismo estado, hay duplicación.

---

## 5. Input

**Autoridad:** `GameplayInputRouter`.

Flujo:

`InputEvent → GameplayInputRouter → sistema que corresponde`

Prioridad actual de `primary_action`:

1. UI/modal bloquea gameplay.
2. InteractionSystem.
3. colocación.
4. CombatSystem.

`secondary_action` → CombatSystem.

Movimiento debe migrar progresivamente a la misma autoridad, evitando que Player y sistemas de gameplay lean acciones físicas para la misma intención.

### Para arreglar un click

Buscar en este orden:

`project.godot [input]`
→ `GameplayInputRouter`
→ sistema receptor
→ UI que pueda consumir el evento
→ sistema de estado correspondiente.

No comenzar por HUD.

---

## 6. Interaction

**Dueño:** InteractionSystem.

Responsabilidades:

- detectar objetivo contextual
- seleccionar objetivo
- determinar acción contextual
- solicitar la interacción

No crea misiones ni controla directamente el contenido de la misión.

Flujo:

`InputRouter → InteractionSystem → target → evento/acción → Mission/Dialogue/etc.`

El prompt visual pertenece a Presentation.

---

## 7. Dialogue

**Dueño:** DialogueSystem.

Debe:

- recibir datos de diálogo
- resolver líneas/variantes
- controlar el estado de diálogo
- emitir apertura/cierre

No debe convertirse en el dueño de misiones ni relaciones.

Una conversación puede provocar una acción de MissionManager o RelationshipSystem, pero mediante una frontera explícita.

---

## 8. Missions

**Dueño:** MissionManager.

Supabase/WorldData define la misión canónica.

MissionManager posee:

- estado de misión durante la partida
- progreso
- aceptación
- finalización
- recompensas pendientes

La UI sólo solicita:

`aceptar misión`

No escribe directamente el estado de misión.

---

## 9. Combat

**Resolución única de daño:** `CombatDamage.aplicar()` es el único resolver autorizado que entrega daño a `Entity.take_damage()`. No deben existir fórmulas paralelas ni escrituras directas de salud desde gameplay.

Los caminos de entrada dependen del tipo de acción:

- Melee: `Input → CombatController → CombatSystem → CombatAttackArea/Targeting → CombatDamage`.
- Proyectiles: `CombatSystem → CombatAttackExecutor → CombatProjectile → CombatDamage`. El proyectil ejecuta el impacto y notifica el resultado; no implementa otra fórmula de daño.
- IA e IUM: solicitan daño a `CombatSystem.solicitar_danio_desde_entidad()`, que valida la solicitud y delega en `CombatDamage`.

La API de daño de entidad exige que el objetivo pertenezca al grupo `damageable`; una entidad fuera de ese contrato se rechaza antes de emitir contacto o efectos. Garumis no pertenecen a ese grupo. `CreatureAI` los excluye de selección de objetivos, persecución y relaciones ecológicas, incluso con políticas generales como `objetivos="todo"`; tampoco pueden convertirse en objetivo hostil por referencias especiales de liberación o por búsquedas de amenazas. No basta con que un nodo herede de `Entity` o `Creature`, ni que conserve `is_alive=true`, para convertirlo en combatiente.

`CombatDamage.aplicar()` repite la validación de `damageable` como última frontera antes de modificar el estado vital. Así, una llamada directa desde un sistema nuevo no puede saltarse accidentalmente la política de objetivos que aplican `CombatTargeting` y `CombatSystem`.

CombatSystem coordina solicitudes y efectos de gameplay; CombatDamage resuelve el daño; Entity conserva su estado vital. Ningún sistema de IA, IUM, proyectiles o feedback puede crear un DamageSystem alternativo.

`Player.take_damage()` es la especialización del receptor: aplica la defensa de armadura y luego entrega el daño efectivo a vida o Eterium compartido. Durante `Player.State.DASH` rechaza el impacto por completo; fuera de ese estado no existe invulnerabilidad temporal adicional. La defensa no se vuelve a aplicar en `CombatDamage`, para evitar doble mitigación. Los ataques que necesiten saltarse defensa o invulnerabilidad requieren una regla explícita y no deben llamar directamente a `VitalState`.

---

## 10. Inventory / Equipment / Hotbar

Tres estados distintos, con una sola autoridad runtime:

### InventoryRuntime
Qué objetos existen, sus cantidades y durabilidad.

### Equipment
Qué objetos están equipados en ranuras de equipo. Equipar/desequipar desde el inventario es una transacción: el objeto equipado sale del inventario y el anterior vuelve al slot de origen; desequipar requiere espacio libre.

### Hotbar
Qué índices de inventario están asignados y cuál está seleccionado. Sus seis posiciones sólo pueden apuntar a la mochila (índices 6–11), nunca a las manos ni a espacios adicionales.

**Reglas canónicas:**

- `hotbar_selected != equipped_item`.
- La hotbar referencia objetos del inventario; no mantiene copias de objetos.
- InventoryRuntime posee la selección. La hotbar visual sólo refleja el índice activo.
- La UI conserva únicamente selección de inspección/arrastre y datos visuales temporales; nunca replica items, hotbar o equipo.

InventoryController coordina operaciones y permisos de interacción; InventoryRuntime aplica transacciones; InventoryState, InventoryHotbarState y EquipmentState poseen cada estado.

La definición estática de uso de objetos se valida en InventoryController. La UI sólo solicita esa validación con datos enriquecidos; la aplicabilidad concreta sigue dependiendo de los recursos actuales del actor y sólo el controlador aplica efectos.

Las armas y herramientas se leen desde las manos del inventario (izquierda 0–5 y derecha 12–17). Equipment sólo admite armadura en cabeza, torso y pies; la compatibilidad se valida en EquipmentState y InventoryRuntime, no sólo en la UI. CombatDefense suma defensa exclusivamente desde esas tres ranuras y admite datos en `estadisticas.defensa`, `propiedades_game.defensa` o `defensa` raíz, con precedencia para evitar dobles sumas.

La durabilidad se consume mediante operaciones explícitas del objeto equipado o de la mano. No se desgasta armadura automáticamente al recibir daño: esa regla no está definida y no debe inventarse durante una refactorización.

---

## 11. Entity

Entity posee estado físico común:

- vida
- mana
- vivo/muerto
- daño
- curación
- muerte
- profundidad visual de entidad

Entity no conoce:

- HUD
- misiones
- inventario
- Supabase
- implementación de ataques.

La profundidad de entidades pertenece al dominio/representación de entidades, no al renderer de terreno.

---

## 12. World

La generación debe separar:

`WorldData → Generation → WorldState/ChunkData → Rendering/Spawning`

### Generation
Calcula:

- bioma
- ecosistema
- habitat
- zona/terreno
- datos de chunk

### TerrainRenderer
Sólo dibuja.

TileMapDual es una implementación del renderer, no dueño del mundo.

### EntitySpawner / EntityManager
Crea y elimina entidades según datos del mundo.

### Atmosphere
Clima/estación/factores ambientales.

No mezclar estos roles.

---

## 13. Regla crítica de render

Orden conceptual:

```
TerrainRenderer
↓
World decorations
↓
Entity rendering / Y-depth
↓
Effects
↓
CanvasLayer UI
```

Cambiar TileMapDual no debe requerir modificar Player, Creature o WorldProp.

Si sucede, la frontera renderer/entity está mal definida.

---

## 14. WorldData

WorldData es el adaptador runtime del snapshot canónico del mundo.

Supabase puede actualizar:

- biomas
- ecosistemas
- habitats
- criaturas
- personajes
- diálogos
- misiones
- props
- demás datos canónicos exportados.

WorldData construye índices rápidos.

No debe decidir reglas de combate, movimiento o UI.

---

## 15. GameState

El GameState actual todavía concentra demasiadas responsabilidades.

Objetivo:

```
GameState (fachada temporal)
├── SaveState
├── PlayerState
├── WorldState
└── DiscoveryState
```

Migración gradual. No eliminar GameState hasta que todas sus dependencias hayan sido trasladadas.

---

## 16. Autoloads

Los autoloads actuales deben clasificarse:

### Apropiados como globales
- Events
- SupabaseClient
- WorldData
- Auth
- Multiplayer, si realmente es global
- SceneManager

### Revisar
- GameState
- MissionManager
- RelationshipSystem
- GarliaWorldItems
- sistemas que realmente pertenecen sólo a una partida/escena.

Un autoload no debe convertirse en un cajón de utilidades global.

Godot recomienda autoload sólo cuando el estado necesita persistir globalmente y puede existir de forma aislada; para sistemas que modifican otros sistemas se prefieren nodos/sistemas explícitos. 

---

## 17. Violaciones detectadas actualmente

### Main demasiado acoplado
`scripts/world/main.gd` actualmente configura HUD, Interaction, Combat, Inventory, Dialogue, IUM y cámara directamente.

Debe convertirse en **Composition Root**: crear/conectar/injectar dependencias, no ejecutar lógica de dominio.

### WorldGenerator demasiado grande
Actualmente coordina:

- terrain
- streamer
- entity spawner
- atmosphere
- seed
- queries de mundo
- contexto ambiental
- summon de criaturas

Debe convertirse en orquestador del mundo y delegar cada operación.

### WorldEntitySpawner conoce Main/Entities
Debe recibir un `EntityManager` explícito en lugar de buscar `current_scene/Entities`.

### InteractionSystem conoce HUD
Debe emitir estado/eventos y dejar que Presentation escuche.

### CombatSystem conoce Inventory mediante group lookup
Debe recibir una dependencia de Equipment/Inventory runtime.

### DialogueSystem consulta directamente MissionManager y RelationshipSystem
Debe recibir servicios/runtime explícitos.

### IUMManager y su repositorio IUM
`IUMManager` ya delega las consultas a `IUMRepository`. El manager conserva reglas y estado runtime; el repositorio conserva transporte y adaptación de respuestas. Los efectos de daño se solicitan a `CombatSystem`, no se aplican desde el manager.

### WorldData mezcla snapshot local, cache y sincronización
Es útil como runtime actual, pero su responsabilidad debe separarse posteriormente en:
- WorldRepository
- WorldCache
- WorldRuntime.

### GameState mezcla save, estado de jugador, descubrimientos, UI/menu y bloqueo
Es el principal candidato a división progresiva.

---

## 18. Regla de dependencias

Permitido:

```
Core ← todos

Infrastructure → Core

Domain → Core

Gameplay → Domain + Core

World → Domain + Core + Infrastructure adapters

Presentation → Domain state + Gameplay events
```

No permitido:

```
Domain → UI
Domain → Supabase HTTP
TerrainRenderer → Entity internals
Entity → HUD
Entity → MissionManager
HUD → Supabase
HUD → modificar runtime arbitrario
Hotbar → Equipment
Combat → implementar inventario
CreatureAI → implementar daño paralelo
WorldGenerator → resolver misiones
```

---

## 19. Matriz de diagnóstico

| Problema | Dueño principal | Segundo lugar |
|---|---|---|
| Tecla/click no llega | GameplayInputRouter | project.godot / UI |
| Movimiento | Player + Locomotion | InputRouter |
| Interacción no detecta | InteractionSystem | Entity/groups |
| Prompt incorrecto | Presentation/HUD | InteractionSystem |
| Ataque no sale | CombatController | InputRouter |
| Ataque no golpea | CombatAttack/Targeting | Collision |
| Daño incorrecto | CombatDamage | Entity/VitalState |
| Arma equivocada | Equipment | InventoryController |
| Hotbar incorrecta | InventoryHotbar | Inventory UI |
| Item no aparece | InventoryRuntime | Inventory UI |
| Misión no aparece | MissionManager | Dialogue/Interaction |
| Diálogo no abre | DialogueSystem | InteractionSystem/UI |
| Criatura no aparece | EntityManager/Spawner | World/Streaming |
| Criatura incorrecta | Spawn rules | WorldData |
| Terreno no genera | Generation/Chunk | WorldData |
| Bioma incorrecto | Generation | WorldData/Supabase |
| Tile se ve mal | TerrainRenderer | TileMapDual |
| Entidad detrás del terreno | Entity depth/render layer | TerrainRenderer |
| HUD no aparece | Presentation | Main composition |
| Dato canónico incorrecto | Supabase/Data adapter | WorldData |
| Mundo desactualizado | WorldRepository/WorldData | Supabase Realtime |
| Guardado roto | SaveState/SaveRepository | GameState fachada |

---

## 20. Plan de migración

### Fase A — contratos
Crear documentación y fronteras.

### Fase B — Composition Root
Main sólo compone.

### Fase C — World
Separar WorldGenerator en:
- WorldRuntime
- ChunkGeneration
- TerrainRenderer
- WorldStreaming
- EntityManager
- Atmosphere.

### Fase D — Gameplay
Separar:
- Input
- Movement
- Interaction
- Combat
- Inventory
- Equipment
- Dialogue
- Missions.

### Fase E — Data
Separar:
- Supabase repositories
- World snapshot/cache
- runtime adapters.

### Fase F — Presentation
Eliminar lógica de gameplay de HUD/UI.

### Fase G — limpieza
Eliminar:
- lookups globales innecesarios
- duplicaciones
- sistemas legacy
- rutas paralelas.

### Fase H — validación
Cada sistema debe poder probarse/diagnosticarse de forma independiente.

---

## 21. Criterio de terminado

No consideramos una migración terminada porque "el juego abre".

Debe ser posible contestar:

- quién posee cada estado
- quién lo puede modificar
- qué dato es canónico
- qué evento comunica el cambio
- qué sistema ejecuta la regla
- qué sistema lo presenta
- qué archivos revisar ante un fallo

Si una respuesta requiere revisar varios sistemas sin una frontera clara, la arquitectura todavía no está terminada.


### Reaparición y animación de muerte

- `Player` conserva la referencia del tween de muerte para poder cancelarlo al reaparecer.
- Las rutas local y de red cancelan cualquier animación de muerte anterior antes de restaurar vida, movimiento y presentación. Un tween de una vida anterior no puede seguir escribiendo sobre el jugador ya reaparecido.
- `test_combat_temporal_contract` verifica reaparición inmediata, restauración de procesamiento/estado/cooldowns y estabilidad visual después de superar la duración de la animación anterior.


### Cancelación de ataques por muerte del atacante

- `CombatTargeting.es_atacante_valido()` centraliza la condición de ejecución: el atacante debe ser una `Entity` válida, dentro del árbol y viva.
- Los hitboxes melee y los proyectiles cancelan su ejecución si el atacante deja de cumplir esa condición; vuelven a comprobarla justo antes de procesar un objetivo.
- El ejecutor evita crear ataques para jugadores muertos y `CombatSystem` vuelve a validar al atacante antes de registrar contacto o efectos de impacto.
- `test_combat_temporal_contract` comprueba que la muerte durante un ataque pendiente cancela ambos medios y no emite contacto, impacto ni daño.


### Validación por fase del impacto

- `CombatTargeting.es_objetivo_valido()` exige atacante válido (Entity dentro del árbol y vivo) y objetivo vivo perteneciente a `damageable`. Las consultas previas al impacto no aceptan atacantes derrotados ni objetivos ya derrotados.
- `CombatSystem.solicitar_danio_desde_entidad()` y `CombatWeaponAttackValidator` utilizan ese mismo contrato; la IA y los ataques directos no mantienen validaciones más permisivas.
- El callback de impacto confirmado tiene una regla distinta: el objetivo puede estar muerto porque la señal se emite después de aplicar daño letal. En esa fase se valida la referencia del objetivo y la vigencia del atacante, sin descartar los efectos de una derrota confirmada.
- `CombatDamage.aplicar()` devuelve éxito únicamente si la salud disminuyó. El objetivo muerto rechaza impactos posteriores, por lo que los efectos posteriores al daño no se repiten aunque varios proyectiles lleguen en el mismo frame.
- `test_combat_temporal_contract` cubre impactos simultáneos, atacante derrotado/fuera del árbol y ejecución única del callback de impacto confirmado.


### Ciclo de vida de proyectiles

- `CombatProjectile._finalizar()` es el único cierre para impacto, cancelación y expiración. Marca el proyectil como consumido, desactiva la detección de colisiones de forma diferida y solicita su eliminación; las rutas de salida son idempotentes.
- La señal de contacto es síncrona y puede disparar cambios de estado. El proyectil vuelve a validar atacante y objetivo después de emitirla y antes de llamar a `CombatDamage`; morir durante un listener cancela el daño pendiente.
- La expiración bloquea también los callbacks de colisión tardíos del mismo frame. La prueba temporal cubre expiración, cierre y muerte del atacante durante el contacto.


### Contrato de ejecución de ataques de criaturas

- `CreatureAI` decide objetivo, perfil, alcance y momento; no reduce salud. Los perfiles de contacto (genérico, Dramarias, Flaxis y Lignianos) pasan por `_aplicar_danio_objetivo()` y `CombatSystem.solicitar_danio_desde_entidad()`. Cambiaformas usa `solicitar_ataque_con_arma()`; Rancrodeen usa la solicitud genérica en cada intervalo de adherencia.
- Las señales de contacto son síncronas. Tras emitir `contacto_efectivo`, las APIs centrales vuelven a validar atacante y objetivo antes del daño. Una señal que derrote o retire al atacante/objetivo cancela el daño pendiente. El resolver melee `_aplicar_danio()` aplica la misma validación, cubriendo la ruta del jugador y armas de entidades.
- Los efectos posteriores al contacto no deben ejecutarse sobre participantes derrotados. Lignianos sólo aplica ralentización si atacante y jugador siguen vivos; Rancrodeen se desprende cuando el objetivo deja de ser una entidad válida para combate.
- Las pruebas de contrato cubren interrupción en solicitudes genéricas, melee y armas; conservan el contacto ya emitido, pero no registran daño ni `ataque_realizado` cuando la acción fue interrumpida.


### Reentrada durante recepción de daño de criaturas

- `Creature.take_damage_desde()` conserva el atacante como dato local de esa invocación; no lo guarda en una variable compartida temporal.
- `health_changed` y otras señales pueden ejecutar listeners síncronos que soliciten un segundo daño antes de terminar el primero. Cada `danio_recibido` debe conservar la cantidad y el atacante del golpe que lo originó, incluso bajo esa reentrada.
- `Creature.take_damage()` sigue siendo la ruta compatible para daño sin atacante explícito; ambos caminos comparten la misma aplicación de daño, protección de sparring y publicación del resultado.
- `test_combat_creature_damage_reentrancy` reproduce daño anidado desde `health_changed` y verifica atribución y cantidades de ambos golpes.


### Recuperación y curación del jugador

- `PlayerEteriumRuntime` gobierna gasto, restauración, absorción, recuperación pasiva y cálculo de curación. Toda operación que recupere o consuma recursos debe respetar `VitalState.is_alive`.
- La recuperación pasiva descarta su acumulador al detectar una entidad muerta; no debe aumentar reservas después de la muerte.
- La curación automática se ejecuta durante el ciclo normal cuando el jugador permanece quieto en estado `IDLE`. El runtime calcula la operación y Player sincroniza el snapshot y la señal de salud.
- La curación automática sólo existe cuando salud y Eterium son reservas separadas. En fisiología compartida, gastar Eterium para curar salud consumiría la misma reserva que representa la vida; por eso el runtime rechaza esa operación. La recuperación de la reserva compartida se realiza mediante las rutas de restauración/absorción permitidas.
- `establecer_mana()` no puede reanimar un estado vital muerto. La reaparición es responsabilidad del ciclo explícito de respawn.
- `test_player_vital_state_contract` cubre la ruta de curación no compartida, rechazo de gasto/restauración/curación tras la muerte y bloqueo de curación automática en fisiología compartida. El enganche al ciclo idle se mantiene en `Player._aplicar_movimiento_normal()`. 

- Los costes pendientes de sprint no se calculan ni confirman con el jugador muerto; si la confirmación pierde validez, el acumulador se descarta. El coordinador también rechaza procesar sprint sin un estado vital vivo.
- Las reapariciones local y de red reinician los acumuladores de recuperación, sprint y curación. Ningún tiempo o coste pendiente de una vida anterior se traslada a la siguiente.
- El cálculo de curación rechaza tasas de coste/curación no positivas y la aplicación rechaza costes negativos.


## Persistencia de Player / VitalState

- GameStateService coordina la captura y aplicación del snapshot; PlayerState conserva únicamente salud, Eterium, stamina y datos de posición/orientación persistibles. Los máximos y la fisiología siguen perteneciendo al runtime/especie.
- PlayerState.normalizar_reservas_vitales() limita salud y Eterium a las capacidades actuales. Si la fisiología es compartida, normaliza ambas reservas al menor valor guardado, evitando crear vida o Eterium por discrepancias en un archivo viejo/corrupto.
- La restauración de Entity recibe vivo = (salud_guardada > 0); un snapshot sin salud no puede revivir al jugador durante la carga.
- Los guardados normales y narrativos rechazan al jugador muerto; la muerte no se serializa como un checkpoint nuevo. El archivo anterior permanece hasta que el jugador reaparezca y pueda guardarse de nuevo.
- La estructura JSON y la versión de save no cambian; la stamina legacy conserva su conversión existente. test_player_state_vital_persistence_contract cubre la normalización del snapshot.


### Validación del contrato de persistencia

SaveFileRepository valida integridad de archivo JSON y recuperación transaccional; GameStateService valida el contrato de dominio antes de listar o iniciar una partida (ID, versión soportada y estructura de estado). La ausencia de version se interpreta como versión legacy 1; una versión futura o tipos estructurales incorrectos se rechazan antes de mutar el estado activo.


### Barrera de restauración de Eterium

La configuración persistida del personaje se aplica después de inyectar GameState, porque Player._ready() ocurre antes de que Main llame a configurar_dependencias(). La restauración del snapshot vital no puede ejecutarse hasta que el runtime general y la resolución de reglas de especie hayan terminado. Si las respuestas llegan en orden inverso, Player reaplica la regla de especie tras el runtime general para que la capacidad específica no sea sobrescrita por la capacidad global. PlayerEteriumCoordinator expresa esa condición; Player publica la señal de disponibilidad y GameStateService difiere sólo la restauración vital; el resto del snapshot (posición, stamina, inventario, misiones y tiempo) se aplica sin esperar a Eterium. Los guardados quedan bloqueados mientras la restauración vital siga pendiente, evitando sobrescribir el archivo con valores temporales. Una regla de especie ausente también cuenta como resuelta cuando el catálogo termina de cargar; no equivale a usar máximos por defecto mientras la consulta sigue pendiente.


### Contrato de persistencia del inventario

La carga de inventario es una sustitución de estado, no una fusión con el runtime previo. Los objetos/hotbar se reconstruyen desde el snapshot; el equipamiento se reemplaza y valida contra las ranuras de armadura admitidas. GameState valida las estructuras anidadas antes de aplicar el snapshot, para que un payload corrupto no se convierta silenciosamente en un inventario vacío o equipo residual.

## 22. Regla de arte, sprites y efectos visuales

- No crear sprites, texturas, dibujos, iconos ni recursos artísticos mediante código.
- No sustituir recursos artísticos por primitivas, geometría dibujada, generación procedural de imágenes ni placeholders programáticos.
- Las mejoras visuales deben reutilizar recursos artísticos existentes o utilizar shaders/efectos compatibles con el estilo del juego.
- Antes de crear cualquier recurso visual nuevo —incluidos shaders, efectos, materiales visuales o partículas— se debe consultar al usuario y esperar su aprobación explícita.
- La aprobación de una mejora no autoriza automáticamente otras variantes, recursos o efectos adicionales.
- Se permite implementar lógica de gameplay, cámara, audio y soporte técnico sin generar arte por código, siempre respetando las reglas de rendimiento.
- Si una mejora requiere un recurso visual nuevo y todavía no existe aprobación, dejarla documentada como propuesta y no crearla.
