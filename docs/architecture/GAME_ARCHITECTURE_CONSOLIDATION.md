# Garlia Game — Auditoría y consolidación arquitectónica

> Documento de trabajo vivo. Primera línea base: 2026-12-16.
> Repositorio: `Franilover/Game`
> Rama observada: `work/design-and-architecture`
> Commit observado: `6a0404d3b228f4d15fe4c5985d00f927bc4e534a`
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

**Regresión añadida:** `tests/ui/test_menu_layout_viewport.gd` comprueba el cambio de 14 px a 40 px y la restauración a 14 px.

**Commits:** `0a8e4764785c27c77f36b84a3f12280c996f826a` (código) y `690943ce4bb307df093db5b69d40e66c6b0dc530` (prueba).

**Verificación:** el test `test_menu_layout_viewport.tscn` quedó añadido a ambas listas UI del workflow. La ejecución `49948833674`, sobre el commit `d0d15730503e39c0464f76b7b6df46eb657a206f`, terminó con `success`; importación, compilación y smoke tests afectados finalizaron correctamente. La regresión de márgenes quedó cubierta por el pipeline.

### Riesgos que requieren un bloque propio

1. **Perfiles locales superpuestos del HUD:** `UIBaseScope` llama a `establecer_perfil_local` y `restablecer_perfil_local` sobre todos los nodos `ui_base_runtime`. El HUD conserva un único diccionario local; por tanto, scopes simultáneos pueden sobrescribirse y el primero que salga puede borrar el perfil del segundo. El comportamiento concurrente todavía necesita una prueba de regresión.
2. **Coste de actualización de scopes:** cada `UIBaseScope` evalúa la jerarquía de visibilidad en `_process` y busca los nodos del grupo al aplicar/restaurar. Evaluar una solución basada en cambios de visibilidad/entrada-salida, sin perder compatibilidad con zonas ocultadas indirectamente.
3. **Responsabilidades mezcladas en `PixelUITheme`:** además de estilos visuales, coordina layout de paneles y animación de hover/press. No separar todavía; primero identificar consumidores y decidir qué comportamiento pertenece a un componente común.
4. **Responsabilidades mezcladas en `UIBaseSettingsService`:** preferencias visuales y modo de experiencia Terror comparten servicio/configuración. Revisar el límite entre preferencia de presentación y regla de experiencia antes de mover código.
5. **`MenuMotion` y helpers parcialmente consumidos:** verificar referencias en todo el repositorio, escenas y recursos antes de retirar o consolidar funciones.

### Siguiente bloque recomendado

Definir un contrato de perfiles locales del HUD con identidad por scope y composición determinista (prioridad/precedencia explícita), añadir pruebas para dos scopes activos y salida en distinto orden, y reducir el sondeo por frame. Después revisar el ciclo común de ventana/cierre/foco/input/scroll y decidir si `MenuMotion` tiene consumidores fuera de `scripts/ui/`.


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