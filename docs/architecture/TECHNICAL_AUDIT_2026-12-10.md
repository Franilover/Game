# Auditoría técnica de Garlia — 10 de diciembre de 2026

## Alcance

Revisión de la estructura completa del repositorio `Franilover/Game` y de rutas críticas de inventario, crafteo, HUD, persistencia, streaming del mundo, diálogo, IA de criaturas y límites de datos.

En el commit de esta auditoría, el árbol contiene 2.431 rutas: 459 scripts GDScript, 238 escenas, 50 archivos SQL y 125 escenas de pruebas. La revisión de estructura se complementó con lectura dirigida de código y ejecución de los workflows de Godot; no equivale a una revisión línea por línea de los 459 scripts.

## Correcciones aplicadas

1. **Selector de manos Q/E:** se eliminó la liberación temprana del router de entrada en la prueba. El helper permanece válido hasta terminar de probar las teclas.
2. **Presentación del selector Q/E:** los botones flotantes conservan `StyleBoxEmpty` también después de actualizar el inventario. Antes, una actualización reintroducía marcos de ranura y contradecía el diseño sin fondos.
3. **Contrato del Garudex:** el test distingue las seis secciones normales del inventario de la página `Notas`, reservada al modo Historia. La enciclopedia y la mesa Garumi permanecen fuera del inventario.
4. **Actualización del crafteo:** el test lee las etiquetas de stock contenidas en la cuadrícula de ingredientes, en lugar de acceder a `.text` sobre un `GridContainer`.
5. **Fabricación real:** `CraftingUI` intentaba llamar `fabricar_desde_ui()` directamente sobre `GarliaInventory`, método que no está expuesto por ese nodo. Ahora utiliza `fabricar()`, la API pública del inventario que delega la transacción en `InventoryController`, actualiza la vista y emite las señales correspondientes.
6. **Contrato de detalle de receta:** se alineó la prueba con el layout implementado: la columna se mantiene reservada para evitar saltos, pero debe permanecer sin receta ni datos hasta seleccionar una.

## Verificación

En el commit `edc01bc13a4141d06b611d806b5023b59b8687cc`:

- **Garlia Fast Checks:** correcto. Importación y compilación de scripts superadas; pasaron, entre otros, los contratos de progresión, profesiones, scroll del inventario administrativo, selector Q/E, refresco de crafteo, ajustes de UI, catálogo de Historia y presentación del selector de guardados.
- **Garumi Encyclopedia G Shortcut:** correcto. Importación, comportamiento Garumi y flujo de apertura/cierre del Garudex pasaron.
- **GDScript Quality (Advisory):** workflow finalizado correctamente. El linter sigue reportando 4.977 problemas heredados/de estilo, principalmente longitud de líneas; es un aviso y no bloquea el CI. No se ocultó ni se rebajó el umbral de compilación para conseguir el resultado.

## Deuda técnica priorizada

### P1 — Refactor por límites pequeños y verificables

Los archivos GDScript de mayor tamaño siguen concentrando demasiadas responsabilidades:

- `scripts/world/npc/npc_schedule_system.gd` — 234 KB
- `scripts/gameplay/dialogue/dialogue_system.gd` — 195 KB
- `scripts/world/npc/npc_conversation_system.gd` — 172 KB
- `scripts/world/kingdoms/reino_torres.gd` — 147 KB
- `scripts/ui/services/building_service_ui.gd` — 129 KB
- `scripts/ui/admin/admin_inventory.gd` — 123 KB
- `scripts/world/main.gd` — 115 KB
- `scripts/core/game_state.gd` — 112 KB
- `scripts/creatures/creature_ai.gd` — 104 KB

Conviene separar responsabilidades en servicios y componentes existentes, manteniendo contratos de señales, dependencias explícitas y pruebas por dominio. No se hizo una extracción masiva: mover lógica entre estos archivos sin pruebas de integración suficientes podría romper ciclo de vida, guardado o referencias de escenas.

### P1 — Conciliar documentación y snapshot de mundo

`docs/architecture/CURRENT_STATE.md` está fechado el 16 de noviembre de 2026. Documenta un recuento anterior de criaturas; el log de carga del snapshot incluido en el build observado durante esta auditoría informa 9 biomas, 14 ecosistemas, 38 hábitats y 22 criaturas. Esto no demuestra por sí solo que el canon de Supabase esté equivocado: hay que contrastar el snapshot empaquetado con el catálogo canónico antes de actualizar cifras o datos.

### P1 — Preservar la frontera de persistencia

La arquitectura existente mantiene repositorios/adaptadores y snapshots de estado. La ruta de guardado tiene contratos de escritura temporal, validación y recuperación. No se encontró evidencia suficiente para justificar cambiar ese flujo en esta pasada. Prioridad para una próxima intervención: pruebas de interrupción real del proceso, migración de partidas antiguas y roundtrip de escena completa, sin alterar el canon remoto.

### P2 — Reducir la deuda de estilo de forma incremental

El linter registra 4.977 problemas, con predominio de líneas largas. Deben corregirse por archivo cuando se trabaje en cada módulo y luego convertir el chequeo en una puerta gradual; no conviene aplicar un formateo masivo sin revisar diffs y resultados funcionales.

### P2 — Mantener Actions al día

Los workflows muestran avisos de compatibilidad por acciones que todavía declaran Node.js 20 y son ejecutadas con Node.js 24. Se debe revisar la matriz de versiones de `actions/checkout` y `actions/setup-python` antes de actualizar, validando cada cambio en CI.

## Límites respetados

No se modificó Supabase, SQL, catálogos canónicos, datos de personajes, criaturas, recetas ni balance. Tampoco se alteró `main` ni se integraron ramas divergentes. Los cambios se limitaron a la rama `work/design-and-architecture` y a correcciones apoyadas por código y pruebas.


## Segunda pasada — navegación NPC

Se encontró y corrigió una causa de invalidación repetida de la malla de navegación:

- `NPCScheduleSystem.actualizar()` consulta `NPCNavigationSystem.actualizar()` cada 0,5 segundos.
- La firma de colisiones recorría todo el árbol e incluía cualquier `CollisionShape2D` o `CollisionPolygon2D`, incluso las formas hijas de `CharacterBody2D` y otros cuerpos dinámicos.
- Al desplazarse un NPC o el jugador, la transformación global de su forma cambiaba y la firma parecía distinta aunque los obstáculos del reino no hubieran cambiado. Eso podía iniciar una reconstrucción de la malla de 104 × 68 celdas.
- La firma ahora sólo considera `StaticBody2D`, `AnimatableBody2D` y las formas/polígonos que pertenecen directamente a esos cuerpos. Los cuerpos dinámicos se excluyen con sus subárboles.

Se amplió `tests/world/test_npc_navigation_system.gd`: añade un NPC de prueba, registra la firma con la puerta estática y mueve el NPC. La firma debe permanecer estable; desactivar la colisión de la puerta sí debe cambiarla.

### Verificación de esta pasada

Commit `7db8c36f3ed970e9f8e69fdc464ff16a671f138c`:

- Importación y compilación Godot 4.7: correctas.
- `NPCNavigationSystemIntegration`: PASS.
- `NPCScheduleRules`: PASS.
- `NPCScheduleContext`: PASS.
- `NPCScheduleTorresNavigationBounds`: PASS.
- `NPCBuildingEntryCollision`: PASS.
- `NPCMindCore`: PASS.
- Garlia Fast Checks: success.
- GDScript Quality (Advisory): success; se mantiene el baseline de 4.977 avisos del linter. Los avisos de retorno/longitud de línea en `npc_navigation_system.gd` ya estaban en el archivo antes de esta corrección; el test nuevo no añadió avisos.


## Tercera pasada — cola de guardados

Se añadió una regresión de integración para el coordinador de guardados asíncronos en `tests/persistence/test_game_state_roundtrip.gd`.

El test usa un `SaveFileRepository` derivado que introduce un retraso determinista sólo dentro del contrato de prueba. Inicia una escritura, cambia el progreso y solicita otra mientras el primer worker sigue activo. Comprueba que:

- la segunda solicitud queda en cola, sin rechazarse;
- se procesa el worker inicial y se inicia el guardado pendiente;
- el estado final del JSON contiene el segundo marcador, no el snapshot anterior;
- el test no libera el repositorio con un worker todavía activo.

### Verificación

Commit de la regresión: `3021529a6e02fedec6293d9f3363c53dcc99ede4`.

El workflow de Godot 4.7 confirmó:

- `SaveFileRepositoryContract: PASS`
- `GameStateSavePayloadContract: PASS`
- `GameStateRoundtrip: PASS`
- `DiscoveryStateContract: PASS`
- Importación y compilación: correctas.
- Garlia Fast Checks: success.
- GDScript Quality (Advisory): success.

Después se ajustaron dos cadenas largas de la nueva prueba sin cambiar su comportamiento. El commit de formato `b46bc2156e1f2499b4bb6b03b686b59c7afa64d4` también pasó ambos workflows. El baseline del linter quedó en 4.976 avisos; la prueba modificada no añadió avisos nuevos.

## Cuarta pasada — selector de manos y ciclo de vida NPC

### HUD Q/E y selector de seis espacios

Se corrigió la asignación de estilos del HUD tras distinguir los dos controles:

- Los botones Q/E conservan su marco de ranura (slot_frame / slot_selected).
- Los seis botones verticales que aparecen al abrir una mano usan los estados del tema button_normal, button_hover, button_pressed y button_disabled. El espacio activo muestra el estado presionado.
- El panel que contiene la columna continúa sin panel/fondo propio.

La prueba HotbarSelectionSync ahora comprueba los seis botones para ambas manos, además de que Q/E mantengan sus marcos. El cambio quedó en el commit fb3d824984a7cbb704b4ed6b12eae3f07cf598aa.

### Retirada de NPC mientras una conversación está activa

Se alineó la validación de conversaciones normales, sociales autónomas y reuniones del castillo con una única condición de presencia: instancia válida, dentro del árbol, visible, viva y no marcada para eliminación. Antes, una entidad que ya había recibido queue_free() todavía podía participar durante el resto del frame porque seguía existiendo hasta el final de éste.

La regresión está integrada en NPCScheduleContext; comprueba que un NPC válido puede participar y que deja de ser elegible inmediatamente después de queue_free(). Commit: 4994a390ddcaa98d99dc3a37283e355d4e3bf629.

### Agenda y selección de compañeros

La agenda ahora construye su snapshot sólo con NPCs que siguen dentro del árbol y no están en retirada. Las consultas de compañero social y búsquedas por identidad/nombre también excluyen nodos marcados para eliminación. Los NPC muertos siguen entrando en el ciclo que limpia su estado temporal; no se confundió muerte con retirada de escena.

Commit: f196756695cc36fc967052f452e7d259757088d4.

### Reconciliación de habitantes al cambiar de reino

Se encontró otra carrera: durante la reconciliación, una instancia antigua que ya estaba en queue_free() podía aparecer primero en el grupo, ocupar la identidad canónica y provocar que se descartara la instancia viva que venía después.

Ahora la reconciliación de Torres elimina del grupo las instancias en retirada antes de deduplicar; los habitantes locales no las usan como plantilla ni como registro existente. Froslia aplica el mismo filtro al construir su índice de habitantes. El test LocalNPCatalog cubre el orden adverso: instancia en retirada primero, instancia viva después y una segunda instancia viva duplicada al final.

Se añadió npc_reutilizable_en_reconciliacion() y se amplió el filtro de CI para que cambios en scripts/world/main.gd ejecuten esta batería. Commits: 0843a059b301a35950ac8b85c347ea80e4dc2c4c, ede76e18d666e0f2dbe5e9861684b9e198ec3f86 y 997c7245dbb60dc3f54414bd957a367df415989a.

### Verificación

En la última ejecución de Garlia Fast Checks (48681549646):

- Importación y compilación Godot 4.7: correctas.
- LocalNPCatalog: PASS.
- NPCNavigationSystemIntegration: PASS.
- NPCScheduleContext: PASS.
- NPCScheduleTorresNavigationBounds: PASS.
- NPCBuildingEntryCollision: PASS.
- NPCMindCore: PASS.
- Garlia Fast Checks: success.

El chequeo GDScript Quality (Advisory) de esta pasada finalizó con 4.977 problemas del baseline del proyecto. No se detectaron nuevas advertencias de formato en las líneas añadidas; no se hizo un formateo masivo de los módulos existentes.


## Quinta pasada — catálogos locales de profesiones y relaciones (10 de diciembre)

- Se añade `data/offline_profession_social_snapshot.json`, copia de lectura del estado actual de Supabase: 9 instituciones de Torres, 9 cargos, 0 rangos publicados, 21 perfiles sociales y 16 preferencias de regalos. No se modificaron tablas ni canon.
- Profesiones carga primero `user://cache/profession_catalog.json` y usa el snapshot incluido como respaldo. Las respuestas remotas correctas actualizan la caché; un error conserva los datos locales y termina el estado de carga.
- SocialRepository emite reglas y regalos desde `user://cache/social_catalog.json` o el snapshot incluido antes de sincronizar con Supabase. Cada respuesta remota actualiza solo su bloque.
- RelationshipsUI muestra primero la relación guardada sin esperar las reglas remotas. RelationshipSystem no crea valores iniciales provisionales antes de disponer de las reglas.
- Las afiliaciones, relaciones jugador-NPC, recuerdos y relaciones NPC-NPC permanecen en el estado privado de la partida. El `.bak` es la copia recuperable del último guardado completo, no el snapshot de catálogos.
- Se agrega el contrato headless `OfflineProfessionSocialCatalogs` para comprobar catálogo offline y lectura inmediata de amistad guardada.


## Sexta pasada — cobertura real del primer arranque offline (10 de diciembre)

### Auditoría de la fuente canónica

Se inspeccionó en modo lectura la función RPC `get_mundo_inicial_ambiental_v3()` y los catálogos consumidos por el cliente. El snapshot anterior `data/world_initial.json` sólo tenía la jerarquía ecológica y omitía los catálogos raíz que la propia RPC ya devuelve.

Se regeneró `data/world_initial.json` directamente desde la respuesta actual de la RPC, sin modificar tablas ni funciones de Supabase. El snapshot ahora incluye los catálogos de mundo que consume `WorldData`:

- 9 biomas, 15 ecosistemas, 41 hábitats y 22 criaturas únicas (31 apariciones en hábitats; incluye el ecosistema sin bioma).
- 3 reinos de juego, 21 personajes, 4 Garumis, 28 props.
- 14 diálogos, 11 misiones y 10 habilidades de dominio.
- Calendario, perfiles ambientales, modificadores estacionales y ecosistemas sin bioma.

Se añadió `data/offline_gameplay_catalogs.json`, exportación de sólo lectura de los catálogos independientes que la RPC del mundo no entrega: 81 items de juego, 30 recetas, 7 reglas de drops, 3 especies jugables, 3 reglas de Eterium por especie, runtime de Eterium, 5 relaciones ecológicas, 21 perfiles económicos y 19 IUMs. El catálogo de ejemplares está vacío en la base actual.

### Cambios de consumo local

`GarliaWorldItems` conserva prioridad de caché del usuario, pero ahora usa el snapshot incluido como respaldo para items, recetas y drops cuando se instala el juego sin caché previa. Las respuestas remotas siguen actualizando las cachés existentes.

### Verificación añadida

`OfflineWorldSnapshot` comprueba que una instalación sin cachés de usuario pueda hidratar mundo, items, recetas, drops, especies, Eterium, economía, relaciones ecológicas, reinos, reglas sociales, regalos e IUMs.

### Límites detectados que siguen abiertos

- Se conecta el bootstrap offline de `SupabaseClient`: al arrancar hidrata especies jugables, runtime de Eterium, reglas Eterium por especie, relaciones ecológicas, perfiles económicos y reinos desde los snapshots incluidos. Las respuestas remotas posteriores pueden reemplazar esos datos; los indicadores de remoto evitan confundir la copia local con una sincronización confirmada.
- Las reglas sociales y preferencias de regalos se hidratan desde `offline_profession_social_snapshot.json`; instituciones/cargos/rangos conservan su cargador local de profesiones.
- El snapshot de mundo reporta 0 lugares de juego activos en la consulta actual; no debe confundirse con el catálogo general de lugares geográficos.
- El contrato headless ampliado comprueba la hidratación de mundo, items, recetas, drops, especies, Eterium, perfiles económicos, relaciones ecológicas y reinos sin una sesión autenticada. El contrato se ejecuta sin autenticación ni cachés previas; todavía no simula una sesión gráfica completa con el adaptador de red físicamente desconectado.

No se hicieron escrituras en Supabase ni cambios de canon.

## Séptima pasada — bootstrap offline de catálogos independientes

- `SupabaseClient._ready()` hidrata los catálogos incluidos antes de programar solicitudes remotas. Se conservan separados los estados “disponible localmente” y “sincronizado remotamente”, para que los datos locales no bloqueen una actualización cuando vuelva la conexión.
- Se hidratan desde el snapshot de juego: especies jugables, reglas de Eterium, reglas de Eterium por especie, perfiles económicos y relaciones ecológicas. Los reinos y habilidades se leen del snapshot completo del mundo.
- Reglas sociales y regalos se leen del snapshot social existente.
- El contrato offline se amplía para instanciar un cliente sin autenticación y verificar getters y cantidades reales de esos catálogos.


## Novena pasada — catálogo IUM offline

- Se incorporan los 19 registros devueltos por `get_iums_disponibles()` al snapshot de catálogos.
- `IUMRepository.cargar_iums()` emite primero el catálogo empaquetado y, cuando existe conexión, solicita la versión remota para actualizarlo.
- La simulación y el progreso individual de procesos continúan siendo operaciones de servidor; el catálogo base de IUMs ya no requiere internet para poblar el laboratorio.


## Octava pasada — protección frente a cachés parciales antiguas

- Una caché anterior podía tener una fecha posterior al snapshot incluido y aun así carecer de los catálogos raíz.
- `WorldData` ahora compara fechas sólo si la caché cumple el contrato completo de primer arranque (reinos, personajes, diálogos, misiones, Garumis, props, lugares, habilidades, calendario y factores abióticos). Si no, prevalece el snapshot incluido.
- Se amplía el contrato para verificar que un snapshot completo se acepte y que una caché sin reinos sea considerada incompleta.

## Alcance offline y límites funcionales

- La aventura local, mundo, ecología, personajes, objetos, recetas, profesiones, relaciones sociales, especies, Eterium y catálogo base de IUMs ya tienen datos incluidos.
- El laboratorio puede mostrar los IUMs offline, pero la simulación y la consulta de procesos personales siguen dependiendo de RPC/servidor.
- El sistema de Dones conserva comportamientos base locales, pero su catálogo y progreso de personaje siguen dependiendo de Supabase; actualmente su UI está temporalmente desactivada.
- Multijugador, autenticación remota y operaciones administrativas siguen requiriendo conexión por diseño.
