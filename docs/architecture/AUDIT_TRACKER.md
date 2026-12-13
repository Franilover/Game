# Garlia — Registro persistente de auditoría

**Última actualización:** 2026-11-20  
**Repositorio:** `Franilover/Game`  
**Rama auditada en esta continuación:** `work/design-and-architecture`  
**Commit validado por CI:** `1ceaad725f31e47cbd6446e502463c9eb422fc2b`  
**Pull request de correcciones:** [#12](https://github.com/Franilover/Game/pull/12)  
**Método:** inspección estática del código actual y CI completo Godot 4.7. No equivale a una prueba visual ni a una validación manual de gameplay.

## Para continuar en otra sesión

1. Leer este archivo antes de repetir el diagnóstico.
2. Verificar si la rama auditada avanzó y registrar el nuevo SHA antes de reutilizar hallazgos.
3. Mantener separado lo **confirmado por código** de lo **pendiente de reproducir**.
4. No cambiar Supabase ni el código de gameplay como parte de la auditoría sin una decisión explícita.
5. Al resolver un hallazgo, añadir evidencia de la corrección y una prueba reproducible; no marcarlo resuelto solo porque se hizo un cambio.
6. La fuente canónica del mundo sigue siendo Supabase; esta documentación solo registra el estado de la auditoría técnica.

## Resumen ejecutivo

- El CI Godot 4.7 del commit `1ceaad7` terminó en **success** (run `43924866198`, 40 pasos completados).
- `INV-01`, `ITEM-03`, `SAVE-01`, `WORLD-01`, `MISS-01`, `DIA-01`, `MOBILE-01` y `NPC-01` tienen contratos automatizados aprobados en la rama actual. `SPECIES-01` ya cubre caché local, filtrado de registros inválidos, corrupción segura y consumo por CharacterCreation; queda pendiente validar el endpoint REST real y el flujo visual en Android/PC. `AUTH-02` ya vuelve a solicitar catálogos al restaurar/iniciar sesión y conserva la sesión ante fallos temporales de red; los contratos de disparadores y recuperación simulada pasaron CI. Queda validar el refresh y los endpoints reales en ejecución integrada.
- La entrega de recompensas ahora resuelve `item_id` mediante el catálogo canónico `GarliaWorldItems`, aplica rollback atómico y evita reintentos recursivos por `inventory_changed`.
- El catálogo real de Supabase se consultó solo en lectura: la misión activa «Conocer a Abel» recompensa una Espada de Madera mediante UUID; no se modificaron tablas, funciones, políticas ni datos.
- La corrección de compilación Godot 4.7, encabezados de Auth, Garudex, locomoción, continuidad del menú social, diálogos móviles y entradas NPC también pasan la batería actual.
- Las pruebas headless/contractuales ya cubren snapshot incluido, menú listo sin conexión, selector local de partidas, entrada a Torres sin Supabase y aplicación del snapshot al Player activo. Sigue pendiente la validación visual/manual en Android/PC y una prueba real de desconexión/reconexión durante una sesión.
- No se modificó Supabase ni se integró la rama en `main`. 

## Registro de hallazgos

Estados permitidos: **Abierto**, **En verificación**, **Corregido pendiente de prueba**, **Resuelto verificado**, **No reproducido**.

| ID | Prioridad | Área | Hallazgo y evidencia estática | Estado | Verificación pendiente |
|---|---|---|---|---|---|
| INV-01 | Alta | Inventario/recogida | `InventoryRuntime.agregar_objeto()` ahora revierte una recogida que no cabe íntegramente. El contrato prueba pila 9/10 + solicitud 3 con inventario lleno (rechazo sin mutación), y el caso válido con slot libre (pila 10 + remanente 2). | Resuelto verificado | `InventoryPickupContract: PASS` en CI Godot 4.7 run `42213469008`. |
| ITEM-01 | Alta | Drops | La auditoría anterior describía pérdida de solicitudes; el código actual `_reintentar_drop_actual()` reencola la solicitud tras fallos y la conserva al agotar los reintentos. No se encontró un contrato que cubra timeout, HTTP no-2xx, JSON inválido o duplicación tras reintento. | En verificación | Añadir pruebas de fallo al iniciar request, desconexión/timeout, HTTP no-2xx y JSON inválido; verificar reintentos limitados, recuperación y ausencia de drops duplicados. |
| ITEM-03 | Alta | Soltar objetos desde inventario | `InventoryController.soltar_objeto_al_mundo()` obtiene el objeto actual desde runtime y solo lo descuenta después de que `GarliaWorldItems` confirma el registro. La UI entrega índice/posición, no una copia antigua del arrastre. | Resuelto verificado | `InventoryDropContract: PASS` en CI Godot 4.7 run `42213469008`; prueba de infraestructura ausente conserva ID y cantidad. |
| ITEM-02 | Media | Catálogo de objetos | La generación inicial depende de `catalogo`; no se encontró un fallback local equivalente. Algunos fallos HTTP terminan en `carga_fallida` sin reintento. | Abierto | Arranque offline y reconexión; definir catálogo local versionado/snapshot sin duplicar la autoridad canónica. |
| SPECIES-01 | Alta | Catálogo de especies | Supabase contiene tres especies activas (`Feerin`, `Humano`, `Necromancer`) y la tabla tiene SELECT para `anon`/`authenticated` con política pública limitada a `activo = true`. El cliente conserva y emite la caché local inmediatamente, pero sigue solicitando el catálogo remoto para refrescarlo; una respuesta vacía no elimina datos válidos y mantiene reintentos. La caché usa una ruta configurable para aislar pruebas. | Corregido pendiente de prueba | CI Godot 4.7 run `44844144498`: caché roundtrip, filtrado, corrupción segura y consumo por `CharacterCreation` aprobados; falta confirmar solicitud REST real y flujo visual en Android/PC. |\n| AUTH-01 | Alta | Supabase Auth | Login y renovación en `GarliaAuth` ya envían la clave publicable solo en `apikey`; Crafteo agrega `Authorization` únicamente si existe un JWT real. Otras rutas de `SupabaseClient` siguen usando clave publicable sin Bearer y requieren cotejo individual con RLS. | En verificación | Probar restauración/refresh y revisar permisos de cada endpoint protegido antes de introducir JWT genérico. |
| AUTH-02 | Alta | Restauración de sesión | Las cargas que requieren sesión podían salir antes de que terminara el refresh token y no repetirse después; iniciar sesión manualmente tampoco reactivaba todos los catálogos. `GarliaSupabaseClient` escucha `session_restored` y `login_succeeded` y vuelve a solicitar Eterium runtime, reglas de especie, reglas sociales, regalos, relaciones ecológicas y reinos. `GarliaAuth` ahora distingue fallos temporales de red de rechazos explícitos, conserva el refresh token rotado y reintenta cada 30 s; limpiar/cerrar sesión detiene el temporizador. | Corregido pendiente de validación integrada | `AuthOfflineRestore: PASS` y `AuthenticatedCatalogReload` aprobados en CI Godot 4.7 run `44845478050`; el transporte está simulado en el contrato. Falta probar refresh real, RLS/endpoints y reconexión con Supabase activo en PC/Android. |
| SAVE-01 | Alta | Persistencia | `SaveFileRepository` escribe en temporal, valida JSON, conserva respaldo durante el reemplazo y recupera el último save válido. `GameStateRoundtrip` verifica ida/vuelta de salud, Eterium, stamina, posición/tile/orientación, inventario, interior/zona, proceso IUM, tiempo ambiental y estado/progreso/reclamación de misiones. | Resuelto verificado | `SaveFileRepositoryContract: PASS` y `GameStateRoundtrip: PASS` en CI Godot 4.7 run `43924866198`. Sigue pendiente una prueba visual de partida completa con cierre y reanudación. |
| DIA-01 | Alta | Continuidad de diálogo | Tras cerrar el selector social o responder un tema cotidiano, el menú principal podía no reconstruir sus botones. `DialogueSystem` vuelve a establecer `Preguntar`, `Hablar`, `Dar cumplido` y `Despedirse`; el contrato ejecuta cierre de selector y respuesta casual. | Resuelto verificado | `DialogueSocialMenu: PASS` en CI Godot 4.7 run `43921504449`. |
| MOBILE-01 | Alta | Entrada táctil | El joystick podía capturar toques sobre el diálogo en zonas superpuestas. Ahora ignora y libera movimiento mientras hay diálogo abierto; el layout del panel y selectores se adapta al viewport. | Resuelto verificado | `MobileControlsDialogueTouch` y `DialogueMobileLayout: PASS` en CI Godot 4.7 run `43921504449`. |
| NPC-01 | Alta | Entradas a edificios | Los NPC marcados como dentro del edificio se ocultan en el exterior, pero el cuerpo físico podía conservar `collision_layer` y `collision_mask`; el nodo invisible bloqueaba el umbral y otros NPC no podían entrar. Se añade captura/restauración de capas y máscaras, y recuperación de las formas de colisión al reparentar al interior. | Resuelto verificado | `NPCBuildingEntryCollision: PASS` en CI Godot 4.7 run `43920496439`; cubre colisión exterior desactivada, restauración de capas/máscaras y reactivación de formas originales. |
| WORLD-01 | Alta | Snapshot offline | `WorldDataService` y `GarliaSupabaseClient` delegan la validación del snapshot a `WorldSnapshotValidator`; el contrato verifica estructura jerárquica, campos obligatorios, tipos incorrectos y el JSON incluido en el proyecto. | Resuelto verificado | `WorldSnapshotValidatorContract: PASS` en CI Godot 4.7 run `43916861872`. La recuperación offline end-to-end sigue cubierta por `START-01`. |
| START-01 | Alta | Inicio de partida | La ruta de inicio a Reino Torres reintenta mientras `reinos_game` esté vacío; no se observó un fallback local equivalente en esa espera. | En verificación | Inicio de jugador nuevo completamente offline y reconexión posterior. |
| WORLD-02 | Media | Mutabilidad del estado | Algunos getters de `WorldData` parecen devolver referencias internas en vez de copias profundas. | En verificación | Buscar todos los consumidores y comprobar si alguno muta los diccionarios/arreglos recibidos. |
| STREAM-01 | Media | LOD de entidades | `DATA_RADIUS=3` supera `VISIBLE_RADIUS=2`; el precálculo de entidades consulta contexto de terreno basado en chunks cargados. Los chunks de solo datos pueden no tener contexto y producir listas vacías antes del fallback runtime. | En verificación | Registrar un chunk exterior a radio visible: contexto disponible, resultado de precálculo y resultado al entrar en radio visible. |
| STREAM-02 | Baja/Media | Cache de entidades | `WorldEntityManager.tiene_datos_chunk` usa arrays vacíos como si no hubiera datos calculados; una lista vacía puede significar también “calculado y sin entidades”. | En verificación | Confirmar llamadas, colas y coste de recálculo en chunks válidos sin entidades. |
| TERR-01 | Alta | Renderizado del terreno | La composición por `z_index` se deriva del identificador numérico de zona, no de una regla explícita de prioridad de bordes. Es una causa posible de solapamiento, no una causa raíz demostrada. | En verificación | Capturas reproducibles con combinaciones Pradera/Tierra, inspección de orden de dibujo y comparación de imagen esperada. |
| TERR-02 | Alta por verificar | Atlas/renderizado | En `world_terrain_visual.gd`, `_crear_base_tile()` asigna `atlas.texture_region_size = Vector2i(tile_size, tile_size)` y crea tiles de atlas por coordenadas `TILE_SEQUENCE`; el comentario dice que la máscara alfa se normaliza antes de registrar el atlas, pero en la función no aparece ninguna operación de normalización/recorte alfa. El atlas sí segmenta la textura en regiones de tamaño `tile_size`. Esto es una pista concreta si el arte de borde debe sobresalir de la celda, pero todavía no demuestra que sea la causa visible: hay que contrastar el PNG original, la región de atlas y el resultado renderizado. Además, las capas se ordenan con `z_index = -4095 + zone`, por lo que una zona con ID mayor se dibuja encima de una menor cuando sus píxeles son opacos. | En verificación | Comparar PNG original y regiones 32×32 del atlas; probar un borde con píxeles fuera del límite de celda; registrar coordenadas/capa/z-index y captura. No cambiar código hasta que una prueba mínima discrimine recorte de atlas frente a oclusión por orden de capas. |
| PERF-01 | Media | Presupuesto de frames | El presupuesto adaptativo observa parte del trabajo de datos, pero el coste agregado de preparación, pintura y TileMapDual puede superar el objetivo por frame. | En verificación | Perfilar por fase en resolución fija y hardware objetivo; no optimizar sin medir. |
| TEST-01 | Media | CI | CI cubre inventario, persistencia, misiones/recompensas, locomoción, combate, IA, Garumis, clima, snapshot, terreno, toque de diálogo, continuidad del menú social, multitáctil, layout móvil y colisión de entrada NPC. Auth, modo offline end-to-end, cierre/reanudación de partida real y validación física de pantalla siguen sin cobertura integral. | En verificación | Añadir pruebas de sesión/restauración y una partida completa sin servicios remotos; complementar con pruebas manuales visuales en Android/PC. |
| TEST-02 | Baja | CI | Se sospechaba que `scripts/world/world_generator.gd` quedaba fuera de los filtros del workflow. La revisión de `push.paths` y `pull_request.paths` confirma que ambos incluyen `scripts/world/world_*.gd`, patrón que cubre `world_generator.gd`. | Resuelto verificado | Cobertura de rutas confirmada en `.github/workflows/procedural-world-tests.yml`; no hacía falta añadir un patrón redundante. |
| DOC-01 | Baja | Documentación | Hay comentarios en `world_terrain_visual.gd` que parecen describir una capa compartida o un orden que no coincide con la implementación por capas/z-index actual. | Abierto | Contrastar cada comentario con el código y corregirlos cuando se autorice la fase de cambios. |
| INV-02 | Media | Identidad del objeto al equipar | La búsqueda usa coincidencia estricta por ID cuando el objeto solicitado incluye ID; solo permite fallback por nombre si ambos carecen de ID. El contrato UI prueba nombres repetidos, IDs distintos y un ID inexistente. | Corregido pendiente de ejecución | Ejecutar `test_inventory_overflow_ui.tscn` y verificar el equipamiento visual en runtime. |
| INV-03 | Media | Capacidad visible del inventario | La UI usa `InventoryScroll` y grupos `RESERVA N` para mostrar todas las ranuras conservadas en el snapshot, sin truncar objetos adicionales. | Corregido pendiente de ejecución | Ejecutar `test_inventory_overflow_ui.tscn` y verificar desplazamiento/selección en ventana real. |
| MISS-01 | Alta | Recompensas/ciclo de misiones | `Main` consume `recompensa_disponible`; `MissionManager` guarda `recompensas_reclamadas`, aplica recompensas de forma idempotente y revierte entregas parciales. Se añadió bloqueo durante la transacción para que el `inventory_changed` emitido por rollback no genere un bucle de reintentos. Las recompensas canónicas que solo contienen `item_id` se resuelven contra `GarliaWorldItems`; al cargar el catálogo se reintentan las recompensas pendientes. La lectura de Supabase confirmó que «Conocer a Abel» entrega una Espada de Madera por UUID con `datos` vacío. | Resuelto verificado | `MissionRewardDelivery: PASS` y `MissionManagerContract: PASS` en CI Godot 4.7 run `43916861872`; cubre rollback con inventario lleno, reintento, resolución por UUID e idempotencia. La prueba de continuidad de una partida guardada tras entrega queda en la siguiente fase. |
| SOCIAL-01 | Media | Relaciones sociales | `RelationshipSystem` carga reglas y regalos desde `SocialRepository`; no se encontró fallback local. Si las reglas no cargan, `obtener_relacion()` puede devolver `{}` y `registrar_dialogo()` no modifica la relación. `SocialRepository` emite error y descarta la respuesta fallida sin reintento visible. | Abierto | Probar reglas/regalos con red ausente y restauración de conexión; definir caché local si se requiere gameplay social offline. |
| CONFIG-01 | Baja | Configuración/perfilado | `project.godot` usa viewport base 960×540 y overrides de ventana 1920×1080; métricas anteriores tomadas con otra resolución no son comparables directamente. | Abierto | Fijar perfil de prueba, renderer, resolución y equipo antes de comparar rendimiento. |

## Protocolo mínimo de pruebas de inventario y drops

Estas pruebas son casos de verificación, no resultados ejecutados. Hacerlas con datos de prueba aislados y registrar inventario/objetos antes y después; no usar partidas importantes.

### INV-01 — recogida parcial

1. Preparar un inventario con una pila compatible de 9/10 y sin slots libres.
2. Crear en el mundo una pila de 3 del mismo ID, con `max_stack=10`.
3. Intentar recoger una vez; registrar retorno, cantidad del inventario y cantidad del objeto del mundo.
4. Repetir una vez y comparar el total combinado.
5. Criterio de aceptación: ninguna unidad se duplica ni desaparece; la cantidad transferida y el remanente del mundo concuerdan.

### ITEM-03 — soltar objeto con infraestructura no disponible

1. Tener un objeto en un slot y registrar su ID/cantidad.
2. Probar con `_entities_root` ausente; repetir con `_entity_manager` ausente y con fallo controlado de `registrar_global()`.
3. Soltar el objeto y comprobar si aparece un `WorldItem` registrado.
4. Criterio de aceptación: el inventario solo descuenta el objeto si la creación/registro del objeto en mundo devuelve éxito; ante fallo, se conserva íntegro en inventario.

### ITEM-01 — solicitud de drop fallida

1. Encolar un drop de una criatura y provocar, por separado, fallo inmediato de `HTTPRequest.request()`, timeout/desconexión, respuesta HTTP no-2xx y JSON no-array.
2. Registrar tamaño de cola, criatura solicitada, número de peticiones y número de objetos creados.
3. Confirmar que la solicitud fallida se reintenta con límite/backoff o queda en una cola de fallos recuperable; las solicitudes posteriores deben continuar.
4. Criterio de aceptación: no perder silenciosamente una solicitud y no crear duplicados cuando una respuesta exitosa se procese una sola vez.

### Estado de ejecución

La inspección disponible es estática. No se afirma que estos casos hayan sido ejecutados en Godot. El siguiente paso de ejecución requiere abrir la rama auditada en un entorno Godot y correr escenarios controlados con registro de cantidades y nodos creados.

## Estado del terreno

La auditoría anterior observó que:

- La arquitectura activa separa `WorldStreamer → WorldTerrain → WorldTerrainVisual → TileMapDual/DisplayLayer`.
- Las pruebas existentes verifican varias invariantes estructurales, pero no una imagen final de referencia.
- El CI correcto es evidencia de compilación/importación y de las pruebas que se ejecutaron; no es evidencia suficiente de ausencia de seams, oclusión incorrecta o pérdida visual de bordes.
- Los datos históricos de tiempos de generación/frame mencionados en conversaciones anteriores no deben presentarse como mediciones actuales sin repetirlos bajo una configuración controlada.

**Pista nueva (TERR-02, todavía no confirmada):** el atlas se segmenta en regiones `tile_size × tile_size`, mientras el comentario afirma que la máscara alfa se normaliza sin que `_crear_base_tile()` realice esa operación. Si los bordes ilustrados deben sobresalir de la celda, hay que verificar primero si el propio atlas los recorta; el orden `z_index = -4095 + zone` también puede hacer que una zona de ID mayor oculte píxeles opacos de una menor. Ninguna de estas dos hipótesis se declara raíz confirmada sin comparar el PNG, el atlas y una captura del caso mínimo.

**Próximo paso de terreno:** capturar un caso mínimo y reproducible, registrar coordenadas/tiles/orden de dibujo, y comparar contra una imagen esperada antes de proponer cambios.

## Orden recomendado para la próxima pasada

1. Completar la revisión de `GameState`, carga/guardado y aplicación de estado al cambiar de zona.
2. Auditar equipamiento, hotbar y consumo de objetos, especialmente transferencias parciales y persistencia.
3. Seguir misiones y relaciones sociales desde el evento de gameplay hasta el estado guardado.
4. Mapear inicio de escena, spawn del jugador y carga del snapshot offline.
5. Verificar los contratos de Auth/REST/RLS sin modificar tablas ni políticas.
6. Volver al terreno con una reproducción visual y perfilado de fases.
7. Actualizar esta tabla con nuevos hallazgos y pruebas; evitar duplicar IDs para el mismo defecto.

## Límites de esta revisión

- Es una auditoría estática sobre el SHA indicado; los archivos pueden cambiar después.
- No se ejecutó el juego localmente ni se realizó una prueba visual automatizada de píxeles.
- La ausencia de una referencia encontrada no demuestra que no exista en todo el proyecto; se debe ampliar la búsqueda antes de declarar una función ausente.
- Las afirmaciones sobre RLS dependen de las políticas y grants reales de Supabase, que no se modificaron en esta fase.


## Actualización de rama — 2026-11-16

Esta sección sustituye los estados históricos para los hallazgos revalidados en `fix/p0-godot47-crafting-token-type`.

- CI completo Godot 4.7: `success`, run `43924866198`, commit `1ceaad725f31e47cbd6446e502463c9eb422fc2b`; 40 pasos, sin fallos.
- `INV-01`, `ITEM-03`, `SAVE-01`, `WORLD-01` y `MISS-01`: **Resuelto verificado**.
- Las recompensas de misiones resuelven UUIDs desde el catálogo canónico; rollback y reintentos no generan ciclos recursivos.
- Auth/RLS por endpoint, refresh real de sesión, offline end-to-end, continuidad de guardado de una partida completa, solicitud REST real del catálogo de especies y pruebas visuales Android/PC siguen en el backlog.
- PR #12 sigue en borrador. `main` no se modificó; Supabase se consultó solo en lectura y no recibió cambios.


## Actualización de diálogo — 2026-11-16

- `DialogueSystem` aplica un ritmo de revelado más lento cuando la actividad capturada del NPC indica desplazamiento; los diálogos explícitos de tránsito conservan la última línea 2,5 s antes del cierre automático.
- Las despedidas y la frase del jugador se adaptan a caminar frente a trabajo, evitando tratar un paseo como una obligación laboral.
- `DialogueSocialMenu` comprueba ritmo pausado y despedidas de tránsito/trabajo. CI Godot 4.7: run `43929922701` (#1654), 40 pasos completados sin fallos.
- Pendiente: prueba visual en partida real y revisión de las frases que llegan desde datos externos; CI headless no demuestra legibilidad física en Android.



## Actualización de diálogo — 2026-11-16 (contexto interior y voces)

- Los NPC que caminan dentro de un edificio ya no anuncian el destino exterior de su siguiente tramo. Los saludos y despedidas describen el movimiento local y usan el contexto `dentro_edificio`.
- Las despedidas distinguen también si el personaje está caminando, trabajando o simplemente conversando; caminar no se presenta como una tarea que impide hablar.
- `NPCVoiceProfile` deja de aplicar normalizaciones generales que empujaban a todos los habitantes al mismo registro. Conserva ajustes puntuales por personaje.
- El fallback social incorpora respuestas diferenciadas para Mara, Ivo y Nima en planes, aficiones, preocupaciones, consejos, estado de ánimo y reacciones de rutina.
- Se reescribieron conversaciones ambientales de Mara/Ivo, Nima/Ivo y Saira/Ivo para que la confianza, el humor, los límites y el interés se expresen mediante sus intercambios, sin convertir cada línea en una explicación de trasfondo.
- Los planes cotidianos ya no concatenan claves internas de horario como texto visible.
- `DialogueSocialMenu` comprueba perfiles de voz y reacciones diferenciadas; CI Godot 4.7: run `43932011916`, **40 pasos completados sin fallos**.
- La validación es headless. Falta revisar la lectura y naturalidad en una partida real, especialmente en Android.
- No se modificaron filas de `dialogos_game`, tablas, RPC ni políticas de Supabase; los cambios de contenido se limitaron a diálogos locales/fallback y conversaciones ambientales del código.



## NPC Mind — núcleo de estado interno y aprendizaje (2026-11-16)

- Se incorporó `NPCMindService` como autoload `NPCMind`, separado de diálogo, navegación y animación.
- Estado individual versionado por habitante: necesidades (descanso, socialización, diversión, seguridad, curiosidad y autonomía), rasgos normalizados, estado emocional inicial, preferencias aprendidas, objetivos y contador de decisiones.
- Las necesidades evolucionan por horas de mundo mediante una función explícita; satisfacción reduce presión sin exceder el rango 0–100.
- Evaluación de actividades combina presión de necesidades, afinidad de rasgos, preferencias aprendidas, prioridad, coste y riesgo. El servicio puntúa y selecciona; todavía no ejecuta acciones ni sustituye el horario.
- Aprendizaje incremental de resultados de actividad usa media acumulada y confianza progresiva para que una sola experiencia no se convierta en preferencia absoluta.
- Los objetivos individuales se pueden establecer, completar y abandonar, con límite de cinco objetivos activos/registrados por personaje.
- `GameStateService` persiste el bloque `npc_mentes` dentro del guardado local de la partida. No se creó almacenamiento remoto ni se modificó Supabase.
- Los perfiles sociales existentes en escala 0–100 se normalizan a 0–1 al incorporarlos al núcleo.
- Prueba `tests/persistence/test_npc_mind_core.tscn`: necesidades, satisfacción, elección, aprendizaje positivo/negativo, objetivos, normalización y roundtrip desde GameState.
- CI Godot 4.7: **41 pasos completados, 0 fallos**, run [#1677](https://github.com/Franilover/Game/actions/runs/43934161188).
- Alcance deliberado: aún no se conecta la elección de actividades al movimiento/rutinas ni se simula tiempo fuera de pantalla. Esa integración se hará después de validar el núcleo.



## NPC Mind — primera conexión con comportamiento en mundo (2026-11-16)

- `NPCScheduleSystem` consulta el servicio `NPCMind` durante la actualización de habitantes vivos en Torres.
- El núcleo procesa intervalos de tiempo del calendario del mundo (en lotes de al menos cinco minutos de juego), aumenta necesidades y aplica alivio según la actividad que el NPC realiza.
- El estado emocional (ánimo, estrés y energía) se recalcula desde las necesidades; no se usa para generar texto.
- En los días libres y franjas de ocio de plaza, los habitantes con perfil definido evalúan tres alternativas propias. La utilidad considera necesidades, rasgos sociales, preferencias aprendidas, coste y prioridad.
- La decisión queda fijada durante el tramo para evitar cambios de actividad cada tick.
- Las decisiones pueden dirigir al NPC a lugares concretos (por ejemplo, Elian a la panadería, Bruna a la forja, Narel al archivo, Ivo a su vivienda y los miembros de la casa real al castillo); se reutiliza el sistema existente de navegación/entrada a edificios.
- Al finalizar el tramo, el resultado observado en la necesidad principal se registra como experiencia positiva/negativa y modifica gradualmente las preferencias futuras.
- La prueba de núcleo cubre procesamiento temporal, satisfacción, actualización emocional y que Ivo/Mara tengan conjuntos de actividades distintos.
- CI Godot 4.7: **41/41 pasos correctos, 0 fallos**, run [#1685](https://github.com/Franilover/Game/actions/runs/43935581554).
- Alcance actual: la autonomía se aplica a alternativas de ocio de día libre, no reemplaza trabajo, guardias, investigaciones ni compromisos. La simulación offline y la iniciativa social basada en objetivos quedan para siguientes etapas.



## Objetivos sociales autónomos de NPC (2026-11-16)

- `NPCScheduleSystem` genera objetivos sociales a partir de la necesidad de socialización y los vínculos registrados: `buscar_compania` o `visitar_amigo`.
- La elección de pareja considera amistad, afecto, confianza, colaboración, tensión y distancia; descarta habitantes muertos, ocupados, en tránsito, dentro de edificios o en conversaciones.
- El objetivo queda registrado en `NPCMind` y persiste en el estado mental. La referencia de ejecución (NPC destino, espera y temporizador) vive en metadatos de la instancia y se reconstruye si la partida vuelve a cargar.
- El NPC traza una ruta hacia un punto cercano a la otra persona, espera el encuentro y completa la interacción tras permanecer juntos. La interacción alivia socialización/diversión, actualiza aprendizaje y registra un recuerdo de relación.
- Los objetivos sociales sólo interrumpen ocio de días libres, entre 09:00–20:00. No desplazan trabajo, guardias, horarios de edificios ni compromisos. Un objetivo se cancela si el compañero desaparece, entra en un edificio o inicia otra interacción; los compañeros en tránsito tienen una espera máxima.
- Los objetivos completados/abandonados se reciclan para que el historial limitado no impida crear objetivos futuros.
- Prueba NPC Mind: valida ciclo de objetivos repetidos y reciclaje del límite. CI Godot 4.7: **41/41 pasos correctos, 0 fallos**, run [#1694](https://github.com/Franilover/Game/actions/runs/43936746181).
- La conversación visible sigue utilizando líneas escritas y condiciones del sistema narrativo existente; no se genera texto automáticamente. El encuentro social puede servir de contexto para escenas ambientales ya definidas.



## Memoria social y asuntos entre NPC (2026-11-16)

- `RelationshipSystemService` ahora conserva asuntos pendientes y promesas entre habitantes dentro de `conversaciones_npc`, junto con el resto de relaciones y conocimientos. Los estados cerrados se mantienen en el historial y no vuelven a generarse desde el mismo recuerdo.
- Una promesa se registra con emisor, destinatario y clave; puede incluir una clave de conocimiento que debe compartirse al cumplirla. Los recuerdos que contienen `promesa_para` y `clave_promesa` pueden materializar esa promesa una sola vez.
- Los conocimientos marcados explícitamente con `requiere_ayuda` y `personaje_relacionado` generan asuntos que el NPC puede tratar con esa persona.
- Los conocimientos con `compartible=true` o tipo `noticia`, `evento_publico` o `conocimiento_compartible` pueden transmitirse si el destinatario aún no los conoce. Se conserva la procedencia y cadena de transmisión.
- Los encuentros sociales priorizan compromisos pendientes, asuntos de ayuda, noticias no compartidas y, después, desacuerdos con tensión >= 18. Resolver un desacuerdo reduce tensión; ayudar y compartir información fortalecen vínculos y dejan recuerdos individuales para ambos participantes.
- El historial de promesas, asuntos, relaciones y conocimientos se guarda localmente en el estado de la partida. No se generan textos con IA. Estos encuentros aún no muestran una conversación visual NPC-NPC: registran motivos, consecuencias y recuerdos; la integración con líneas ambientales escritas queda para una etapa posterior.
- Pruebas NPC Mind cubren registro, transmisión, resolución, selección de motivo y recuperación de promesas/asuntos desde recuerdos. CI Godot 4.7: **41/41 pasos correctos, 0 fallos**, run [#1708](https://github.com/Franilover/Game/actions/runs/43938773401).

## Conversaciones ambientales desde objetivos sociales autónomos (2026-11-16)

- Los encuentros que completa `NPCScheduleSystem` ahora pueden iniciar una conversación ambiental mediante el grupo `npc_conversation_system`.
- Se añadieron líneas escritas para cumplir promesas, tratar asuntos pendientes, compartir noticias, resolver desacuerdos y encuentros cotidianos. Las líneas pasan por el perfil de voz de cada participante.
- Las conversaciones sociales autónomas usan las burbujas ambientales existentes y sólo se muestran cuando el jugador está cerca. Su temporizador continúa aunque el jugador se aleje o tenga abierto otro diálogo.
- Mientras dura el intercambio, el horario no vuelve a mover a los participantes. Al terminar, se liberan los metadatos de conversación y recuperan sus rutinas.
- Se evita aplicar dos veces los cambios de relación: las consecuencias y recuerdos se registran al completar el objetivo social; la capa de conversación sólo presenta el intercambio.
- No se añadió generación de texto por IA ni se modificó Supabase.
- CI Godot 4.7: **41/41 pasos correctos, 0 fallos**, run [#1717](https://github.com/Franilover/Game/actions/runs/43940597598). El primer intento detectó un error de alcance de la variable `motivo`; se corrigió antes de esta ejecución exitosa.
- Sigue pendiente revisar la presentación en una partida real, especialmente Android.

## Variedad de conversaciones sociales (2026-11-16)

- `NPCVoiceProfile` ahora construye tres variantes por motivo social: promesas, ayuda, noticias, desacuerdos, visitas y compañía.
- La selección rota según el historial de interacciones de la pareja y cambia según confianza, amistad y tensión.
- Los diálogos usan expresiones propias de Elian, Bruna, Darven, Saira, Narel, Mara, Ivo y Nima sin imponer modismos uniformes.
- Las conversaciones pueden retomar antecedentes reales del historial de la pareja y el título de una noticia conocida; no se inventan hechos adicionales.
- Se añadieron pruebas de voces diferenciadas, rotación de variantes, continuidad histórica e inclusión de información compartida.
- CI Godot 4.7: **41/41 pasos correctos, 0 fallos**, run [#1719](https://github.com/Franilover/Game/actions/runs/43941877535).


## Limpieza y optimización del ciclo NPC (2026-11-19)

- Se reparó la escena de prueba ausente para la regresión de movimiento NPC; la suite pudo volver a ejecutar esa prueba.
- La regla del tramo nocturno (21:00–06:00) vive ahora en `NPCScheduleRules.es_horario_nocturno()`, con pruebas de límites e invalidación de minutos fuera del día.
- `NPCScheduleSystem.actualizar()` comparte una sola instantánea del grupo de NPC, la referencia del jugador y el calendario del mundo durante el tick. Los métodos sociales, de rutina, ocio y eventos reutilizan ese contexto; fuera del tick conservan el acceso de respaldo a sus fuentes.
- La consulta del grupo `torres_game_npc` se centralizó en `_obtener_npcs_torres()`; la fecha de la reunión del castillo se calcula una vez por grupo.
- La memoria diaria que usan las conversaciones de reunión se separó de `_aplicar_rutina()` en `_actualizar_resumen_diario_reunion()`, manteniendo las claves de metadatos existentes.
- Nueva prueba de integración `tests/world/test_npc_schedule_context.tscn`: snapshot temporal y de NPC, fallback fuera del tick, conservación de actividad significativa y reinicio de memoria al cambiar de fecha. Añadida al workflow.
- Se detectó y corrigió una colisión de nombre entre el acumulador de intervalo y la instantánea temporal (`_tiempo_actualizacion` / `_tiempo_mundo_actualizacion`). Las ejecuciones anteriores a esa corrección fallaron al cargar NPCScheduleSystem; no se cuentan como validación.
- CI Godot 4.7: **46/46 pasos correctos, 0 fallos**, run [#44622633288](https://github.com/Franilover/Game/actions/runs/44622633288). GDScript Quality: **success**, run [#44622597880](https://github.com/Franilover/Game/actions/runs/44622597880).
- Auditoría detallada: secciones 44–51 de `AUDIT_NPC_SCHEDULE_INITIAL.md`.


## Optimización de movimiento NPC (2026-11-19)

- `CreatureMovement._direccion_evitar_superposicion_npcs()`: filtro de distancia con `length_squared()`, raíz sólo para vecinos cercanos, dirección normalizada e ID actual reutilizados por consulta.
- Se mantienen radios, prioridades, filtros de grupo/padre, exclusión de destinos compartidos y repulsión original.
- Regresión ampliada: NPC lejano no altera rumbo; distancia exacta de 34 px no activa separación.
- Primera optimización validada: Godot 4.7 46/46 y GDScript Quality success. Segunda optimización validada: Godot 4.7 **46/46 pasos correctos, 0 fallos** ([run #44623523513](https://github.com/Franilover/Game/actions/runs/44623523513)); GDScript Quality success ([run #44623523563](https://github.com/Franilover/Game/actions/runs/44623523563)).


## Optimización de movimiento NPC (2026-11-19)

- La separación direccional descarta candidatos lejanos con distancia al cuadrado; la prueba cubre vecino lejano y límite de 34 px. Validado: [Godot 4.7 46/46](https://github.com/Franilover/Game/actions/runs/44623203556), [GDScript Quality](https://github.com/Franilover/Game/actions/runs/44623203373) success.
- La corrección final de solapamientos usa ahora el mismo filtro por distancia al cuadrado antes de calcular la raíz. Se añadió un caso de regresión que comprueba la distancia mínima de 28 px. CI de esta segunda modificación pendiente.


## Refactor NPCScheduleSystem — selección de rutina (2026-11-19)

- Extraído `_resolver_rutina_base_y_eventos()` desde `_aplicar_rutina()`: selección calendario/día libre, ocio, invitaciones, evento comunitario y encuentro del trío.
- El helper devuelve un contexto con calendario, rutina y evento; la fase de turnos, prioridad nocturna, clima y movimiento permanece en `_aplicar_rutina()`.
- Añadida regresión para la extensión local de Elian y la no mutación del calendario original.
- CI: [Godot 4.7 46/46](https://github.com/Franilover/Game/actions/runs/44624623124); [GDScript Quality](https://github.com/Franilover/Game/actions/runs/44624623318), ambos success.


## Extracción NPCNavigationSystem — navegación de Torres (2026-11-19)

- La malla AStar, su construcción e invalidación, la detección de cambios de colisión, los costes de terreno y el cálculo de rutas ahora pertenecen a `NPCNavigationSystem`, como nodo de `Main/Systems`.
- `NPCScheduleSystem` conserva rutinas, actividades, interiores y estado de movimiento; recibe navegación por inyección y delega las rutas.
- La señal `malla_reconstruida` permite invalidar rutas de rutina desde el propietario de las decisiones NPC, sin transferir esa responsabilidad al servicio geométrico.
- Se adaptaron las regresiones de límites del mapa y búsqueda de celda transitable. Se añadieron escenas ejecutables para los límites de Torres y la construcción/cálculo/invalidez de la malla real; ambas se incorporaron al workflow. No se cambian puertas, escenas de edificios, datos guardados ni Supabase.
- CI Godot 4.7: **48/48 pasos completados, 0 fallos** ([run #44626438272](https://github.com/Franilover/Game/actions/runs/44626438272)); GDScript Quality: **success** ([run #44626236415](https://github.com/Franilover/Game/actions/runs/44626236415)).


## Transición NPC entre edificios (2026-11-19)

- Extraído `_salir_de_edificio_para_cambiar_rutina()` de `_aplicar_rutina()`; conserva cancelación de animaciones/paseos, reparentado, colisiones, metadatos y ocultación durante interiores activos.
- `ReinoTorres.sacar_npc_del_interior()` queda como fuente única de la posición del umbral; se elimina el recálculo duplicado del planificador.
- `test_npc_building_entry_collision` ejercita el helper real y comprueba umbral, reparentado, metadatos, visibilidad, interacción y colisiones.
- CI Godot 4.7: **48/48 pasos, 0 fallos** ([run #44628441771](https://github.com/Franilover/Game/actions/runs/44628441771)); GDScript Quality: **success** ([run #44628441413](https://github.com/Franilover/Game/actions/runs/44628441413)).


## Resolución del destino de rutina (2026-11-19)

- Extraído `_resolver_destino_rutina_local()` como cálculo de coordenadas sin efectos secundarios; recibe la variación de posición ya tipada.
- Se conservan hogar personalizado, umbral de edificio, posición absoluta de plaza, anclas por habitante, variaciones individuales y perímetro de 118 px para NPC adicionales.
- `test_npc_schedule_context` cubre los cinco casos de selección de destino.
- CI Godot 4.7: **48/48 pasos, 0 fallos** ([run #44628969650](https://github.com/Franilover/Game/actions/runs/44628969650)); GDScript Quality: **success** ([run #44628969766](https://github.com/Franilover/Game/actions/runs/44628969766)).


## Búsqueda compartida de mobiliario interior (2026-11-19)

- Se unificó la búsqueda de sprites por tokens para selección de puestos y animaciones de postura.
- La selección conserva todos los muebles compatibles y el orden de escena; la animación sigue usando el primero.
- Se añadieron casos de cama/litera, silla/asiento, orden y búsqueda vacía a `test_npc_schedule_context`.
- CI Godot 4.7: **48/48 pasos, 0 fallos** ([run #44629354647](https://github.com/Franilover/Game/actions/runs/44629354647)); GDScript Quality: **success** ([run #44629354490](https://github.com/Franilover/Game/actions/runs/44629354490)).


## Interrupción de actividades interiores por cinemáticas (2026-11-19)

- Una cinemática cancela el paseo interior activo y libera el control de locomoción del NPC.
- Se conserva el siguiente horario del paseo para que la actividad pueda reanudarse sin reiniciar su cadencia.
- Las conversaciones ambientales mantienen su contrato de pausa temporal y conservación de ruta.
- `test_npc_schedule_context` comprueba la cancelación de una ruta real y la conservación del siguiente horario.
- CI Godot 4.7 y GDScript Quality pendientes.


### Ampliación: regresión de reanudación

- La prueba de cinemática verifica ahora también que el paseo pendiente se reanude al terminar la interrupción.
- Se valida el contrato con `CreatureMovement` real, el contenedor `Habitacion_panaderia` y la misma hora programada.
- Se comprueba que el horario pendiente no cambie al reanudar.
- CI Godot 4.7 y GDScript Quality pendientes.


## Replanificación de paseos interiores por cambio de actividad (2026-11-19)

- Se registra la actividad que originó cada paseo interior.
- Un cambio de actividad dentro del mismo edificio cancela el destino anterior y vuelve a seleccionar un puesto según la nueva tarea.
- Se limpia la metadata de actividad al detener o completar el paseo.
- La regresión cubre interrupción cinematográfica, reanudación y cambio de tarea en el mismo interior.
- CI Godot 4.7 y GDScript Quality pendientes.


## Regresión integrada de cambio de edificio durante interior activo (2026-11-19)

- La prueba ejecuta la transición del planificador `_salir_de_edificio_para_cambiar_rutina()` directamente.
- Comprueba que el NPC se retire de la habitación, limpie la identidad del edificio anterior y permanezca oculto/no interactuable/sin colisiones mientras el jugador sigue dentro.
- Comprueba que al salir el jugador se restauren visibilidad, interacción y colisiones originales.
- Sin cambios de comportamiento productivo; CI Godot 4.7 y GDScript Quality pendientes.


## Contrato de autoridad de movimiento NPC (2026-11-19)

- Se verificó que `CreatureMovement` es el ejecutor único; agenda, conversaciones, acercamientos e historias sólo coordinan estados y rutas.
- Prioridad documentada: pausa temporal, ruta de rutina, restricción de criatura inmóvil, dirección externa y movimiento autónomo.
- Se aclaró la diferencia crítica entre `detener_por_rutina()` (mantiene el bloqueo de control con ruta vacía) y `detener()` (libera el modo de rutina).
- El acercamiento a iniciativa restaura la rutina al finalizar/cancelar; las actividades y objetivos sociales se procesan con prioridad excluyente en el tick.
- No se detectó una colisión de órdenes que justifique añadir un controlador o modificar producción. La siguiente cobertura útil es probar precedencia de órdenes y ciclo completo de iniciativa.
- CI de los cambios de regresión previos continúa en ejecución; no se declara validación hasta su resultado.


### Cobertura del contrato de movimiento NPC

- Nueva regresión `test_creature_movement_authority`: precedencia ruta/dirección externa, pausa y reanudación, diferencia entre detener por rutina y liberar el control, limpieza de dirección externa.
- Usa la escena real `Creature` y el componente `CreatureMovement`; añadida al workflow headless.
- CI pendiente.


### Recuperación segura tras cancelar iniciativa NPC

- Corregida la salida temprana de `finalizar_acercamiento_social()`: siempre detiene la ruta temporal y limpia tránsito/firma antes de comprobar disponibilidad del mundo, zona, navegación o calendario.
- Evita que el NPC continúe caminando hacia la antigua posición del jugador cuando el diálogo termina durante una transición o con calendario no disponible.
- `test_npc_schedule_context` recorre la cancelación real de `NPCConversationSystem`, simula pausa/reanudación del diálogo y comprueba que agenda y movimiento liberen el acercamiento sin contexto mundial.
- CI pendiente.


## Continuación P0 — 2026-11-20

La rama de trabajo recibió correcciones adicionales de persistencia que todavía no deben marcarse como verificadas hasta ejecutar Godot/CI:

| ID | Prioridad | Área | Hallazgo y corrección | Estado | Verificación pendiente |
|---|---|---|---|---|---|
| SAVE-02 | Alta | Validación del payload | GameState valida ahora la estructura anidada de `inventario_estado`: items deben ser diccionarios, hotbar debe ser un arreglo numérico, equipo debe contener diccionarios y los selectores deben ser numéricos. Valida el campo canónico `hotbar_indices` sin asumir una migración de formatos históricos no demostrada. | Corregido pendiente de prueba | Ejecutar `GameStateSavePayloadContract` en Godot 4.7/CI y probar un save corrupto real con respaldo válido. |
| INV-04 | Alta | Restauración de equipo | La carga de equipamiento ahora reemplaza todas las ranuras y solo acepta armaduras compatibles en cabeza/torso/pies. El controlador notifica el estado completo y la UI ya no añade equipo sobre el anterior. | Corregido pendiente de prueba | Ejecutar `InventoryEquipmentTransaction`; probar dos cargas consecutivas en la misma instancia de inventario y comprobar que no sobreviva equipo del primer save. |

Esta continuación no cambia Supabase ni el formato/versionado de los saves. Las nuevas pruebas están integradas en pasos ya existentes del workflow; no hay confirmación de ejecución en esta sesión.

| SAVE-03 | Alta | Integridad del payload | La validación comprueba ahora que la versión sea entera, metadata `mundo/semilla/generador` tenga tipos válidos, `elapsed_time/scene` sean compatibles y los campos numéricos/vectoriales de Player no contengan tipos arbitrarios. | Corregido pendiente de prueba | Ejecutar `GameStateSavePayloadContract` y probar listado/carga de un JSON con metadata corrupta. |


| ZONE-01 | Alta | Transiciones de zona | El destino se carga e instancia antes de descargar la zona actual; fallos de ruta/instanciación cancelan la transición sin dejar el manager bloqueado. | Corregido pendiente de ejecución | Ejecutar `test_zone_manager_torres_fallback.tscn` y probar navegación real entre Torres, Hogar y Mundo Abierto. |

| ZONE-02 | Crítica | Persistencia del mundo compartido | Antes se advertía de un fallo al guardar el mundo global pero se descargaba igualmente la zona. Ahora ZoneManager aborta la transición, libera la escena destino preparada y conserva la zona actual si GlobalWorldStore no confirma el snapshot. | Corregido pendiente de prueba de fallo de escritura | Simular una ruta global no escribible en un entorno aislado y confirmar que la zona actual permanece activa. |

| SAVE-04 | Alta | Descubrimiento de partidas recuperables | `listar_ids_partidas()` ahora incluye respaldos `.json.bak` válidos cuando falta el archivo principal. No lista temporales `.tmp` ni respaldos corruptos; `obtener_partidas()` valida el contenido y `leer_partida()` intenta restaurarlo. | Corregido pendiente de CI | Ejecutar `SaveFileRepositoryContract` y comprobar en el menú de partidas una recuperación con sólo `.bak`. |


## Operaciones de combate sobre nodos pendientes de eliminación (2026-11-20)

- Hallazgo: `queue_free()` difiere la liberación hasta el final del frame. Durante esa ventana, `is_instance_valid()` e `is_inside_tree()` todavía podían ser verdaderos y permitir un ataque tardío.
- Corrección: `CombatTargeting` rechaza atacantes/objetivos con `is_queued_for_deletion()`; `CombatDamage` aplica la misma frontera final al objetivo. `CombatSystem.solicitar_danio_desde_entidad()` y `CombatWeaponAttackValidator` identifican el objetivo pendiente como `objetivo_invalido` antes del contacto.
- Regresión: `test_combat_entity_attack_contract` comprueba API genérica, daño directo y atacante pendiente; `test_combat_weapon_attack_contract` comprueba la ruta de armas.
- Estado: corregido en código, pendiente de ejecución Godot 4.7 y CI. La protección cubre estas rutas de combate, no declara resuelto el ítem general de entidades inválidas del P0.


## Defensa propia de criaturas en combate (2026-11-20)

- Hallazgo: la armadura equipada mitigaba el daño del jugador, pero `Creature._aplicar_danio_recibido()` entregaba el daño bruto a `Entity`; `stats_dnd.defensa` no intervenía.
- Corrección: las criaturas aplican `CombatDefense.aplicar()` con su defensa numérica antes de reducir salud. `danio_recibido` emite el daño posterior a mitigación y conserva el atacante.
- Regresión: `CreatureAISignalContract` ahora verifica defensa 3 frente a daño 7 (4 de daño efectivo), atribución y muerte.
- Estado: implementado; pendiente ejecutar el contrato en Godot 4.7/CI.
- Límite: resistencias e inmunidades por tipo no se implementan hasta que el modelo de ataque defina un tipo de daño real. No se inventaron categorías ni reglas elementales.


## Ataque melee a múltiples objetivos (2026-11-20)

- Hallazgo/cobertura: el hitbox guarda los objetivos ya afectados para impedir golpes repetidos, pero debe seguir procesando otros objetivos válidos dentro del mismo barrido.
- Regresión añadida a `CombatAttackExecutor`: un solo hitbox daña una vez a dos entidades distintas y no vuelve a dañar la primera al detectarla de nuevo.
- El workflow `procedural-world-tests.yml` ya ejecuta esa escena; no se añadió un paso duplicado.
- Estado: prueba añadida, pendiente de CI. La prueba invoca la detección del hitbox directamente; no sustituye la validación de colisiones físicas en una escena de juego.


## Rechazo temprano de acciones tras la derrota del jugador (2026-11-20)

- Hallazgo: las entradas de combate comprobaban `is_alive` en algunos puntos, pero las rutas de creación y la señal del controlador no compartían la validación completa de árbol/cola de eliminación.
- Corrección: las acciones primaria/secundaria, solicitudes tardías, uso de objeto activo y creación de melee/proyectil utilizan `CombatTargeting.es_atacante_valido()`.
- Regresión: `CombatTemporalContract` comprueba que un jugador derrotado no pueda iniciar ninguna de las dos entradas ni crear un hitbox mediante una señal tardía.
- Estado: implementado; pendiente de CI y ejecución local.


## Contrato de cooldown de combate (2026-11-20)

- Corrección: las entradas primaria/secundaria devuelven rechazo durante el cooldown en vez de informar una solicitud aceptada que el sistema luego descarta. El handler conserva la protección frente a señales tardías.
- Normalización: melee, arma/proyectil y pala inicializan el cooldown con el mismo helper y no admiten duraciones negativas.
- Regresión: `CombatTemporalContract` cubre la entrada durante cooldown, el handler tardío y la configuración negativa.
- Estado: implementado; pendiente de CI y prueba en partida.


## Frontera de atacante en CombatDamage (2026-11-20)

- Hallazgo: las rutas de alto nivel validaban al atacante, pero una llamada directa al resolver central podía atribuir daño a una entidad que nunca entró al árbol o ya no era operativa.
- Corrección: `CombatDamage.aplicar()` valida al atacante no nulo antes y después del modificador mediante `CombatTargeting.es_atacante_valido()`. El daño ambiental sin atacante explícito conserva `null`.
- Regresión: `CombatEntityAttackContract` cubre atacante fuera del árbol; el contrato de Creature ahora usa una entidad atacante válida.
- Estado: implementado; pendiente de CI.


## Elegibilidad de atacantes y no-combate Garumi (2026-11-20)

- Hallazgo: `CombatTargeting` exigía una Entity viva y dentro del árbol, pero no comprobaba que siguiera siendo un combatiente activo. Un Garumi conserva `is_alive=true` por diseño y podía superar esa primera frontera como atacante si se invocaba la API directamente.
- Corrección: el atacante también debe pertenecer a `damageable`. Esto excluye Garumis y proxies de criaturas desactivados; no cambia su presencia, vínculo ni habilidades de exploración.
- Regresión: `CombatEntityAttackContract` comprueba que Garumi no pueda iniciar ataques desde CombatSystem ni atribuir daño a través de CombatDamage.
- Estado: implementado; pendiente de CI.


## Clasificación de objetivos rechazados (2026-11-20)

- `solicitar_danio_desde_entidad()` devuelve ahora `objetivo_derrotado` para objetivos vivos=false y `objetivo_no_daniable` para entidades fuera del grupo de daño, conservando `objetivo_invalido` para referencias/instancias fuera de juego.
- La prueba de atacante pendiente utiliza un segundo objetivo vivo, evitando invocar APIs tipadas con una referencia que el propio test ya liberó.
- Estado: corrección implementada; pendiente de CI.


## Resultado de validación P1 de combate (2026-11-20)

- Godot 4.7: PASS en los contratos de criatura/defensa, temporalidad, resolver de objetos, executor melee/proyectiles, proyectiles, efectos de impacto, validación de armas, ataque de entidades y cola de eventos.
- GDScript Quality (Advisory): PASS.
- El workflow completo continúa fallando después del bloque de combate en `PlayerEteriumRestoreReadiness` (error de liberación de objeto RefCounted en la línea 49); no es una regresión de combate.
- Pendiente real de P1: validar colisiones físicas y balance dentro de una partida; definir resistencias/inmunidades solo cuando exista un contrato explícito de tipos de daño.


## Daño efectivo aislado por solicitud (2026-11-20)

- Hallazgo: calcular el daño con `salud_antes - salud_después` después de `health_changed` mezcla el golpe actual con otros golpes síncronos disparados por listeners. El evento `Creature.danio_recibido` podía publicar un total incorrecto y el robo de vida vampírico podía curar de más.
- Corrección: `Entity`, `Player` y `Creature` devuelven el daño de la invocación; `CombatDamage.aplicar_y_obtener_danio()` propaga el resultado. El método booleano antiguo permanece por compatibilidad.
- Efectos posteriores, señales de impacto y robo de vida usan el daño mitigado real, no el valor bruto de arma.
- Regresiones: `CreatureDamageReentrancy` verifica dos golpes anidados, su atribución y cantidad independiente; `PlayerVitalStateContract` verifica retorno de daño para fisiología normal y compartida. Ambas integradas y aprobadas en CI, junto con todos los contratos de combate.
- GDScript Quality también pasó. El workflow general falla posteriormente en `PlayerEteriumRestoreReadiness` por liberar un `RefCounted` (línea 49), sin relación con combate.
- Estado: código y contratos automatizados aprobados; pendiente validación visual y balance en partida.


## Colisiones físicas de combate y tunneling de proyectiles (2026-11-20)

- Regresión detectada al sustituir las pruebas simuladas por colisiones físicas: el test melee debía dar al hitbox el override de daño real de una acción desarmada y nombrar la forma de colisión como espera `Entity` para crear su hurtbox.
- Corrección de gameplay: `CombatProjectile._physics_process()` consulta el segmento recorrido con `PhysicsRayQueryParameters2D` antes de mover el proyectil; excluye al atacante y procesa hurtboxes/entidades mediante la ruta existente de impacto único.
- Pruebas físicas: `CombatAttackExecutor` detecta un hurtbox real en melee; `CombatProjectileContract` confirma un impacto contra un hurtbox de 12 px atravesado en un solo paso de 100 px.
- Estado: implementado y validado por Godot 4.7 CI; pendiente revisión visual y de balance dentro de partida.

## T2 — extracción inicial de percepción de criaturas (2026-11-20)

- Hallazgo: CreatureAI mezclaba descubrimiento de candidatos con política ecológica y decisiones de estado.
- Cambio: CreaturePerception concentra el descubrimiento del jugador explícito, jugadores conectados y entidades activas del WorldEntityManager. CreatureTargetSelector escoge el candidato elegible más cercano; CreatureAI conserva la política ecológica y de especie mediante callback. Percepción no equivale a hostilidad.
- Seguridad: se excluyen nodos inválidos, muertos, fuera del árbol o pendientes de queue_free(). Garumis pueden ser percibidos como habitantes, pero siguen excluidos de objetivos hostiles por la política existente.
- Regresión: CreatureAITargetPolicy cubre descubrimiento, presencia perceptible de Garumis, descarte de entidades pendientes, elección del objetivo más cercano y actualización al cambiar distancias.
- Estado: percepción y selección genérica implementadas y validadas en Godot 4.7 CI. La decisión de estados y ejecución de conductas siguen dentro de CreatureAI y quedan pendientes.

## Corrección del bloqueo de CI de restauración Eterium (2026-11-20)

- PlayerEteriumRestoreReadiness llamaba free() a cuatro instancias que extienden RefCounted (PlayerEteriumRuntime, PlayerEteriumCoordinator y VitalState).
- Se retiró la liberación manual inválida; su vida se gestiona por referencias.
- Estado: corregido y validado en CI; `PlayerEteriumRestoreReadiness` vuelve a pasar.

## Recuperación de CI completo y corrección de test de inventario (2026-11-20)

- `PlayerEteriumRestoreReadiness` pasó después de retirar las llamadas `free()` inválidas sobre `RefCounted`.
- El siguiente bloqueo fue un error de compilación en `test_inventory_equipment_transaction.gd`: el arreglo se declaraba como `errors`, pero cuatro aserciones escribían en `errores`. Se corrigió el nombre sin alterar la lógica de producción.
- La suite completa `Garlia Godot 4.7 Regression Tests` terminó en success; `GDScript Quality (Advisory)` también pasó.
- Ejecución: https://github.com/Franilover/Game/actions/runs/44690270664.


## Validación de T2 — percepción y selector de objetivos (2026-11-20)

- La suite completa `Garlia Godot 4.7 Regression Tests` pasó después de extraer `CreaturePerception` y `CreatureTargetSelector`.
- `GDScript Quality (Advisory)` también pasó.
- La prueba de política verifica que el selector elige el candidato elegible más cercano, cambia de objetivo al cambiar distancias y que la percepción no convierte a Garumis en objetivos hostiles.
- Ejecución: https://github.com/Franilover/Game/actions/runs/44690720916.

## Memoria de objetivo tras pérdida de entidad (2026-11-20)

- Hallazgo: al desaparecer el nodo perseguido, CreatureAI cambiaba directamente a EXPLORANDO. Aunque guardaba ultima_posicion_objetivo, la investigación también se cancelaba si objetivo quedaba inválido.
- Corrección: se mantiene un indicador explícito de última posición conocida. Al perder un objetivo durante persecución, se pasa a INVESTIGANDO, se recorre la posición memorizada y se vuelve a EXPLORANDO al llegar o agotar la duración.
- Regresión: CreatureAITargetPolicy libera el nodo objetivo, verifica la transición a INVESTIGANDO, confirma que conserva la pista y comprueba el retorno a exploración al alcanzar la posición.
- Estado: implementado y validado en la suite completa Godot 4.7 CI; GDScript Quality también pasó.
- Ejecución: https://github.com/Franilover/Game/actions/runs/44691254596.

## T2 — separación de decisión y ejecución de IA (2026-11-20)

- Se añadió `CreatureStateDecision`, una política pequeña y pura que traduce las respuestas de especie (`atacar`, `huir`, `perseguir`, `investigar`) a intenciones.
- `CreatureAI` aplica esas intenciones y conserva la ejecución concreta: validación de alcance, transición, locomoción y manejadores especializados.
- Exploración, investigación y recuperación comparten el despachador de decisiones, respetando qué respuestas admite cada estado. Una respuesta no permitida o desconocida no crea una conducta.
- `CreatureAITargetPolicy` cubre normalización, respuestas desconocidas y restricciones de persecución/investigación.
- Estado: implementación y regresión añadidas; CI de esta revisión pendiente.


## T2 — recuperación local de obstáculos para criaturas (2026-11-20)

- Hallazgo: el seguro antiatasco de CreatureMovement sólo se aplicaba a NPC de Torres. Las criaturas normales podían conservar la dirección bloqueada indefinidamente aunque la IA siguiera enviando el mismo objetivo.
- Cambio: la recuperación tras falta de progreso se generalizó a instancias Creature. Consulta la geometría estática con PhysicsShapeQueryParameters2D (capa 1), independientemente de collision_mask=0 de Creature/Garumi, y mantiene el desvío mientras continúe libre. La comprobación sólo se activa tras acumular 0.8 s sin avance; no añade una consulta de colisión por frame normal.
- Regresión: CreatureMovementNPCSafety ahora crea una pared física y verifica con la máscara de colisión predeterminada que una criatura no perteneciente a torres_game_npc elija y mantenga un desvío ante una pared de la capa estática 1.
- Límite: no es navegación global; no encuentra rutas alrededor de paredes largas, habitaciones complejas ni laberintos. NavigationAgent2D no está integrado en el flujo de IA actual.
- Estado: código y regresión añadidos; pendiente de CI y validación visual en partida.


## T2 — Utility AI inicial de necesidades (2026-11-20)

- Se incorporó CreatureUtilityAI como evaluador puro de urgencias y selector determinista.
- Se conectó a CreatureAI para comparar hambre y fatiga sólo cuando las acciones correspondientes están configuradas y son ejecutables.
- Se mantienen los umbrales, dieta declarada y recuperación fisiológica. Pesos opcionales permiten variar prioridades por especie; sin ellos se usan pesos iguales.
- El descanso mantiene histéresis hasta el umbral de salida, evitando alternancia rápida entre actividades.
- La prueba existente CreatureAITargetPolicy ahora cubre puntuación, empate, selección contextual y liberación del descanso.
- Pendiente: ampliar Utility AI a objetivos de supervivencia y contexto, sin duplicar la selección ecológica; validar rendimiento y comportamiento visual.
- Estado: implementación validada por la regresión completa y GDScript Quality en el run `44694059864`. La ampliación posterior de lectura segura de configuración queda en validación.


## T2 — lectura segura de parámetros Utility AI (2026-11-20)

- Se añadió lectura numérica validada para umbrales, pesos y salida de histéresis; valores no numéricos o no finitos usan el valor por defecto.
- Se amplió CreatureAITargetPolicy con configuraciones mal formadas para evitar errores de conversión durante la decisión.
- Estado: implementado; CI pendiente.

## T2 — memoria individual de interacción (2026-11-20)

- Implementado `CreatureInteractionMemory` como componente local, temporal y acotado.
- Integrado con el daño recibido por `CreatureAI`, opt-in por `memoria_interaccion.activo`; la respuesta se aplica sólo al atacante recordado y admite las cuatro respuestas ya soportadas.
- Las pruebas de memoria cubren aislamiento entre actores, límite de intensidad, exclusión de Garumis, expiración y limpieza de referencias débiles cuando el actor se libera.

- No persiste recuerdos, no modifica el canon y no incluye Garumis.
- Pruebas ampliadas para identidad individual, acumulación, decaimiento, expiración y retorno al comportamiento base.
- Estado: implementación realizada; regresión completa y GDScript Quality aprobados en los commits de pruebas `d130202` (runs `44695492033` y `44695492008`).


## T2 — límite de recuerdos por criatura (2026-11-20)

- Se limita `CreatureInteractionMemory` a 16 actores recordados simultáneamente por criatura.
- Al superar el límite, se elimina el recuerdo de menor agresión acumulada; los empates se resuelven por menor duración restante.
- Se amplía `CreatureAITargetPolicy` para comprobar el límite y la conservación de recuerdos intensos.
- Estado: implementación enviada; regresión y calidad GDScript pendientes de CI.


## T2 — familiaridad individual a partir de avistamientos (2026-11-20)

- La memoria de criatura ahora separa agresión recibida de familiaridad acumulada por encuentros visuales repetidos.
- CreatureAI registra candidatos vivos dentro del radio de percepción, con un cooldown por individuo para evitar sumar familiaridad cada tick.
- La familiaridad tiene incremento acotado, decaimiento lento y caducidad; no se interpreta como confianza y no sobrescribe reglas ecológicas ni respuestas específicas.
- El límite de 16 recuerdos conserva ahora los individuos con mayor experiencia acumulada (agresión + familiaridad).
- Pruebas añadidas para cooldown, decaimiento, exclusión de Garumis y conexión con percepción.
- Estado: código y pruebas añadidos; CI y validación visual pendientes.


## T2 — relaciones individuales y adaptación acotada de criaturas (2026-11-20)

- Se amplió la memoria con confianza derivada únicamente de interacciones positivas explícitas; familiaridad sigue naciendo de avistamientos y agresión de daño recibido.
- Se añadió una clasificación derivada por individuo y precedencia de hostilidad ante recuerdos contradictorios.
- CreatureAI expone un punto de integración opt-in para eventos positivos confirmados. La confianza puede habilitar únicamente `investigar`, con puntuación de Utility AI; nunca puede ordenar atacar/perseguir.
- Se reutiliza la lista de candidatos obtenida por percepción para reducir consultas repetidas durante el mismo tick.
- Los recuerdos siguen limitados a 16 individuos, con referencias débiles, decaimiento y expiración.
- Pendiente: identificar un evento positivo de gameplay que tenga semántica inequívoca; no conectar diálogo o proximidad como recompensa social. Pendiente también validación visual y profiling con poblaciones grandes.
- Estado: código y pruebas añadidos; CI de la serie en ejecución. Un run anterior falló por una expectativa de test corregida posteriormente; no se declara aprobada la serie hasta que termine la regresión de la punta actual.


## Escalado de respuesta por agresiones repetidas (2026-11-20)

- `CreatureAI` admite umbrales y respuesta opcionales para agresión repetida (`umbral_agresion_repetida`, `respuesta_agresion_repetida`).
- La respuesta de escalado sólo se activa cuando la agresión acumulada supera el umbral configurado; la memoria mantiene límites, decaimiento y expiración, por lo que la adaptación no es permanente ni ilimitada.
- Sin esos campos, se conserva exactamente la respuesta de agresión existente. No se modifica la política ecológica ni se introduce aprendizaje de especie.
- `CreatureAITargetPolicy` cubre respuesta inicial y escalado después de agresiones repetidas. La regresión completa y GDScript Quality pasaron para el commit `521b694` (runs `44698006887` y `44698006898`); los cambios posteriores de percepción y escalado están en nueva validación.


## Personalidad individual y ponderación de Utility AI (2026-11-20)

- `CreatureAI` lee `criatura.datos.personalidad` de forma opcional; no requiere una columna nueva ni cambia datos canónicos.
- Rasgos soportados en esta primera capa: `curiosidad`, `preferencia_descanso` y `preferencia_alimentacion`.
- `CreatureUtilityAI.aplicar_preferencia` limita cada rasgo a +/- 50%; un valor ausente o inválido equivale a neutral (0), y las necesidades fisiológicas siguen siendo candidatas ejecutables.
- La curiosidad ajusta moderadamente el umbral de confianza para investigar; la confianza nunca habilita atacar/perseguir.
- Pruebas cubren límites del modificador, umbrales de curiosidad y competencia descanso/alimentación entre individuos con rasgos opuestos.
- Esto es personalidad configurada por individuo, no evolución genética ni aprendizaje permanente. No se generan rasgos al azar ni se persisten cambios automáticamente.
- Validación de los commits de personalidad en curso; la suite anterior pasó hasta el bloque de confianza y memoria. La última modificación de expectativas de test requiere su propio CI.


## Encuentros cercanos y reacción a individuos conocidos (2026-11-20)

- Se corrige el nombre semántico: la memoria registra encuentros cercanos por radio, no afirma visibilidad ni línea de visión. Se conserva `registrar_avistamiento` como alias de compatibilidad.
- La familiaridad puede activar `investigar` sólo si la especie configura `respuesta_familiaridad: "investigar"` y se supera el umbral de Utility AI.
- La curiosidad individual modula ese umbral; la familiaridad no puede ordenar atacar, huir ni perseguir.
- La evaluación de familiaridad se realiza después de las reglas ecológicas explícitas, que conservan prioridad.
- Pruebas cubren investigación optativa y rechazo de respuestas agresivas. Pendiente CI de este cambio y validación visual.


## Reconciliación de hoja de ruta P0/P1/P1-P2 — 2026-11-20

- Revisión alineada con `docs/architecture/ROADMAP.md`; no se marcan fases completas por el mero hecho de que varios contratos pasen.
- CI completo Godot 4.7: **success**, run [44699447898](https://github.com/Franilover/Game/actions/runs/44699447898), commit `49a25d51`; todos los pasos del workflow, incluida importación/compilación, terminaron correctamente.
- P0: quedan verificados los contratos de repositorio de guardado/recuperación, snapshot roundtrip, normalización/restauración vital y ciclo de vida. Siguen abiertos la reanudación integral en escena, migraciones antiguas, interrupción real de filesystem y rutas de autosave/cierre.
- P1 combate: contratos completos de las rutas auditadas pasan; siguen pendientes balance y prueba visual integrada.
- P1 criaturas: percepción, memoria temporal individual, confianza opt-in, Utility AI, personalidad, escalado por agresión, familiaridad y recuperación local de obstáculos pasan CI. Siguen pendientes navegación global, validación visual, simulación fuera de rango y profiling.
- P1 misiones: persistencia de progreso, finalización, entrega idempotente y rollback de recompensas pasan CI. Falta continuidad real de partida después de reclamar y recargar.
- P1/P2 mundo: contratos de persistencia de props/keys, reset/registro de entidades, spawn/resume, viaje/retorno, terreno y kernel procedural pasan CI. Falta prueba de estrés de streaming, sesiones largas y reinos/interiores completos.
- P1/P2 inventario: contratos de recogida, uso, crafting, equipamiento, overflow, hotbar, drops y roundtrip pasan CI. Saves antiguos, durabilidad/transferencia entre manos y verificación visual de scroll siguen abiertos.
- La verificación CI es headless/contractual; no sustituye la comprobación visual en PC/Android ni una sesión real completa.


## Verificación adicional — persistencia y offline — 2026-11-20

- `GameStateRoundtrip`: el snapshot cruza `SaveFileRepository` (escritura JSON real, reapertura y restauración en un servicio nuevo), incluyendo estado/progreso/recompensa reclamada de misiones.
- `WorldSnapshotValidatorContract`: verifica caché offline envuelto, formato legado directo y rechazo de jerarquía inválida.
- Recogida atómica, drop, transacciones de inventario, persistencia de misión y rollback de recompensa siguen cubiertos por contratos.
- CI Godot 4.7 y GDScript Quality aprobados en commit `320c07251f`.
- Límite no cerrado: aplicación completa del snapshot a una escena real, continuidad de gameplay tras reanudar, migración de saves antiguos y arranque/reconexión offline end-to-end.


## Aplicación de snapshot a Player en árbol de escenas — 2026-11-20

- Se añadió `tests/persistence/test_game_state_scene_restore.gd` y su escena `.tscn`.
- El contrato instancia `scenes/characters/player.tscn`, añade `GameStateService` al árbol y aplica el snapshot al Player real.
- Verifica salud, Eterium, stamina, posición, orientación y flags de restauración. La primera ejecución detectó un defecto del harness (el servicio estaba fuera del árbol); se corrigió y la nueva ejecución pasó.
- Añadido al workflow Godot 4.7. Ejecución [44701475641](https://github.com/Franilover/Game/actions/runs/44701475641): job de regresión **success**.
- Alcance parcial: no sustituye la integración con `main.tscn`, ZoneManager, inventario real ni la continuación de una sesión tras reinicio.


## Reanudación integrada de zona, Player e inventario — 2026-11-20

- Nuevo contrato: `tests/persistence/test_main_session_resume.gd` y `test_main_session_resume.tscn`.
- La prueba construye un árbol de runtime con `ZoneManager`, la escena real `reino_torres.tscn`, `Player` y la escena real de inventario. Alimenta un snapshot de prueba sin escribir ni sobrescribir saves del usuario.
- Verifica que ZoneManager reanuda Torres desde `zona_actual_tipo`, y que GameState restaura posición, orientación, salud, Eterium, stamina, objetos y hotbar.
- El paso de integración terminó **success** en el workflow Godot 4.7 [44747758966](https://github.com/Franilover/Game/actions/runs/44747758966), commit `4422b9bd`. La restauración aislada del Player y el roundtrip anterior también pasaron en el mismo job.
- Límite: no instancia todavía `main.tscn`, no cierra/reabre el proceso ni prueba continuidad de una sesión real. No cerrar la persistencia P0 completa por este contrato.


## Integración de reanudación en main.tscn — 2026-11-20

- Se añadió `tests/persistence/test_main_scene_resume.gd`, que instancia la escena principal real y comprueba que Main inicia Torres a partir de `zona_actual_tipo` y que la aplicación automática del snapshot restaura Player e inventario.
- Aserciones: posición, orientación, salud, Eterium, stamina, objetos, hotbar y propiedad de `GameplayInputGate` por `InventoryController`.
- Hallazgo: `Inventory.gd` creaba `GameplayInputGate.new()` y lo entregaba al controlador sin parentarlo. Godot detectaba el Node huérfano al cerrar el test. `InventoryController.configurar_gate()` ahora lo incorpora a su árbol y gestiona el reemplazo del gate anterior.
- El test aísla el catálogo de NPC y resuelve Eterium localmente para no depender de red/credenciales. No materializa NPC, no cubre interiores ni simula el cierre/reapertura de un proceso real.
- Suite completa Godot 4.7: **success**, run [44750243790](https://github.com/Franilover/Game/actions/runs/44750243790), commit `49d52ae3`; GDScript Quality (Advisory): **success**, run [44750243789](https://github.com/Franilover/Game/actions/runs/44750243789).
- Persistencia integral P0 sigue abierta para cierre/reinicio real, migraciones antiguas, interrupciones de filesystem y continuidad de gameplay.


## Reanudación real de main.tscn y limpieza del harness — 2026-11-20

- Se añadió `tests/persistence/test_main_scene_resume.gd` y su escena de prueba. Instancia `scenes/world/main.tscn`, ejecuta el arranque real de Main y espera que ZoneManager cargue Torres y que GameState aplique el snapshot.
- El contrato verifica posición, orientación, salud, Eterium, stamina, inventario, hotbar, propiedad del GameplayInputGate y bandera de restauración vital.
- La primera ejecución imprimió `MainSceneResume: PASS`, pero CI detectó errores de limpieza: un GameplayInputGate dinámico y recursos/nodos huérfanos al salir. Se corrigió la liberación de los gates y se difirió el desmontaje de Main.
- La regresión completa del commit `ccd2ee7773` pasó: [Godot 4.7 CI](https://github.com/Franilover/Game/actions/runs/44750715923). Calidad GDScript asociada: [run 44750715897](https://github.com/Franilover/Game/actions/runs/44750715897).
- Alcance: es una integración de la escena principal con snapshot de prueba en memoria. No equivale todavía a reiniciar dos procesos, leer el save real durante el arranque, ni reanudar interiores y sesión offline de extremo a extremo.


## Migración centralizada de partidas legacy — 2026-11-20

- Se incorporó `_migrar_datos_partida()` en GameState. Valida, copia profundamente, conserva campos desconocidos, normaliza a SAVE_VERSION y completa la semilla/versión de generador cuando faltan.
- `iniciar_partida()` ahora aplica la migración antes de cargar metadata/estado y persiste el documento normalizado. Si no puede escribirlo, informa la condición y abre la copia normalizada en memoria.
- Se añadieron pruebas de v1 sin `version`, conservación de progreso no reconocido, inmutabilidad del original y rechazo de una versión futura.
- CI completa aprobada en [44751938817](https://github.com/Franilover/Game/actions/runs/44751938817); calidad GDScript aprobada en [44751938797](https://github.com/Franilover/Game/actions/runs/44751938797).
- No se atribuyen migraciones a versiones anteriores que no estén respaldadas por contratos o datos históricos conocidos.


## Guardado entre procesos independientes — 2026-11-20

- Se añadió un contrato que ejecuta dos procesos Godot separados: el primero persiste el fixture y termina; el segundo lee el mismo archivo `user://` y valida que su PID sea distinto.
- Se comprueban versión, semilla del mundo, valores vitales, posición, zona, inventario, progreso de misión y recompensa reclamada. El proceso padre verifica códigos de salida y marcadores explícitos; elimina el archivo temporal de contrato.
- El workflow de regresión ejecuta el nuevo contrato. CI Godot 4.7 aprobada: [44752576177](https://github.com/Franilover/Game/actions/runs/44752576177). Calidad GDScript: [44752557244](https://github.com/Franilover/Game/actions/runs/44752557244).
- Límite explícito: el test usa `SaveFileRepository` con payload representativo, no el flujo completo de menú + `GameState.iniciar_partida()` entre procesos. Ese es el siguiente nivel de integración.



## Reinicio completo desde el menú — 2026-11-20

- El nuevo test de dos procesos utiliza el flujo de producto: el primer proceso crea una partida mediante `GameState.crear_partida()`; el segundo instancia el menú real, abre el selector y usa el callback de **Jugar**, que llama a `GameState.iniciar_partida()`.
- Verifica `main.tscn`, Torres, estado vital, stamina, posición/orientación, inventario/hotbar y el estado/progreso/recompensas de `MissionManager`.
- La integración descubrió que la versión JSON podía volver como `float` y el validador solo aceptaba `int`. Corregido para admitir valores numéricos enteros y rechazar fracciones; el contrato de payload cubre ambos casos.
- Las tres pruebas de persistencia (payload, reinicio completo y repositorio entre procesos) pasan. CI Godot 4.7 completa: [44756242924](https://github.com/Franilover/Game/actions/runs/44756242924). Calidad GDScript: [44756242844](https://github.com/Franilover/Game/actions/runs/44756242844).
- Pendiente siguiente: interiores, reanudación de mundo procedural y recuperación offline/reconexión. El test de reinicio usa snapshot controlado y evita depender de servicios remotos.


## Hogar e interior — continuidad del estado — 2026-11-20

- Se conectó HogarZone.restaurar_estado_guardado() al contrato de restauración de GameState. Antes solo existía cargar_estado_guardado(), por lo que la zona no exponía el método que el runtime busca al reanudar.
- Si el snapshot indica que el interior estaba abierto, la reapertura se programa después de cargar los muebles y decoraciones; no depende del call_deferred inicial de _ready, que puede ejecutarse antes de aplicar el snapshot.
- tests/persistence/test_home_interior_persistence.tscn valida estado exterior e interior, cofres y contenido, identidad, muebles y contador de cofres. El contrato pasó en CI Godot 4.7: [44757104913](https://github.com/Franilover/Game/actions/runs/44757104913).
- Se añadió tests/persistence/test_home_process_restart.tscn: el escritor crea un save con jugador dentro del interior abierto, muebles y cofres; termina. El lector es otro proceso, abre el menú real, ejecuta Jugar, carga Main y comprueba zona Hogar, posición (4000, 0), interior visible, muebles, identidad/contenido de cofres y contador.
- La prueba corre offline sin catálogo remoto. CI completa Godot 4.7: [44811784110](https://github.com/Franilover/Game/actions/runs/44811784110); GDScript Quality (Advisory): [44811757973](https://github.com/Franilover/Game/actions/runs/44811757973).
- Cerrado: reinicio real entre procesos mientras el jugador permanece dentro del interior. Siguen pendientes la continuidad procedural y el ciclo offline/reconexión completo.

## Restauración de posición local al volver a Hogar — 2026-11-20

- Hallazgo de integración: _cambiar_zona() guardaba hogar_estado.jugador al abandonar Hogar, pero no aplicaba esas coordenadas al cargar de nuevo la zona. Se añadía la escena y se restauraban muebles/interior, pero la posición local no tenía consumidor explícito.
- Se añadió _restaurar_posicion_jugador_hogar() después de incorporar la escena al árbol. Solo aplica x/y numéricos y finitos; no modifica el jugador si el snapshot es incompleto o inválido.
- El contrato test_zone_manager_home_position.tscn comprueba restauración correcta y rechazo de strings/INF. CI completa Godot 4.7 aprobada: [44811300461](https://github.com/Franilover/Game/actions/runs/44811300461); GDScript Quality (Advisory): [44811288159](https://github.com/Franilover/Game/actions/runs/44811288159).
- El reinicio completo desde el menú y la prueba de muebles/interior también pasan en esa regresión. Aún no está cerrado el reinicio de dos procesos guardando y reabriendo mientras el jugador permanece dentro del interior de Hogar.

## Estado dinámico de entidades en partidas locales — 2026-11-20

- Antes, capturar_estado_persistente_mundo() y restaurar_estado_persistente_mundo() solo estaban conectados a GlobalWorldStore. El guardado local almacenaba semilla/posición/reloj, pero no los deltas de runtime de criaturas y props.
- GameState ahora conserva entidades_mundo_local_por_zona; codifica Vector2/Vector2i para JSON y los reconstruye al leer. Captura en guardado normal y ZoneManager captura justo antes de descargar Mundo Abierto o Expedición.
- Main restaura el estado de la zona local antes de registrar al jugador en WorldStreamer, para que el spawner consulte los deltas al materializar cada chunk. El estado de servidores dedicados sigue en GlobalWorldStore y se evita mezclarlo con clientes globales.
- tests/persistence/test_local_world_entity_state.tscn valida serialización JSON, tipos vectoriales, estado de criatura, tombstone de prop, aislamiento por zona y restauración del manager. CI completa aprobada: [44812559373](https://github.com/Franilover/Game/actions/runs/44812559373); GDScript Quality: [44812537936](https://github.com/Franilover/Game/actions/runs/44812537936).
- Se añadió test_local_world_entity_process_restart.tscn. El proceso escritor crea un save real y serializa el estado local; el lector arranca aparte, valida el archivo, decodifica vectores, comprueba criatura/needs/tombstone de prop y restaura un WorldEntityManager nuevo.
- La prueba de JSON/manager y la de dos procesos pasan en CI completa Godot 4.7: [44813051758](https://github.com/Franilover/Game/actions/runs/44813051758). Calidad GDScript: [44813028917](https://github.com/Franilover/Game/actions/runs/44813028917).
- Pendiente para cerrar continuidad procedural: prueba de gameplay con WorldGenerator/WorldStreamer reales, chunks materializados y criaturas/props modificados reapareciendo tras reinicio. La prueba entre procesos actual no inicia todavía el mundo procedural completo.
- `test_procedural_world_entity_materialization.tscn` usa WorldGenerator, WorldStreamer, terreno y WorldEntitySpawner reales. El spawner crea datos de criatura desde catálogo/ecosistema/semilla del chunk; la prueba modifica posición/velocidad, captura el estado, descarga y rematerializa la misma aparición sin duplicarla ni inyectar un registro de criatura.
- Se añadió comprobación condicional de props naturales. CI informa `WorldEntitySpawner: catálogo de props actualizado → 0 props en 0 biomas`, por lo que no hubo prop natural que comprobar en este snapshot. `WorldPropPersistence: PASS` sí verifica tombstones, recolección y reciclado con su contrato específico; falta catálogo activo para cerrar la ruta natural integrada.
- Regresión completa Godot 4.7 aprobada: [44817299898](https://github.com/Franilover/Game/actions/runs/44817299898). Calidad GDScript: [44817299858](https://github.com/Franilover/Game/actions/runs/44817299858).
- `test_natural_entity_process_restart.tscn` cierra también el cruce de procesos: escritor y lector Godot independientes; generación natural por catálogo/ecosistema/semilla; captura JSON con GameState; reconstrucción del mismo mundo en el lector; restauración del manager antes de materializar mediante el spawner; verificación de runtime key, posición, velocidad y una sola instancia. Sin fixture de criatura. La prueba pasó en [CI 44818267289](https://github.com/Franilover/Game/actions/runs/44818267289) y [CI 44818244594](https://github.com/Franilover/Game/actions/runs/44818244594); calidad GDScript [44818267446](https://github.com/Franilover/Game/actions/runs/44818267446).
- Pendiente: ejecutar la misma ruta desde un cambio causado por gameplay real, disponer de catálogo activo de props naturales y validar arranque/reconexión offline de extremo a extremo.


## Snapshot offline y entrada local a Torres — 2026-11-20

- `tests/world/test_offline_world_snapshot.tscn` carga el snapshot incluido en el build con WorldDataService, valida el contenido con WorldSnapshotValidator y comprueba que no haya cliente Supabase configurado. También verifica biomas, ecosistemas y criaturas y lee una caché temporal con el formato local esperado. La prueba elimina únicamente su archivo temporal.
- `tests/world/test_offline_torres_entry.tscn` instancia ZoneManager sin cliente remoto, ejecuta entrar_reino("torres") y espera la escena local; comprueba el tipo de zona y el nodo LayoutEdificios. No simula una conexión ni altera servicios remotos.
- Ambas pruebas corrieron en CI Godot 4.7 y pasaron: [regresión completa 44819414220](https://github.com/Franilover/Game/actions/runs/44819414220). Calidad GDScript aprobada: [44819414273](https://github.com/Franilover/Game/actions/runs/44819414273).
- Alcance cerrado: lectura/validación del snapshot local y entrada a Torres con ZoneManager sin SupabaseClient.
- Aún pendiente: recorrido completo desde el menú y creación/reanudación de partida sin red, además de reconexión remota durante o después de la sesión. También sigue pendiente persistir cambios de criaturas originados por acciones reales de gameplay y probar props naturales con catálogo activo.

- Se añadió `tests/world/test_offline_menu_start.tscn`: carga el menú real con WorldData local, comprueba que el botón «Aventura» esté habilitado y que abra el selector de partidas. No requiere modificar el snapshot ni la caché del usuario.
- Los contratos de snapshot, entrada a Torres y menú offline pasan en la regresión completa Godot 4.7: [44842636211](https://github.com/Franilover/Game/actions/runs/44842636211). Calidad GDScript: [44842618403](https://github.com/Franilover/Game/actions/runs/44842618403).
- Cerrado: disponibilidad del menú y selector de partidas con el snapshot local, además de la entrada a Torres sin SupabaseClient inyectado.
- Pendiente: crear una partida nueva desde el menú y completar la entrada a Main sin red; probar la reconexión remota posterior.


## Rendimiento del mundo procedural — 2026-11-20

- [x] Se redujo trabajo repetido por frame en `TileMapDual/DisplayLayer`: caminos inversos precomputados y buffers de actualización/vecinos reutilizados.
- [x] Se añadió caché de paletas de iluminación para evitar normalizar colores repetidamente y se eliminó una copia profunda de configuración de solo lectura.
- [x] CreatureMovement dejó de duplicar la configuración IA completa en cada tick; CreatureAI reutiliza el contexto climático durante 0.75 s y evita consultas/diccionarios redundantes por frame.
- [x] La regresión completa Godot 4.7 del commit `b6d9bea1fa10df0ac1e1d54ada08ebbbfb8deb85` terminó **success**: [run 44847837494](https://github.com/Franilover/Game/actions/runs/44847837494). GDScript Quality: [run 44847837495](https://github.com/Franilover/Game/actions/runs/44847837495).
- [~] El spawner sigue teniendo una sección indivisible: `_spawn_chunk_interno()` puede ejecutar hasta 32 intentos de criaturas, crear instancias, luego recorrer Garumis y personajes en la misma llamada. El procesamiento DATA también realiza hasta 32 intentos por slot de criatura/Garumi en una sola llamada; la cola limita chunks por frame, pero no el coste interno de cada chunk.
- [~] Siguiente trabajo: dividir la preparación/materialización de entidades en tareas reanudables con presupuesto por frame, conservando RNG/semillas, runtime keys, restauración de estado y cancelación al descargar chunks. Añadir contratos de determinismo, no duplicación y cancelación antes de cambiar el flujo.
- [ ] No hay todavía benchmark FPS/frametime antes-después ni medición en hardware objetivo. Los cambios anteriores reducen asignaciones y consultas repetidas; no se declara una mejora porcentual de FPS.

## Continuación de auditoría — Inicio offline, Relaciones y Posada (2026-12-13)

### Inicio offline
- StartMenu separa tres estados de acción: reintentar la carga del catálogo, reanudar la creación de personaje pendiente o abrir el selector de partidas.
- Si la creación de personaje se confirma antes de tener el catálogo, se conserva la configuración completa (nombre, semilla y apariencia) mientras se vuelve a solicitar el mundo. Una carga fallida deja el botón utilizable como Reintentar; al recibir el catálogo, la creación pendiente se continúa una sola vez.
- ZoneManager.iniciar() ya no aborta la entrada cuando no se inyecta SupabaseClient. Las escenas locales fijas (en particular Torres) pueden arrancar con sus recursos incluidos.
- Contratos añadidos/actualizados: tests/ui/test_offline_start_flow.tscn y tests/world/test_zone_manager_torres_fallback.tscn; el segundo usa un estado limpio de nueva partida y no configura cliente remoto.

### Relaciones
- SocialRepository ya no repite peticiones REST para reglas y regalos: consume las señales y catálogos centralizados de SupabaseClient. El catálogo actual del cliente tiene prioridad frente a una caché legacy potencialmente antigua.
- Los perfiles y regalos locales se conservan como fallback si el servidor responde con una lista vacía; no se reemplaza una copia utilizable por una respuesta vacía. Snapshot incluido actual: 25 perfiles sociales y 16 preferencias de regalo.
- Relationships reconoce reino_clave = ahiba aunque Ahiba no esté activo ni figure en el catálogo de reinos cargado. Al descubrir a una persona, actualiza retrato/silueta/nombre de las tarjetas existentes sin reconstruir toda la lista ni reiniciar el scroll.
- La UI usa nombres de nodo explícitos para el panel de nombre (NameMargin/CharacterNameLabel), facilitando la actualización fiable y las pruebas de descubrimiento.
- El contrato offline social amplía cobertura: prioridad de catálogo actual sobre caché legacy, conservación de fallback tras respuesta remota vacía, amistad ya guardada sin conexión y roster de Omnisia/Ahiba.

### Posada
- La ampliación ahora actualiza el área visual del interior, el acabado de suelo/pared, el perímetro físico (norte y laterales) y los límites de cámara. Cada nivel suma 80 px de altura hacia el fondo; el borde inferior y la entrada se conservan.
- Al cargar una partida con ampliación guardada, el perímetro/acabado se reconstruyen con el nivel persistido. BuildingInteriorStyle elimina las superficies generadas anteriormente antes de rehacer el acabado, evitando capas viejas de suelo o pared.
- Al rechazar una colocación inválida en el editor, el mueble vuelve a su posición previa y se libera la selección para poder moverlo de nuevo.
- El refresco de límites de cámara tras ampliar no reemplaza el respaldo de límites exteriores capturado al entrar en el interior.
- tests/world/test_posada_layout_contract.tscn cubre geometría de expansión y retorno de mueble; test_posada_kitchen_contract.tscn sigue incluido en la misma regresión.

### Estado de verificación
- Godot 4.7 importa el proyecto y supera la compilación de scripts; Garlia Fast Checks terminó **success** en [run 49163453512](https://github.com/Franilover/Game/actions/runs/49163453512), commit `c84ef8f1b9b8a7a986f9665090e935ac480b67c4`. GDScript Quality terminó **success** en [run 49163453517](https://github.com/Franilover/Game/actions/runs/49163453517).
- Contratos confirmados: `OfflineStartFlow: PASS` (reintento, reanudación pendiente y selector), entrada de nueva partida a Torres sin SupabaseClient, `PosadaLayoutContract: PASS`, `PosadaKitchenContract: PASS`, `OfflineProfessionSocialCatalogs: PASS`, `OmnisiaRosterUIContract: PASS` y `OfflineWorldSnapshot: PASS` (incluye los 25 perfiles sociales actuales).
- El export Linux compiló y arrancó con conexiones salientes bloqueadas en [run 49162950156](https://github.com/Franilover/Game/actions/runs/49162950156).
- No se realizaron escrituras en tablas, funciones, políticas ni datos canónicos de Supabase.
