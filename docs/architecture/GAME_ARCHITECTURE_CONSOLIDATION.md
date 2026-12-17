# Garlia Game — Auditoría y consolidación arquitectónica

> Documento de trabajo vivo. Primera línea base: 2026-12-16.
> Repositorio: `Franilover/Game`
> Rama observada: `work/design-and-architecture`
> Último commit de código probado: `4e2cdfc8f105d7a090edb0520457d37471eecdc0` (delegación de reglas base de mobiliario Posada).
> Alcance: análisis estático de estructura, scripts y documentación. No representa una prueba de ejecución completa del juego.

## 1. Objetivo

Consolidar Garlia alrededor de responsabilidades explícitas, contratos reutilizables y una única autoridad por dato o regla. Evitar que cada pantalla, entidad, reino o mecánica vuelva a implementar comportamientos que ya existen.

La meta es reducir duplicación, dependencias ocultas, divergencias entre sistemas y coste de mantenimiento sin introducir un framework monolítico ni reescribir sistemas que ya funcionan.

## 2. Principios obligatorios

1. **Una responsabilidad, un dueño:** cada estado y operación mutable tiene un sistema responsable.
2. **Reutilizar antes de crear:** buscar implementaciones, escenas, servicios, recursos, señales, vistas y RPC existentes antes de añadir otros.
3. **Una fuente de verdad por dominio:** los consumidores leen o reciben cambios del dueño; no mantienen copias autoritativas paralelas.
4. **Configuración antes que duplicación:** diferencias de especie, pantalla, reino o contexto se expresan mediante datos/perfiles cuando la mecánica es común.
5. **Composición antes que herencia excesiva:** compartir capacidades mediante contratos y componentes pequeños; no crear una clase base que absorba todas las responsabilidades.
6. **Separar comando, ejecución, estado y evento:** los comandos solicitan; el servicio valida/ejecuta; el estado pertenece a su dueño; los eventos anuncian hechos ya ocurridos.
7. **Dependencias explícitas:** inyección o referencias tipadas cuando sea apropiado; señales para acontecimientos desacoplados; evitar autoloads como contenedores universales.
8. **Compatibilidad antes de refactorizar:** localizar consumidores, señales, rutas, formatos de guardado y contratos antes de cambiar o eliminar algo.
9. **No abstraer por anticipación:** una base compartida debe resolver duplicación real y demostrable.
10. **No declarar éxito sin evidencia:** separar análisis estático, pruebas automatizadas, ejecución real y validación visual.
11. **Documentar cada cambio:** ANTES → ESPERADO → CAMBIO → DESPUÉS → COMPARACIÓN → EVIDENCIA → CIERRE.
12. **No confundir canon con runtime:** Supabase mantiene la autoridad de los datos/catálogos canónicos; Godot ejecuta la simulación y administra el estado de partida. GitHub `Game` contiene el código del juego y sus documentos técnicos.

## 3. Línea base observada

La inspección del árbol de la rama registró aproximadamente:

- 2.386 archivos en el árbol Git.
- 482 archivos GDScript en el repositorio.
- 258 scripts GDScript dentro de `scripts/`.
- 54 scripts bajo `scripts/ui/`.
- 144 scripts de prueba bajo `tests/`.

Son conteos del árbol inspeccionado, no métricas de rendimiento ni porcentaje de completitud. Deben recalcularse cuando se haga una nueva auditoría estructural.

### 3.1 Presentación y UI

Piezas existentes identificadas:

- `PixelUITheme`: estilos visuales compartidos, botones, slots, textos, barras y caché.
- `UIBaseSettingsService`: preferencias/modos de experiencia.
- `UIBaseScope`: perfil contextual de visibilidad del HUD.
- `MenuLayout` y `MenuMotion`: utilidades de layout/movimiento documentadas.
- `SharedAssetLibrary`: acceso compartido a recursos.
- `SharedSpriteAnimationController`: temporización común de spritesheets.

La documentación `SHARED_PRESENTATION_SYSTEM.md` ya establece una implementación visual compartida. El hueco arquitectónico por resolver es la uniformidad del comportamiento de ventanas y paneles: ciclo de apertura/cierre, foco, bloqueo de input, submenús, scroll, selección, navegación y restauración del contexto.

**Dirección propuesta:** un UI framework compuesto por contratos/componentes pequeños (ventana, panel, lista de opciones, botón/slot, navegación y input gate), manteniendo `PixelUITheme` como autoridad visual. Las pantallas conservan únicamente contenido y lógica exclusiva. No imponer una clase base enorme ni forzar la misma estructura a todas las pantallas.

### 3.2 Entidades, NPC y criaturas

Piezas existentes identificadas:

- `Entity` y `VitalState`.
- Sistemas de criaturas para movimiento, percepción, selección de objetivos, decisión, Utility AI y memoria de interacción.
- Sistemas NPC para horarios/reglas, navegación, mente/memoria y conversaciones.
- Presentación/animación compartida ya documentada.

**Dirección propuesta:** definir contratos comunes para identidad, ciclo de vida, estado vital, percepción/contexto, memoria, navegación, evaluación/selección de acciones e interacción. NPC y criaturas comparten infraestructura cuando la mecánica sea realmente común, pero conservan perfiles y reglas específicas. No convertir sus IA en un único algoritmo ni duplicar daño, movimiento o interacción.

### 3.3 Inventario, objetos y fabricación

Piezas existentes identificadas:

- `InventoryController`, `InventoryRuntime`, `InventoryState`.
- Componentes de equipo y hotbar.
- Servicios/repositorios de catálogos de objetos y recetas.

**Dirección propuesta:** conservar el runtime como dueño de las mutaciones del inventario. Auditar y, si hay operaciones repetidas, extraer una transacción común para compras, ventas, crafting, consumo y transferencias multi-contenedor. La transacción valida todos los recursos y confirma el cambio de forma consistente. Las definiciones de objetos deben tener una identidad canónica; cada instancia conserva solo los datos variables.

### 3.4 Combate y estadísticas

Piezas existentes identificadas: coordinación de combate, targeting, daño, defensa, ejecución de ataques, proyectiles y feedback.

**Dirección propuesta:** mantener una única frontera de aplicación de daño y una resolución común. Auditar cómo se combinan atributos base, equipo, efectos temporales, habilidades y condiciones. Si existen cálculos repetidos, crear un resolver de estadísticas con modificadores ordenados y trazables, sin mezclar dominios distintos (vida, Eterium, stamina, hambre, amistad, etc.) en un único modelo semántico.

### 3.5 Mundo, interacción y edificios

Piezas existentes identificadas: datos del mundo, generación, streaming, terreno, spawner, factory y manager de entidades; también existe `InteractionSystem`/`WorldInteractable`.

**Dirección propuesta:** consolidar contratos de identidad, configuración, ciclo de vida, persistencia e interacción. La interacción común debe permitir que NPC, criaturas, puertas, cofres, estaciones, edificios, recursos y muebles expongan acciones y condiciones sin recrear detectores/prompts por escena.

Posada y Torres deberían reutilizar servicios de edificios, interiores, mobiliario, economía y persistencia cuando las reglas coincidan. Los permisos, catálogos y particularidades de cada lugar se configuran por contexto.

### 3.6 Estado y persistencia

Piezas existentes identificadas: `GameState`, estados de jugador/mundo/descubrimientos y repositorio de guardado.

**Dirección propuesta:** GameState coordina captura/restauración, pero no debe ser autoridad duplicada de inventario, relaciones, misiones, edificios, economía o criaturas. Cada dominio mantiene su propio estado; los snapshots agregan/restauran esos estados mediante contratos explícitos.

### 3.7 Comunicación entre sistemas

Se observan señales, servicios, referencias directas, grupos y búsquedas globales.

**Dirección propuesta:** documentar cuándo usar:
- llamada directa/dependencia inyectada para operaciones que necesitan respuesta inmediata;
- comando para solicitar una operación;
- servicio de dominio para validar y ejecutar;
- señal/evento para comunicar un hecho consumado;
- estado/repositorio para consultar la fuente autorizada.

No reemplazar todas las llamadas por un bus global. Evitar ciclos de dependencias y múltiples mecanismos para el mismo contrato.

## 4. Riesgos y archivos grandes a auditar

En la inspección inicial aparecieron archivos de gran tamaño, entre ellos:

- `scripts/world/npc/npc_schedule_system.gd` (~205 KB).
- `scripts/world/npc/npc_conversation_system.gd` (~171 KB).
- `scripts/ui/building_service_ui.gd` (~132 KB).
- `scripts/ui/admin_inventory.gd` (~125 KB).
- `scripts/world/main.gd` (~115 KB).
- `scripts/gameplay/dialogue/dialogue_system.gd` (~113 KB).
- `scripts/core/game_state.gd` (~106 KB).
- `scripts/creatures/creature_ai.gd` (~104 KB).

El tamaño no demuestra por sí solo que un archivo esté mal diseñado. Cada uno debe analizarse por responsabilidades, consumidores, duplicación, estado que posee, dependencias y pruebas antes de dividirlo.

## 5. Mapa de fuentes de verdad

| Dominio | Autoridad propuesta/actual a respetar | Consumidores |
|---|---|---|
| Canon de mundo, especies, criaturas, items y reglas de catálogo | Supabase | Repositories/adapters Godot |
| Estado de partida y simulación activa | Runtime del dominio en Godot | Gameplay y UI |
| Inventario mutable de la partida | InventoryRuntime | UI, crafting, comercio, equipo |
| Daño y resolución de combate | Sistema de combate / frontera Entity | Jugador, NPC, criaturas, proyectiles |
| Apariencia y estilo UI | PixelUITheme y presentación compartida | Todas las pantallas |
| Estado visual de una pantalla | UI correspondiente, derivado del estado de dominio | Controles de esa pantalla |
| Guardado/carga | SaveFileRepository + contratos de estado | GameState/coordinador |
| Código ejecutable | Repositorio GitHub `Franilover/Game` | Build Godot |
| Decisiones y trazabilidad de arquitectura | Este documento + registro Supabase de Game | Próximos trabajos |

Esta tabla es un mapa de autoridad, no una declaración de que todos los dominios ya estén perfectamente conectados. Cada fila debe verificarse durante su fase de consolidación.

## 6. Arquitecturas objetivo (propuestas, no implementadas)

### UIFramework
- UIWindow/WindowController: ciclo de vida, foco, input gate y navegación.
- Panel/Section: estructura y distribución reutilizable.
- OptionList: selección, scroll de contenido y acciones.
- Button/Slot: estados e interacción comunes.
- PixelUITheme: apariencia compartida.
- Pantallas: contenido y reglas exclusivas.

### EntityFramework
- Identidad y configuración.
- Ciclo de vida.
- Estado vital y estadísticas.
- Contrato de interacción.
- Presentación/animación.
- Capacidades opcionales por composición.

### BehaviorFramework
- Contexto/percepción.
- Necesidades/motivaciones.
- Memoria.
- Evaluación y selección de acciones.
- Navegación.
- Ejecución de acciones.
- Perfiles NPC y criatura separados.

### TransactionService
- Validación previa.
- Preparación de cambios.
- Confirmación consistente.
- Resultado explícito.
- Eventos posteriores a la confirmación.

### Domain Events
- Eventos tipados por dominio.
- Emisión después de cambios confirmados.
- Suscriptores desacoplados.
- Sin sustituir llamadas directas simples.

## 7. Orden de consolidación

1. **UIFramework:** unificar ciclo de vida y comportamiento común de ventanas/paneles sin alterar el diseño aprobado.
2. **EntityFramework:** revisar Entity/VitalState y contratos compartidos de entidades.
3. **BehaviorFramework:** reutilizar navegación, memoria, percepción y acciones entre NPC/criaturas.
4. **TransactionService:** unificar operaciones multi-recurso de inventario, crafting y comercio.
5. **Domain Events:** normalizar comunicación entre dominios.
6. **Monolitos:** reducir coordinadores grandes después de definir sus contratos.
7. **Torres y Posada:** aplicar los servicios compartidos a habitantes, edificios, economía, interiores y muebles.
8. **Integridad:** revisar referencias, dependencias circulares, código muerto, rendimiento y regresiones.

Cada fase se implementa de forma incremental. No iniciar una reescritura global ni abrir ramas adicionales. Mantener el flujo de trabajo en la rama acordada del repositorio.

## 8. Protocolo de cada intervención

Antes:
- Consultar el prompt Game en Supabase.
- Leer el documento maestro y los últimos registros de cambios.
- Buscar evidencia reutilizable del alcance.
- Identificar fuente de verdad, consumidores y pruebas existentes.
- Definir el alcance mínimo.

Durante:
- Reutilizar componentes/servicios existentes.
- No duplicar reglas ni datos.
- Mantener compatibilidad o definir migración.
- Separar cambios de canon Supabase, runtime Godot y presentación.
- No ampliar el alcance sin evidencia.

Después:
- Ejecutar pruebas aplicables y, cuando sea posible, prueba de runtime.
- Comparar estado esperado con resultado real.
- Actualizar documentación técnica y reglas afectadas.
- Registrar archivos, sistemas, tablas, migraciones, pruebas, commit y pendientes.
- Invalidar únicamente evidencia afectada por los cambios.

## 9. Límites de esta primera auditoría

- Es una auditoría estática del árbol y documentación del repositorio.
- No se ejecutó Godot ni se verificaron todas las escenas visualmente.
- No se ejecutaron las 144 pruebas desde este análisis.
- No se inspeccionó todavía el grafo completo de llamadas/consumidores de cada sistema.
- No se comprobó el estado actual de todas las tablas canónicas de Supabase usadas por el juego.
- Las cifras de archivos y tamaños son una línea base aproximada asociada al commit indicado.
- Las arquitecturas de las secciones 6 y 7 son propuestas; no deben presentarse como implementadas hasta que exista código y pruebas.

## 10. Criterio de cierre

Una consolidación se considera cerrada solo cuando:
- existe un dueño único y documentado para la responsabilidad;
- los consumidores utilizan el contrato compartido;
- no quedan implementaciones paralelas activas sin justificación;
- el comportamiento anterior válido se conserva o la diferencia se aprueba explícitamente;
- las pruebas relevantes pasan;
- documentación, registro de cambios y evidencia quedan sincronizados.


## 11. UIFramework — auditoría de dependencias (2026-12-17)

### Alcance inspeccionado

- Revisión estática de los 54 scripts presentes en `scripts/ui/` de la rama.
- Lectura de `PixelUITheme`, `UIBaseSettingsService`, `UIBaseScope`, `MenuLayout`, `MenuMotion`, documentación de bases UI y pruebas relacionadas.
- Consumidores revisados: menús principales, pausa, muerte, reino, configuración, inventario, comercio, investigación, servicios de edificios y HUD.
- No equivale a una búsqueda exhaustiva de referencias fuera de `scripts/ui/` ni a validación visual del juego.

### Mapa de responsabilidades observado

| Componente | Estado | Responsabilidad comprobada |
|---|---|---|
| `PixelUITheme` | EXISTENTE | Apariencia global, texturas, estilos, tipografía, estados de botones, cierre visual, refresco de tema y animación breve de interacción. |
| `MenuLayout` | EXISTENTE | Ajuste de paneles al viewport, selectores de dos paneles, botones de sprite y configuración de scroll. |
| `MenuMotion` | EXISTENTE / 7 consumidores UI localizados | Transiciones de apertura/cierre y animación de reposo. Se usa desde Dones, menú radial de Eterium, inventario, pausa, reino, configuración y servicios de edificios. |
| `UIBaseSettingsService` | EXISTENTE | Persistencia local de preferencias UI, selección de experiencia Original/Terror, permisos Admin y resolución contextual del HUD. |
| `UIBaseScope` | EXISTENTE / RIESGO DE COMPOSICIÓN | Aplica perfiles locales al HUD según visibilidad de la zona y los restaura al salir. |

### Consumidores localizados

`MenuLayout.vigilar_panel_centrado` se usa desde pausa, inicio, configuración, inventario, comercio, muerte, reino, investigación y servicios de edificios. `PixelUITheme` también detecta automáticamente paneles centrados y registra el mismo helper.

**Mapa actualizado de MenuLayout (54 scripts UI revisados):** `vigilar_panel_centrado` se consume desde 9 scripts (`shop_ui`, `inventory`, `death_menu`, `pause_menu` —dos paneles—, `realm_menu`, `settings_panel`, `start_menu`, `research_lab` y `building_service_ui`). `crear_selector_dos_paneles` tiene un consumidor en `building_service_ui.gd`; `crear_boton_sprite` tiene tres llamadas y `agregar_cantidad` una llamada en ese mismo archivo. `aplicar_scroll` no tiene consumidores localizados dentro de `scripts/ui/`; no declararlo código muerto sin revisar referencias fuera de esa carpeta. **Corrección de auditoría:** la primera búsqueda de `MenuMotion` fue sensible a mayúsculas y buscó `MenuMotion` en lugar de la constante `MENU_MOTION`; la inspección directa confirma siete consumidores: `dones_selector.gd`, `eterium_radial_menu.gd`, `inventory.gd`, `pause_menu.gd`, `realm_menu.gd`, `settings_panel.gd` y `building_service_ui.gd`.

### Hallazgo corregido

**Problema:** `PixelUITheme` podía registrar primero un panel con el margen predeterminado de `MenuLayout`. Una llamada posterior del menú con margen propio reutilizaba el callback anterior, por lo que el margen explícito no sustituía el valor inicial.

**Cambio:** `MenuLayout.vigilar_panel_centrado` ahora detecta cambios de margen, desconecta el callback previo de las señales del viewport/panel y registra el callback con el nuevo margen.

**Regresión:** `tests/ui/test_menu_layout_viewport.gd` comprueba el cambio de margen general de 14 px a un margen explícito de 40 px y la restauración a 14 px. Se mejoró para invocar primero `PixelUITheme.apply(panel)` y verificar que el tema registró el margen general antes de que el menú lo sustituya; así reproduce el flujo real que causaba el problema.

**Commits:** `0a8e4764785c27c77f36b84a3f12280c996f826a` (código), `690943ce4bb307df093db5b69d40e66c6b0dc530` (prueba inicial), `c5564afec6fa27ef5ca1bbb595c9c08ad477b52b` (workflow) y `490eee38c822907474709cd775667a915fa042f6` (test de integración reforzado).

**Verificación:** la ejecución `49948833674` aprobó el test inicial y `49951257054` aprobó la versión reforzada que ejecuta `PixelUITheme.apply` directamente. Ambas finalizaron `success`; importación, compilación y smoke tests afectados pasaron.

### Riesgos que requieren un bloque propio

1. **Perfiles locales del HUD:** RESUELTO en la sección 12. Registro por identidad y composición determinista con false prevalente; prueba automatizada aprobada.
2. **Sondeo por frame de scopes:** RESUELTO en la sección 12. `UIBaseScope` reacciona a señales de visibilidad y altas del árbol.
3. **Responsabilidades mezcladas en `PixelUITheme`:** sigue siendo PARCIAL. Mantiene la autoridad visual y animación de interacción; además detecta paneles centrados y delega el ajuste a `MenuLayout`. La prueba de integración reforzada verifica el contrato de margen. Evaluar una separación solo si reduce acoplamiento sin obligar a migrar todos los consumidores a la vez.
4. **Responsabilidades mezcladas en `UIBaseSettingsService`:** preferencias visuales y modo de experiencia Terror comparten servicio/configuración. Revisar el límite entre preferencia de presentación y regla de experiencia antes de mover código.
5. **`MenuMotion`:** EXISTENTE con siete consumidores localizados dentro de `scripts/ui/`; no tratarlo como código muerto. Su responsabilidad es presentación/transiciones, no propiedad del estado modal.

### Siguiente bloque recomendado

Revisar el ciclo de vida de ventanas persistentes y transitorias: foco, apertura/cierre, visibilidad, grupo modal, pausa, animación de salida y limpieza. Reutilizar `MenuMotion` y `GameplayInputRouter` donde correspondan; no crear una clase base universal mientras los consumidores tengan responsabilidades diferentes.


## 12. UIBaseScope — perfiles locales compuestos (2026-12-17)

### Hallazgo

El HUD mantenía un único `_perfil_local_ui`. Cada `UIBaseScope` sobrescribía ese diccionario al activarse y lo limpiaba al desactivarse. Con dos zonas activas, la salida de una podía borrar restricciones que todavía pertenecían a la otra.

El componente también evaluaba la visibilidad de su jerarquía en cada `_process`, aunque la condición relevante cambia mediante eventos de visibilidad/árbol.

### Contrato aplicado

- Cada scope registra su perfil en el HUD con su propio `get_instance_id()`.
- El HUD mantiene un registro por scope; quitar un scope elimina exclusivamente su entrada.
- La composición de restricciones booleanas de visibilidad usa AND: `false` prevalece mientras al menos un scope activo solicite ocultar ese indicador.
- Se conservaron `establecer_perfil_local(perfil)` y `restablecer_perfil_local()` como adaptadores de compatibilidad para consumidores antiguos.
- Un HUD añadido después de la activación de un scope recibe los perfiles activos mediante `SceneTree.node_added`.
- `UIBaseScope` dejó de sondear por frame. Se suscribe a `visibility_changed` de sus ancestros CanvasItem y se reconecta ante cambios de padre; al salir del árbol elimina su propio registro.

### Archivos

- `scripts/ui/base/ui_base_scope.gd`
- `scripts/ui/hud/hud.gd`
- `tests/ui/test_ui_base_scope_composition.gd`
- `tests/ui/test_ui_base_scope_composition.tscn`
- `.github/workflows/garlia-fast-checks.yml`

### Regresión

La prueba nueva valida:
1. Composición de dos perfiles reales en el HUD.
2. Retirar uno sin borrar los indicadores que el otro mantiene ocultos.
3. Activar/desactivar dos zonas por cambios de visibilidad.
4. Registrar perfiles en un HUD agregado después.
5. Limpiar los perfiles al salir una zona del árbol.

La escena se agregó a ambas listas de pruebas UI del workflow. **Verificación aprobada:** `Garlia Fast Checks` terminó `success` en los commits `5825c495f6f631417109b6f9ec91fd716afeb4cb` y `fa3dadb68475a59cbf1422b3fc8cb3d6ca47f9b8`; la segunda ejecución incluye también la comprobación de los adaptadores legacy. Importación, compilación y smoke tests afectados pasaron. La validación visual manual queda pendiente; tampoco se afirma que todas las escenas del juego instancien actualmente este componente.

### Siguiente

Tras aprobar la prueba, revisar el contrato de ciclo de vida de ventanas/paneles: propietario del estado abierto, foco, bloqueo de input, cierre, scroll y selección. No extraer una clase base común hasta identificar qué comportamientos comparten realmente los consumidores.


## 13. Bloqueo modal — reutilizar GameplayInputRouter (2026-12-17)

### Autoridad existente

`GameplayInputRouter.esta_entrada_bloqueada` ya trata `modal_ui` como bloqueo global de acciones primarias/secundarias. `GameplayInputGate` es el adaptador que consulta el router y `Player._esta_bloqueado_por_interfaz()` lo utiliza dentro de `_physics_process` para detener el movimiento y poner la velocidad a cero mientras exista una interfaz modal.

### Duplicación corregida

`GarliaShopUI` y `BuildingServiceUI` añadían `modal_ui`, pero además capturaban el estado previo de `set_physics_process`, `set_process_input` y `set_process_unhandled_input`, los desactivaban y luego los restauraban al cerrar.

Ese segundo bloqueo era redundante con la autoridad existente y podía reactivar el procesamiento del jugador cuando otra ventana modal todavía estaba abierta. También duplicaba estado que pertenece al jugador/router.

### Cambio

- Tienda y servicios de edificios conservan `add_to_group("modal_ui")` / `remove_from_group("modal_ui")`.
- Se retiraron las escrituras directas a los procesos del jugador, las variables que guardaban esos valores y la función auxiliar exclusiva de la tienda.
- El jugador sigue bloqueando su locomoción mediante `GameplayInputGate` y `GameplayInputRouter`.
- No se creó otro gestor ni un nuevo autoload.

### Archivos

- `scripts/ui/commerce/shop_ui.gd`
- `scripts/ui/services/building_service_ui.gd`
- `tests/ui/test_modal_input_contract.gd`
- `tests/ui/test_modal_input_contract.tscn`
- `.github/workflows/garlia-fast-checks.yml`

### Verificación

La nueva prueba comprueba el ciclo modal del router/gate y valida que tienda/edificios conserven su registro modal sin modificar directamente los procesos del jugador. Está incluida en ambas listas UI del workflow. **Verificación aprobada:** Garlia Fast Checks terminó `success` en la ejecución `49950579100` (commit `b94ecd16c191cdd1992366e48a846473da37d064`); importación, compilación y smoke tests afectados finalizaron correctamente. GDScript Quality también terminó `success` en la ejecución `49950569325`. La validación visual manual sigue pendiente.


**Commits del bloque modal:** Tienda `bee0738f7819fbe3ef35d68d685f9fe0bbb6412d`; BuildingServiceUI `e9f5d1360aefd60e2461e20883ef6154276255fd`; test `eb3748ebb8eeb399c154193a03f0420505d7dd33`; escena `82c28bd658dcb48f81569ff44b3740376a3c0c38`; workflow `b94ecd16c191cdd1992366e48a846473da37d064`.

## 14. Modalidad durante animaciones de cierre (2026-12-17)

### Problema reproducible por contrato

`MenuMotion.ocultar` conserva el panel visible durante `DURACION_SALIDA` y ejecuta su callback al finalizar. Algunos consumidores retiraban antes el bloqueo modal o el estado de apertura:
- `DonesSelectorView` y `RealmMenu` quitaban `modal_ui` antes del callback.
- `BuildingServiceUI` quitaba `modal_ui` antes de ejecutar el fade y liberar la escena.
- `Inventory` ponía `_abierto=false` inmediatamente, mientras `MenuMotion` todavía mantenía visible la ventana; `GameplayInputRouter` dejaba de considerarlo abierto.
- `PauseMenu` despausaba el árbol al iniciar el fade, dejando que el gameplay recibiera entrada detrás del panel todavía visible.

### Cambio

- Dones, Realm y BuildingServiceUI conservan `modal_ui` hasta su callback final.
- Inventario usa `_cerrando`; `esta_abierto()` devuelve verdadero durante la salida y se libera al finalizar el tween. Reabrir cancela el cierre pendiente.
- PauseMenu mantiene `SceneTree.paused` hasta el callback de cierre; se evita abrir Configuración desde un panel que ya está cerrándose.
- Las ventanas inmediatas sin transición (por ejemplo, tienda) conservan su cierre directo; no se fuerza una animación común donde no existe.

### Archivos

- `scripts/ui/dones/dones_selector.gd`
- `scripts/ui/menus/realm_menu.gd`
- `scripts/ui/services/building_service_ui.gd`
- `scripts/ui/inventory/inventory.gd`
- `scripts/ui/menus/pause_menu.gd`
- `tests/ui/test_modal_input_contract.gd`

### Verificación

El test de contrato se amplió para comprobar que cada consumidor conserva su estado modal/pausa hasta el callback final. La primera ejecución `49951689252` detectó una indentación incorrecta en la rama de respaldo de `BuildingServiceUI`; se corrigió en `79c6be59f27a22f6d605faf73091d4e4eec0a9ed`. **Verificación aprobada:** Garlia Fast Checks `49952100883` y GDScript Quality `49952100851` terminaron `success`. El log confirma `ModalInputContract: PASS` y `BuildingServiceCatalogResolution: PASS`, además de las demás pruebas UI ejecutadas.


**Commits del bloque de cierre modal:** DonesSelector `53efad7dacebaf2f3c0700491339e0cba36a26da`; RealmMenu `ec4e417e80c3292d540f16c41fc79445a74b58d1`; BuildingServiceUI `ad3f552b7c149dd4d6aba511c90c14dc38080858` y corrección de indentación `79c6be59f27a22f6d605faf73091d4e4eec0a9ed`; Inventory `1e9219e4af031221ffd852dd14adc5a2f50c3b73`; PauseMenu `77a1dc01bf9802eb6d409002adafee82c6a256d9`; test final `28828b1a6d3f530c2b1848b84e3d253eedeecbcc`.


## 15. Ciclo de vida y referencias liberadas — UI y gameplay (2026-12-17)

### Hallazgos

La revisión incremental encontró referencias y callbacks que podían sobrevivir al nodo que los originó:

- MenuMotion.ocultar ocultaba la raíz si el panel ya no existía, pero omitía el callback final. Los consumidores podían quedar sin completar su limpieza.
- MenuLayout.vigilar_panel_centrado conectaba callbacks a Viewport.size_changed y Control.resized. Al retirar una ventana del árbol, el callback del viewport seguía registrado; al reinsertarla, necesitaba volver a enlazarse.
- GameplayInputRouter conservaba referencias a sistemas e interfaces y algunos caminos consultaban métodos sin comprobar que el objeto siguiera vivo.
- HUD repetía búsquedas del inventario activo y algunos caminos comprobaban referencias de panel/inventario solo contra null.
- InteractionSystem mantenía dependencias de Player, inventario, WorldItems y GameplayInputGate entre transiciones de zona.
- CombatSystem podía recibir una configuración inválida antes de acceder a Player.input_gate; los accesos de inventario y dirección también necesitaban tolerar dependencias liberadas.

### Cambios aplicados

**UI y geometría**
- MenuMotion.ocultar ejecuta el callback final aunque el panel ya sea inválido; todavía oculta la raíz cuando esta existe.
- MenuLayout registra la limpieza en tree_exiting, desconecta las señales del viewport y del panel, conserva el margen elegido y vuelve a registrar el callback en tree_entered.
- Se mantiene la autoridad visual en PixelUITheme; no se fragmentó su fachada ni se creó otra clase base.

**Entrada y HUD**
- GameplayInputRouter valida las referencias a interacción, combate, inventario, consola Admin, diálogo, HUD y consola de depuración antes de consultarlas.
- HUD centraliza la búsqueda dinámica del inventario en _obtener_inventario_activo(); descarta referencias inválidas y nodos pendientes de eliminación.
- El HUD valida los paneles de descubrimiento/ubicación y el inventario asociado antes de consultar su estado.

**Interacción y combate**
- InteractionSystem.configurar y configurar_conversaciones normalizan las dependencias recibidas. Si el jugador deja de existir, limpia el objetivo y detiene el procesamiento; si la puerta de entrada no existe, mantiene la interacción bloqueada.
- CombatSystem.configurar rechaza un Player inválido antes de leer input_gate y sanea dependencias opcionales. Los métodos de inventario y dirección toleran referencias ya liberadas.
- CombatTargeting.es_atacante_valido y es_objetivo_valido reciben Variant, comprueban la validez y el tipo antes de convertir a Entity. Esto evita que el runtime intente convertir un objeto previamente destruido al tipo Node/Entity antes de entrar en el validador.

### Archivos principales

- scripts/ui/menu_motion.gd
- scripts/ui/menu_layout.gd
- scripts/core/gameplay_input_router.gd
- scripts/ui/hud/hud.gd
- scripts/gameplay/interaction/interaction_system.gd
- scripts/gameplay/combat/combat_system.gd
- scripts/gameplay/combat/combat_targeting.gd
- tests/ui/test_modal_input_contract.gd
- tests/ui/test_menu_layout_viewport.gd
- tests/combat/test_combat_temporal_contract.gd

### Regresiones y verificación

- ModalInputContract: cobertura de referencias liberadas en router, HUD e InteractionSystem, cierre con panel inexistente y conservación del bloqueo modal.
- MenuLayoutViewportContract: retirada del panel, desconexión de Viewport.size_changed, reentrada y limpieza al liberar el panel.
- CombatTemporalContract: inventario liberado, jugador liberado, configuración inválida y rechazo directo de referencias destruidas desde CombatTargeting.

**Verificación aprobada por áreas:**
- Garlia Fast Checks 49961760344: importación, compilación y contratos UI; incluye MenuLayoutViewportContract: PASS.
- Garlia Fast Checks 49962492152: contratos HUD/UI; incluye ModalInputContract: PASS, UIBaseScopeCompositionContract: PASS y BuildingServiceCatalogResolution: PASS.
- Garlia Fast Checks 49963110328: importación, compilación y CombatTemporalContract: PASS.
- GDScript Quality terminó success en 49962492209 y 49963110346.

Una ejecución anterior (49962915115) detectó una referencia destruida que llegaba a un parámetro tipado antes del validador; se corrigió ampliando la frontera de validación a Variant y añadiendo una prueba directa. No se oculta ni se ignora el error original.

**Límites:** no se hizo inspección visual manual ni una sesión de juego completa interactiva. La verificación es de importación, compilación y escenas de prueba automatizadas en Godot 4.7.


## 16. Estado actual y sincronización con Supabase (2026-12-17)

### Comparación con la línea base

La sección 3 conserva una línea base histórica y estática: aproximadamente 2.386 archivos Git, 482 GDScript en el repositorio, 258 bajo scripts/, 54 scripts UI y 144 scripts de pruebas. Aquella auditoría no ejecutó Godot ni pruebas de runtime. Esos conteos no deben presentarse como un recuento actualizado.

Desde esa línea base se han consolidado y verificado varios contratos:
- UIBaseScope compone perfiles por identidad de scope y deja de sondear visibilidad por frame.
- GameplayInputRouter / GameplayInputGate son la autoridad de bloqueo modal; Tienda y BuildingServiceUI ya no desactivan/restauran procesos del jugador.
- DonesSelector, RealmMenu, BuildingServiceUI, Inventory y PauseMenu mantienen el bloqueo modal o la pausa hasta el cierre visual real.
- PixelUITheme conserva la autoridad visual. MenuLayout centraliza el encuadre responsive y desconecta/reconecta los callbacks de viewport al retirar/reinsertar paneles.
- GameplayInputRouter y HUD validan referencias; el HUD centraliza la búsqueda del inventario activo.
- InteractionSystem sanea dependencias de escena y limpia objetivos al perder al jugador.
- CombatSystem rechaza configuraciones inválidas y CombatTargeting valida referencias Variant antes de convertirlas a Entity.

### Estado por arquitectura

| Dominio | Estado actual |
|---|---|
| UI base | Parcial implementado y probado: tema visual, movimiento, layout, scopes y bloqueo modal. No existe todavía un framework universal completo de ventanas. |
| Input | Autoridad compartida existente: GameplayInputRouter + GameplayInputGate + modal_ui. |
| Interacción | Sistema existente; ciclo de vida de dependencias reforzado. |
| Combate | Sistemas existentes; targeting, daño y actores mantienen sus dominios; referencia destruida cubierta por regresión. |
| Entidades | Entity/VitalState y perfiles especializados existen. EntityFramework sigue siendo propuesta de consolidación, no un sistema completo. |
| Comportamiento | NPC y criaturas conservan sistemas diferenciados. BehaviorFramework común sigue siendo propuesta. |
| Inventario/transacciones | InventoryController/InventoryRuntime siguen siendo autoridad de mutación. TransactionService multi-recurso sigue pendiente de evaluación. |
| Posada/Torres | Reutilización de edificios e interiores sigue pendiente; aún no se declara un BuildingFramework compartido implementado. |
| Persistencia | GameState coordina snapshots; SaveFileRepository conserva su responsabilidad de archivos. |

### Evidencia de ejecución

- Garlia Fast Checks 49961760344: ciclo de vida de MenuLayout, incluido MenuLayoutViewportContract.
- Garlia Fast Checks 49962492152: ModalInputContract, UIBaseScopeCompositionContract, BuildingServiceCatalogResolution y demás smoke tests UI.
- Garlia Fast Checks 49963110328: CombatTemporalContract.
- GDScript Quality 49962492209 y 49963110346: success.
- Garlia Offline Linux Export 49961759398: export y arranque con red saliente bloqueada, success.

Estas son pruebas automatizadas/importación/compilación y export; no equivalen a inspección visual manual ni a una partida completa probada manualmente.

### Mapa documental y fuentes Supabase

- canon_sistema_ia, clave game: reglas operativas del equipo y orden de fuentes.
- canon_sistema_ia_prompts, clave prompt_inicio_equipo_game: puerta de entrada del equipo; debe permanecer activa y marcada como prompt de inicio.
- canon_sistema_ia_requisitos: siete requisitos activos específicos de Game.
- sistema_arquitectura, id game_architecture_master: contrato maestro y copia sincronizada de este documento.
- registro_cambios_sistema, equipo game: trazabilidad de cada intervención.
- auditoria_tecnica_ejecuciones: evidencia verificable por alcance.
- documentacion_sistema: catálogo documental general/científico; no tiene entradas clasificadas como Game en esta revisión y no es la fuente del contrato técnico de Game. No duplicar aquí el documento maestro.

Las vistas v_prompt_inicio_equipo_game, v_prompts_game, v_game_arquitectura_actual y v_game_cambios_recientes exponen el contenido de esas fuentes; verificar que las vistas devuelvan filas tras cada actualización.

### Pendiente transversal de seguridad

La alerta histórica de 27 tablas quedó superada por la migración `20261217120000_secure_public_authoring_tables_admin_rls_v1` (sección 17): la consulta posterior verifica 28/28 tablas con RLS, 28 políticas administrativas, cero privilegios directos para `anon` y cero `TRUNCATE` para `authenticated`. El detalle de tablas, roles, pruebas y RPC protegidos se mantiene en la sección 17. La seguridad global de Supabase todavía no está cerrada: permanecen vistas `SECURITY DEFINER`, RPC y funciones con privilegios amplios, search_path mutable y otras alertas que requieren auditorías específicas.

### Límites y siguiente orden

- No declarar UIFramework, EntityFramework, BehaviorFramework, TransactionService ni BuildingFramework como completos.
- No borrar APIs legacy ni reducir coordinadores grandes sin revisar consumidores estáticos/dinámicos.
- La validación visual manual y una partida completa siguen pendientes.
- Próximos bloques: revisar vistas SECURITY DEFINER y RPC expuestos por alcance; continuar la consolidación Posada/Torres sobre servicios compartidos reales, sin imponer abstracciones donde sus reglas difieran.


## 17. RLS administrativo y cierre de RPC de escritura (2026-12-17)

### Estado anterior y alcance

La consulta directa del catálogo PostgreSQL encontró 28 tablas públicas sin RLS, sin políticas y con privilegios completos concedidos a `anon` y `authenticated`. Esto incluía `TRUNCATE`, que RLS no controla. Varias tablas contienen borradores, notas internas, asignaciones y estructura narrativa; por eso no se les asignó lectura pública uniforme.

### Cambio aplicado

Migración versionada en el repositorio:

`supabase/migrations/20261217120000_secure_public_authoring_tables_admin_rls_v1.sql`

Tablas protegidas (28):
- Energía y runas: `energia_verbos_v2`, `figuras_runicas_v1`, `formas_energia_v2`, `ramas_triple_v2`, `tipos_runas`.
- Garumi: `garumi_arquetipo_tendencias`, `garumi_arquetipos_combate`, `garumi_dones_habilidades_asignaciones`, `garumi_dones_habilidades_catalogo`, `garumi_elemento_ventaja_reglas`, `garumi_elemento_ventajas_innatas`, `garumi_estadisticas_combate`, `garumi_estados_combate`, `garumi_evolucion_acceso`, `garumi_habilidades_por_elemento`.
- Geografía: `geografia_geometria_entidades_v1`, `geografia_geometria_vertices_v1`, `geografia_geometrias_v1`, `geografia_mundos_v1`.
- IUM y partículas: `iums_anim_config`, `iums_combinaciones_emergentes`, `reacciones_visuales_particulas`.
- Trama: `trama_capitulos`, `trama_eventos`, `trama_personajes`, `trama_relaciones`, `tramas`, `tramas_tipos`.

Cada tabla tiene RLS habilitado y una política única de administración para `authenticated`, con `USING` y `WITH CHECK` mediante `public.es_admin_v1()`. Esa función confirma `perfiles.rol = 'admin'` para `auth.uid()`. Se revocaron todos los privilegios directos de `anon`; `authenticated` conserva SELECT/INSERT/UPDATE/DELETE, sujetos a la política. También se retiraron `TRUNCATE`, `REFERENCES`, `TRIGGER` y `MAINTAIN` de `authenticated`. El rol `service_role` conserva su vía de servicio.

### RPC de capítulos

`abrir_hueco_en_parte(uuid, integer)` y `renumerar_capitulos_parte(uuid)` eran funciones `SECURITY DEFINER` que modificaban capítulos y podían ejecutarse mediante `PUBLIC`/anon sin una comprobación administrativa. Ahora:
- Ambas comprueban `public.es_admin_v1()` en el cuerpo.
- Tienen `search_path` fijado y referencias de tabla cualificadas.
- `EXECUTE` fue revocado de `PUBLIC` y `anon`, y concedido explícitamente a `authenticated` y `service_role`.

### Verificación posterior

- 28/28 tablas con RLS.
- 28/28 políticas administrativas.
- 0/28 tablas con privilegios directos para `anon`.
- 0/28 tablas con `TRUNCATE` para `authenticated`.
- Prueba de política con JWT simulado: el perfil administrador devuelve `es_admin_v1() = true` y ve las 171 filas del conjunto de prueba; un perfil normal devuelve `false` y ve 0.
- Ambas funciones de capítulos ya no son ejecutables por `anon`; siguen disponibles para `authenticated` y validan internamente el rol.
- La ruta IUM inspeccionada en Game usa `IUMRepository → get_iums_disponibles`; la carga de Eterium usa `get_eterium_runtime_v1` y `especie_eterium_game`. No se cambiaron esos contratos runtime.

### Riesgos de seguridad que siguen abiertos

El endurecimiento de las tablas no cierra automáticamente las vistas SECURITY DEFINER. El asesor sigue detectando 12 vistas críticas, entre ellas `capitulos_con_numero`, `dones_catalogo_visible`, `v_capacidad_y_ramas_v2`, `v_garudex_fichas_v1`, `v_iums_catalogo_v1`, `v_lectura_disposicion_v2` y las vistas de trama. Deben revisarse una por una para determinar si pasan a `security_invoker`, si requieren filtros de publicación o si deben limitar su acceso.

También quedan seis funciones SECURITY DEFINER ejecutables por anon (los RPC de lectura del mundo/Eterium/IUM y simulación), 44 funciones SECURITY DEFINER ejecutables por authenticated que requieren clasificar su autorización interna, protección contra contraseñas filtradas desactivada, cinco funciones con `search_path` mutable y la extensión `pg_net` en `public`. No se modificaron automáticamente porque sus contratos y consumidores todavía deben inspeccionarse.

## 18. Posada — catálogo único de mobiliario (2026-12-17)

### Cambio aplicado

`posada_furniture_catalog.gd` ahora contiene las seis definiciones de mobiliario que antes estaban duplicadas dentro de `posada_system.gd`, incluida la cocina con sus constantes compartidas con la Forja. Expone:
- `obtener_catalogo_muebles()`: devuelve una copia profunda para presentación/iteración.
- `obtener_mueble(id)`: devuelve una copia de la definición o un diccionario vacío si no existe.

`PosadaSystem` usa el catálogo compartido para construir la tienda, mostrar el detalle y validar el precio de compra. El inventario, los flags de partida, los precios, las interacciones y la presentación no cambian. La definición canónica ya no se mantiene en dos archivos.

### Regresión añadida

`tests/world/test_posada_kitchen_contract.gd` comprueba las seis definiciones, el precio de Mesa, el rechazo de IDs desconocidos y el aislamiento de copias para impedir que una pantalla modifique el catálogo compartido. **Verificación aprobada:** Garlia Fast Checks `49974307436` y GDScript Quality `49974307543` terminaron en `success` sobre `f1feda0670836cd00124f7b924d88c1058373db3`.

### Delegación de reglas de mobiliario base entre Posada y Torres

Antes, `ReinoTorres._agregar_sprite_mueble()` también resolvía reglas exclusivas de Posada: generar la huella opaca, marcar el mueble como ocupante de espacio, asignar IDs editables a la habitación propia y decidir qué cama/cofre conservaban sus objetivos dedicados.

Ahora `PosadaSystem.registrar_mueble_base_posada(sprite, nombre, textura, posicion)` es dueño de esas reglas. Devuelve si el mueble conserva una interacción dedicada de la habitación propia:
- Cama y cofre propios mantienen sus objetivos reservados.
- Armario, escritorio y silla propios conservan ID, posición base y capacidad de edición.
- El mobiliario común de Posada registra huella/ocupación, pero no adquiere por accidente la condición de mueble editable.
- `ReinoTorres` mantiene la creación genérica del sprite y la creación de interacciones comunes para otros edificios.

`tests/world/test_posada_layout_contract.gd` incorpora regresiones para cama, cofre y mostrador común. **Verificación aprobada:** Garlia Fast Checks `49974997976` y GDScript Quality `49974998080` terminaron en `success` sobre `4e2cdfc8f105d7a090edb0520457d37471eecdc0`; importación, rechazo de errores de compilación y escenas de prueba de las áreas afectadas pasaron.

### Límites

`posada_system.gd` sigue siendo un coordinador grande; no se dividió por tamaño. `ReinoTorres` todavía coordina interiores y expone adaptadores compatibles para Main, GameState, ZoneManager, NPCScheduleSystem y Posada. La separación de navegación de NPC, persistencia del interior y economía no se amplió en este bloque. No se hizo validación visual manual ni una partida completa interactiva.

## 19. Endurecimiento de vistas y contenido editorial (2026-12-17)

### Vistas SECURITY DEFINER

Se corrigieron las 12 vistas públicas que el asesor de Supabase señalaba como SECURITY DEFINER. Todas ejecutan ahora con `security_invoker=true`, por lo que los permisos y las políticas RLS se evalúan para el rol que consulta.

**Lectura pública conservada con RLS:** `capitulos_con_numero`, `v_garudex_fichas_v1`, `v_garumi_catalogo_numerado_v1`, `v_garumi_movimientos_desbloqueo_v1` y `v_iums_catalogo_v1`.

**Lectura autenticada con filtro propio:** `dones_catalogo_visible` conserva su selección de dones publicados y aprendidos por el propietario. Se concedió SELECT directo a `authenticated` sobre `dones_catalogo` para que el modo invoker pueda aplicar su política RLS; anon no recibe acceso a esa vista.

**Vistas administrativas:** `v_capacidad_y_ramas_v2`, `v_eventos_sin_trama`, `v_lectura_disposicion_v2`, `v_trama_cobertura_libros`, `v_trama_linea_tiempo` y `v_tramas_resumen`. Se retiró SELECT de anon y se añadió `public.es_admin_v1()` como condición explícita para impedir resultados parciales o diagnósticos engañosos a usuarios normales.

La migración `20261217144500_finalize_security_invoker_view_options_v1` vuelve a fijar seis opciones después de recrear esas vistas. PostgreSQL restableció sus opciones en el `CREATE OR REPLACE VIEW` inicial; se verificó y corrigió antes de cerrar el cambio.

### Contenido editorial: libros, capítulos y partes

La auditoría detectó privilegios CRUD de anon en las tres tablas, políticas que dejaban leer todos los capítulos/libros a cualquier autenticado y políticas de edición demasiado amplias. Se reemplazaron por reglas coherentes:

- `capitulos` y `libros`: lectura pública solo cuando `visibilidad='publico'` o cuando están programados y la fecha de publicación ya llegó. El administrador conserva acceso completo.
- `partes_libro`: lectura solo cuando pertenecen a un libro publicado/programado vigente. Edición y gestión quedan reservadas al administrador.
- Se retiraron todos los privilegios directos de escritura de anon y se eliminaron las políticas de escritura/lectura general para usuarios autenticados.
- `authenticated` conserva privilegios SQL CRUD necesarios para el editor, pero RLS autoriza esas escrituras exclusivamente a `es_admin_v1()`. `service_role` conserva acceso de servicio.

### Validación

Pruebas con roles y JWT simulados contra Supabase:
- Anon: 6 capítulos, 1 libro y 4 partes visibles; no puede escribir capítulos.
- Usuario autenticado no administrador: ve esos mismos datos publicados; las vistas de tramas y análisis administrativos devuelven 0 filas.
- Administrador autenticado: conserva acceso a 61 capítulos, 6 libros, 11 resúmenes de trama, 54 disposiciones de energía, 58 eventos sin trama y 9 fichas Garudex.
- Las 12/12 vistas tienen `security_invoker=true`.
- Asesor de seguridad: 0 hallazgos críticos después de la migración.

Migraciones:
- `20261217143000_harden_public_views_and_book_content_access_v1.sql`
- `20261217144500_finalize_security_invoker_view_options_v1.sql`
- `20261217150000_fix_mutable_function_search_path_v1.sql`

### Otras advertencias pendientes

Se fijó `search_path = pg_catalog, public, pg_temp` para las cinco funciones detectadas: `actualizar_etapa_dominio`, `auditar_integridad_transiciones_opticas_garlia_v1`, `set_updated_at`, `set_updated_at_combos` y `update_updated_at`.

La revisión global aún muestra advertencias que requieren auditoría funcional y no deben cerrarse por lote:
- Seis RPC SECURITY DEFINER ejecutables por anon: `get_eterium_runtime_v1`, `get_iums_disponibles`, `get_mundo_inicial_ambiental_v1/v2/v3` y `simular_organizacion_ium_v1`. Son candidatos a preservar por contratos de lectura/cálculo, pero falta verificar filtros, coste y consumidores exactos.
- 44 funciones SECURITY DEFINER ejecutables por authenticated; hay que distinguir RPC de administración protegidas en su cuerpo, operaciones propias del jugador y helpers de políticas.
- Protección de contraseña filtrada desactivada en Auth.
- `pg_net` permanece instalado en `public`; mover la extensión requiere revisar dependencias y consumidores.

No se modificó código Godot ni la firma de RPC de runtime en este bloque. La validación de permisos se hizo en PostgreSQL con roles/JWT simulados; no equivale a una partida interactiva ni a validación visual.

## 20. Límites de RPC runtime y revisión de SECURITY DEFINER (2026-12-17)

### RPC públicas que conserva Game

La inspección de consumidores reales en la rama `work/design-and-architecture` confirmó estas rutas activas:

- `get_mundo_inicial_ambiental_v3()`: snapshot de inicio del mundo; llamado por `GarliaSupabaseClient`.
- `get_eterium_runtime_v1()`: reglas de Eterium; llamado por el cliente de red/runtime.
- `get_iums_disponibles()`: catálogo de IUMs; llamado por `IUMRepository.cargar_iums()`.
- `simular_organizacion_ium_v1(jsonb,jsonb,jsonb)`: simulación experimental del laboratorio IUM; llamada por `IUMRepository.simular()`.

Estas funciones conservan sus nombres, firmas y contratos de respuesta. Se fijó su `search_path` a `pg_catalog, public, pg_temp`.

### Cierre de rutas antiguas y límites del simulador

- `get_mundo_inicial_ambiental_v1()` es un bloque interno que v3 compone. Se retiró su ejecución directa para `anon`; conserva ejecución autenticada y uso interno por la función SECURITY DEFINER propietaria.
- `get_mundo_inicial_ambiental_v2()` es una ruta anterior; también dejó de ser ejecutable por `anon`, conservando acceso autenticado para compatibilidad.
- El simulador valida arrays antes de iterar y ahora rechaza de forma controlada más de 32 componentes, más de 128 enlaces o un contexto superior a 4.096 bytes. Sigue siendo una simulación no persistente.
- El laboratorio IUM de Godot impide crear el enlace 129 y explica el límite antes de enviar la RPC. Se añadió `tests/ui/test_ium_lab_rpc_limits.gd` y escena asociada; `garlia-fast-checks.yml` ejecuta la regresión cuando cambia el laboratorio, el test o el workflow.

Pruebas de PostgreSQL con el rol `anon`:
- El catálogo retorna 19 IUMs.
- El runtime de Eterium responde con sus reglas.
- El snapshot v3 contiene `biomas` y `props_game`, aun cuando su construcción usa internamente v1.
- v1 y v2 ya no son invocables directamente por anon.
- Entradas del simulador por encima de los tres límites devuelven `limite_componentes_superado`, `limite_enlaces_superado` y `contexto_demasiado_grande`, respectivamente.

### Inventario de las 44 funciones SECURITY DEFINER para authenticated

Se revisó el inventario de las 44 funciones que el asesor enumera por su disponibilidad a usuarios autenticados. El aviso del linter detecta el permiso EXECUTE, no determina por sí mismo que exista una vulnerabilidad. La revisión estática encontró:
- 33 referencias explícitas a `auth.uid()`.
- 28 referencias explícitas a comprobaciones administrativas (`es_admin_v1`, `es_admin` o `is_admin`).
- Cero funciones con operaciones de escritura identificadas sin marcador de autenticación/administración en el cuerpo.
- Los wrappers se evalúan junto con su destino: `asignar_don_v1`, por ejemplo, delega en `equipar_don_v1`, que comprueba que el personaje pertenece al usuario. Otras funciones guardan borradores con `creador_id=auth.uid()`; los helpers administrativos resuelven políticas RLS.

No se revocó EXECUTE al grupo completo: incluye operaciones propias del jugador, funciones administrativas con comprobación interna y helpers llamados desde políticas RLS. El aviso genérico de 44 funciones sigue visible y exige auditoría funcional continua al añadir nuevas RPC. La revisión por marcadores es una clasificación estática y no sustituye pruebas de autorización negativas para cada endpoint.

### Avisos restantes y límites del proyecto

El asesor de Supabase queda con 0 hallazgos críticos y estos avisos de seguridad:
- 4 RPC SECURITY DEFINER ejecutables por `anon`, correspondientes a las cuatro rutas runtime listadas arriba. Se mantienen por el contrato actual del cliente; el simulador está limitado en tamaño.
- 44 RPC SECURITY DEFINER ejecutables por `authenticated`, con las comprobaciones resumidas anteriormente.
- `pg_net` está en `public`, no es relocatable y una función pública depende de él. No se movió ni reinstaló para no romper esa dependencia.
- La protección de contraseñas filtradas de Auth permanece desactivada. La organización Supabase del proyecto está en plan Free; la documentación de Supabase indica que esta opción está disponible en Pro o superior. No hay una opción de configuración de Auth disponible desde el conector usado en este trabajo.

El aviso de search_path mutable ya no aparece: cinco funciones del bloque anterior y seis RPC runtime quedaron con `search_path` fijado. **CI aprobado:** Garlia Fast Checks `49977043287` terminó en `success` (importación, compilación y smoke tests; incluye la escena `IUMLabRpcLimits`); GDScript Quality `49977034834` terminó en `success`. No se realizó validación visual/manual de una partida en esta sesión. No se cambia la clasificación general de seguridad a “resuelta”; quedan pendientes el plan de Auth, el uso de `pg_net` y la auditoría transaccional de cada ruta SECURITY DEFINER.

## 21. Afinado de RLS y snapshot ambiental v3 (2026-12-17)

### Planes de inicialización RLS

Se localizaron 167 políticas que ejecutaban `auth.uid()`, `auth.jwt()` o `auth.role()` por fila. Se envolvieron las funciones de contexto en subconsultas escalares para que PostgreSQL las pueda evaluar una vez por sentencia. Se aplicó también a `realtime.topic()` en las dos políticas de señales de llamada de `realtime.messages`, conservando exactamente el canal `llamadas:<uid>`.

Resultado del asesor:
- `Auth RLS Initialization Plan`: 167 → 0 avisos.
- Las tablas siguen con RLS habilitado (632 relaciones públicas comprobadas).
- Prueba de regresión de lectura: usuarios normales no ven `v_tramas_resumen` ni contenido editorial no publicado; sí pueden leer el libro publicado.
- No se cambiaron las condiciones de propiedad, autenticación, administrador ni publicación.

### Políticas RLS repetidas

Se detectaron 84 grupos de políticas con expresiones, comando, roles y modo idénticos. Se retiraron 91 copias redundantes, conservando la copia canónica `admin_universal_all_access` cuando existía. No quedó ningún grupo idéntico.

El aviso de `Multiple Permissive Policies` bajó de 1.580 a 1.418. El resto combina condiciones distintas (por ejemplo, lectura pública más acceso de administrador o lectura de filas propias). No se fusionó automáticamente porque las políticas permisivas se combinan con OR y una consolidación incorrecta puede ampliar o restringir accesos.

### Índices y claves redundantes

Se retiraron cuatro índices B-tree duplicados en `bioma_ecosistemas`, `criatura_drops` y `habitats`, conservando el índice de `habitats` con 233 usos observados. En `item_estructuras_fisicas` se retiró una segunda restricción UNIQUE sobre `(item_id, estructura_id)`; se conserva `item_estructuras_fisicas_item_id_estructura_id_key`. Quedó una sola restricción de unicidad para ese par.

Se añadieron:
- `idx_personajes_instancias_propietario_id`: acelera la búsqueda por propietario y soporta la relación de propiedad de instancias de personajes.
- `idx_aventura_exploracion_ficha_id`: facilita búsquedas y la cascada de borrado por ficha; el índice compuesto anterior comenzaba por `aventura_id`.

No se añadieron índices para FKs de tablas de muy pocas filas sin evidencia de carga relevante. Se mantienen pendientes 274 avisos generales de FKs no indexadas, de los cuales no todos justifican crear un índice.

### Snapshot ambiental v3

La media histórica observada en `pg_stat_statements` era de aproximadamente 700 ms por llamada (1.379 llamadas contabilizadas en la ventana consultada). La revisión mostró una pasada redundante: la consulta seleccionaba primero los IDs distintos de ecosistemas/hábitats desde una vista y volvía a unir la misma vista para obtener los factores. Las tablas de asignación garantizan unicidad por `(ecosistema_id, factor_id)` y `(habitat_id, factor_id)`, por lo que se puede agrupar directamente la vista una sola vez.

Se eliminó ese paso redundante en `get_mundo_inicial_ambiental_v3()`. La migración:
1. Comprueba que los bloques originales aparezcan exactamente una vez.
2. Mide dos ejecuciones de referencia.
3. Reescribe los dos bloques de agregación.
4. Ejecuta el snapshot otra vez y compara el JSON completo anterior/posterior.
5. Revierte si cambia cualquier dato/tamaño o si la candidata supera el umbral de seguridad de tiempo.

La comparación pasó: JSON idéntico, misma estructura y mismo tamaño. No se cambiaron nombres de campos ni el contrato RPC. El payload actual mide aproximadamente 998.349 bytes; sus mayores secciones son `ambiente_estacional` (521 KB), `dialogos_game` (157 KB), `factores_abioticos` (138 KB) y `biomas` (83 KB). Se conserva completo porque el snapshot es la fuente de datos para inicio/offline. Un futuro recorte o carga bajo demanda debe versionar el contrato y actualizar el cliente.

### Métricas y pendientes

- `Auth RLS Initialization Plan`: 0.
- `Duplicate Index`: 0.
- Duplicados exactos de políticas: 0 grupos.
- `Multiple Permissive Policies`: 1.418 avisos todavía; la mayoría son combinaciones distintas y requieren consolidación por dominio.
- Índices sin uso observados: 338 inicialmente; no se borran en lote porque incluyen catálogos, índices nuevos y rutas poco frecuentes.
- FKs sin índice: 274 inicialmente; se añadieron dos índices con caso de uso claro; el resto requiere priorizar por tamaño, cascadas y consultas.
- El snapshot sigue siendo de ~998 KB. La optimización preservó el JSON; no se afirma todavía un porcentaje de mejora medido en latencia tras el cambio.
- Migración: `20261217173500_optimize_world_snapshot_aggregation_and_runtime_indexes_v1.sql`.

No hubo cambios de Godot en este bloque ni validación visual de partida; la comparación se realizó en PostgreSQL sobre el RPC real y su JSON completo.

## 22. Protección de eventos personales (2026-12-17)

Durante la auditoría de RLS se detectó que `public.eventos` tenía:
- Una política `FOR ALL` con `USING (true)` y `WITH CHECK (true)`.
- Una política de lectura llamada “Usuarios ven sus propios eventos” cuya expresión terminaba en `OR true`.
- Privilegios directos amplios para `anon`, incluyendo escritura y `TRUNCATE`.

La tabla estaba vacía al momento de la revisión y no se encontraron consumidores en el repositorio `Franilover/Game`. Se corrigió la política para que el dueño sea el `username` firmado en `auth.jwt()`:
- `authenticated` solo puede leer, insertar, actualizar y borrar filas cuyo `username` coincide con su claim firmado.
- Los administradores conservan el acceso de la política `admin_universal_all_access`.
- `anon` pierde todos los privilegios directos.
- `authenticated` conserva CRUD, pero no `TRUNCATE`, `REFERENCES` ni `TRIGGER`.

Prueba transaccional (rollback al terminar): el usuario autenticado vio solo su fila de prueba, pudo insertar una propia y recibió rechazo al intentar insertar otra para un usuario distinto. La comprobación de privilegios confirmó cero permisos directos de anon y ausencia de TRUNCATE para authenticated. Los registros temporales fueron revertidos y la tabla continuó sin datos de prueba.

Migración: `20261217180000_secure_events_personal_rows_v1.sql`.

## 23. Escritura administrativa del canon Game e IUM (2026-12-17)

La auditoría de políticas `USING (true)` / `WITH CHECK (true)` detectó que el rol autenticado podía modificar catálogos canónicos que el runtime consume. También había políticas `PUBLIC` que permitían escritura universal en datos espaciales.

Se endurecieron estas tablas:
- `personajes_game` y `dialogos_game`: se retiraron INSERT/UPDATE/DELETE incondicionales para cualquier autenticado. Se mantiene lectura autenticada; la administración queda bajo `admin_universal_all_access`.
- `reinos`: se eliminó una política llamada “Solo administradores pueden editar reinos” cuyo predicado era `true`; permanecen las políticas administrativas reales y la lectura pública.
- `ciudades`: se retiraron las políticas públicas de INSERT/UPDATE/DELETE. La lectura pública y escritura admin se conservan.
- `lugares`: se retiró `write_all`; se mantienen lectura pública y políticas administrativas.
- `oris`: se retiró `oris_all` (`FOR ALL USING true`) y se creó lectura pública explícita; la escritura queda admin-only.
- `categorias_ium_v1` y `iums_categorias`: las políticas llamadas `admin_universal_all_access` tenían predicados incondicionales. Se cambiaron a `is_admin()` tanto en USING como WITH CHECK.
- `estructura_geometrias` y `fisica_conceptos`: se retiró el acceso PUBLIC `FOR ALL` y se conservó SELECT público.
- `item_lugares` y `planta_lugares`: se retiró `write_all`; se mantiene lectura pública.
- `planta_ciudades`: se retiró la política universal de escritura para cualquier autenticado; los cambios quedan para administración.

Se revocaron privilegios directos de anon en esas tablas y se restauró solo SELECT en los catálogos con lectura pública. Se retiraron TRUNCATE, REFERENCES y TRIGGER de authenticated. El acceso de `service_role` no se alteró.

### Validación

Prueba con JWT de usuario autenticado no administrador:
- Lectura preservada: 26 `personajes_game`, 14 `dialogos_game`, 27 `reinos`, 10 `oris` y 6 categorías IUM.
- INSERT no autorizado fue rechazado en `personajes_game`, `dialogos_game`, `reinos`, `lugares`, `ciudades`, `oris`, `categorias_ium_v1` e `iums_categorias`.
- Anon conserva SELECT en reinos, ciudades, lugares, Oris y catálogos públicos; no conserva INSERT.
- Asesor Supabase: 0 hallazgos críticos.

Migración: `20261217183000_harden_canonical_game_and_ium_catalog_writes_v1.sql`.

La edición de canon desde una cuenta normal queda deshabilitada; los cambios deben entrar por las rutas administrativas ya existentes. No se modificó código Godot ni el contrato de lectura del snapshot v3.

## 24. Protección de configuración social de NPC (2026-12-17)

Las tablas `personaje_social_v1` y `personaje_regalos_v1` contienen reglas canónicas de comportamiento social y reacciones de regalos de los NPC. El cliente Game las consume mediante GET REST desde `GarliaSupabaseClient` y `SocialRepository`; no las utiliza como estado de progreso individual del jugador.

Se eliminaron las políticas `personaje_social_authenticated` y `personaje_regalos_authenticated`, ambas `FOR ALL` con `USING (true)` y `WITH CHECK (true)`. Se conservan:
- `admin_universal_all_access` para escritura administrativa.
- Las políticas de lectura de filas activas para `anon` y `authenticated`.

Se retiraron todos los privilegios de `anon` en ambas tablas y se concedió únicamente SELECT. `authenticated` mantiene los privilegios CRUD necesarios a nivel SQL, pero RLS solo autoriza escritura a administradores. Se retiraron además `TRUNCATE`, `REFERENCES` y `TRIGGER` de authenticated.

### Validación

- Usuario autenticado normal: lectura de 25 filas sociales activas y 16 reacciones activas; UPDATE sobre ambas tablas afectó cero filas.
- Anon: lectura de 25/16 filas; INSERT y UPDATE no están concedidos.
- Administrador: las pruebas de actualización sobre ambas tablas afectaron una fila cada una; la transacción se revirtió para conservar los valores canónicos originales.
- Asesor Supabase: 0 hallazgos críticos.

Migración: `20261217184500_harden_npc_social_canonical_writes_v1.sql`.

No cambia el endpoint, la forma del JSON ni la caché offline. No hubo cambios de Godot ni validación visual en esta pasada.

## 25. Aislamiento del inventario personal de ingredientes (2026-12-17)

La tabla `public.ingredientes` almacena valores nutricionales, stock y precio. La auditoría confirmó 21 filas, todas pertenecientes al mismo `user_id`, con stock registrado. La política `Todo permitido para Franilover` tenía `FOR ALL USING (true)`; por ser PUBLIC anulaba el filtro por propietario definido en la política de lectura.

Se retiró esa política universal y se definieron permisos por propietario:
- SELECT: `user_id = (SELECT auth.uid())`.
- INSERT: `WITH CHECK user_id = (SELECT auth.uid())`.
- UPDATE: propietario tanto en USING como WITH CHECK.
- DELETE: solo propietario.
- Administración: las políticas `Admin Full Access` y `admin_universal_all_access` siguen vigentes.
- Anon: sin privilegios directos en la tabla.
- Authenticated: CRUD necesario, sin TRUNCATE, REFERENCES ni TRIGGER.

### Validación

Prueba con un usuario autenticado normal:
- No ve las 21 filas de otro propietario.
- Puede insertar una fila con su propio `user_id` y leerla.
- Puede actualizar su fila.
- No puede insertar una fila asignada a otra cuenta.
- No puede ver filas ajenas.

Prueba admin: la función `is_admin()` reconoce la cuenta administrativa y conserva visibilidad de las 21 filas. La prueba se ejecutó dentro de una transacción revertida. Prueba anon: SELECT/INSERT/UPDATE/DELETE/TRUNCATE false. No se modificaron los 21 registros originales.

Migración: `20261217190000_secure_personal_ingredients_owner_rls_v1.sql`.

No forma parte del cliente `Franilover/Game` según las búsquedas del repositorio; se endurece porque reside en el mismo proyecto Supabase y contiene información personal/stock asociada a una cuenta.

## 26. Protección del catálogo de runas (2026-12-17)

La tabla `public.runas` contiene el catálogo común de runas, con estado `publicado`, patrones de trazos, grupos y tipo de runa. Tenía una política `Authenticated users can manage runas` con `FOR ALL USING (true) WITH CHECK (true)`, que permitía a cualquier cuenta autenticada modificar cualquier runa y su estado de publicación. Además, anon conservaba privilegios SQL directos amplios, aunque no tenía una política pública de lectura.

Se cambió a:
- SELECT para `authenticated`, conservando la consulta actual del catálogo (incluye las ocho runas actuales, también las no publicadas, como antes).
- Escritura reservada a la política `admin_universal_all_access` con `is_admin()`.
- Anon sin privilegios directos de lectura o escritura.
- `authenticated` conserva CRUD SQL para que el admin pueda editar, pero RLS bloquea escritura a usuarios normales.
- Se retiraron TRUNCATE, REFERENCES y TRIGGER para authenticated.

### Validación

- Usuario normal: puede leer las ocho runas; UPDATE afecta cero filas; INSERT de prueba rechazado.
- Administrador: UPDATE de prueba sobre una runa afectó una fila; la transacción se revirtió.
- Anon: SELECT/INSERT/UPDATE/DELETE/TRUNCATE sin privilegios.
- Los ocho registros existentes permanecen intactos; no se cambió el estado de publicación.

Migraciones:
- `20261217191500_secure_rune_catalog_authoring_v1.sql`
- `20261217192000_restore_admin_sql_privileges_for_runes_v1.sql`

La segunda migración conserva los privilegios SQL CRUD de `authenticated` para el administrador; la autorización efectiva sigue controlada por RLS. No se cambió el contrato de lectura del catálogo.

## 27. Privacidad de suscriptores y endpoints (2026-12-17)

La tabla `public.suscriptores` guarda correos y, opcionalmente, endpoints de suscripción/datos de notificación. Tenía políticas PUBLIC/anon de SELECT y UPDATE con `USING (true)`, además de inserción pública. Cualquier usuario anónimo podía enumerar y modificar los dos registros existentes.

Se conservó el alta pública, pero se cerró el acceso a registros:
- Se eliminó SELECT público y UPDATE público.
- Se retiraron políticas duplicadas de INSERT y se dejó `suscriptores_public_insert` solo para `anon`.
- Anon conserva únicamente INSERT en la tabla y USAGE/SELECT de la secuencia para generar el ID.
- Authenticated mantiene los privilegios necesarios para las operaciones administrativas, protegidas por `admin_universal_all_access` / `es_admin()`; no conserva TRUNCATE, REFERENCES ni TRIGGER.
- `service_role` mantiene el acceso de servicio, sin cambios.

### Validación

- Anon: puede insertar una nueva suscripción; no tiene SELECT, UPDATE, DELETE ni TRUNCATE.
- Usuario autenticado normal: no ve los dos registros existentes y UPDATE afecta cero filas.
- Administrador: sigue viendo los dos registros y puede gestionarlos.
- Prueba de INSERT pública y pruebas de lectura/escritura se ejecutaron con rollback; los correos/endpoints y filas originales no se modificaron.
- Asesor Supabase: 0 hallazgos críticos.

Migración: `20261217193000_protect_subscriber_contact_privacy_v1.sql`.
