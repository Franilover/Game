# Garlia — Sistema de exploración, progresión y gameplay

**Estado:** diseño de implementación activo  
**Rama:** `work/design-and-architecture`  
**Autoridad de datos:** Supabase para el canon; save local para el progreso de cada partida.

## Objetivo

Convertir exploración, conocimiento, preparación y consecuencias en un ciclo de juego conectado. El jugador debe tener motivos para salir de Torres, tomar decisiones antes y durante el viaje, volver con hallazgos útiles y notar que el mundo responde a lo que aprendió.

No se añadirá una barra genérica de experiencia como sustituto de la progresión. El avance se expresa mediante conocimiento registrado, herramientas y permisos obtenidos, técnicas dominadas, rutas conocidas, relaciones y acceso a actividades. Los valores de balance y los requisitos canónicos no se inventan en Godot.

## Auditoría de la base existente

Ya existen piezas que deben reutilizarse:

- `PlayerExplorationController` detecta cambios de tile y consulta bioma, ecosistema, hábitats y criaturas del contexto.
- `DiscoveryState` persiste criaturas, biomas, ecosistemas, hábitats y tiles explorados.
- `GameStateService` coordina el snapshot local, emite señales de descubrimiento y expone consultas del mapa.
- `MissionManagerService` gestiona el ciclo de vida de misiones y sus objetivos.
- `WorldContext` expone consultas del terreno y contexto ambiental.
- `WorldDataService` adapta el snapshot de datos del mundo.

La brecha principal es de integración de gameplay: los descubrimientos no constituyen todavía un ciclo de investigación y expedición completo; los objetivos de misión, el mapa, el conocimiento y la preparación no están articulados como una progresión coherente.

### Riesgo de descubrimiento prematuro

Actualmente `WorldTerrain.get_criaturas_at(tile)` devuelve las criaturas asociadas a los hábitats de ese tile. `PlayerExplorationController` las incluye en el paquete de descubrimiento, y `Player._al_terreno_descubierto` las entrega a `GameState.registrar_descubrimiento_mundo()`. Esto mezcla presencia potencial de una especie en el hábitat con observación real por parte del jugador.

La regla de diseño debe distinguir:
- **Distribución conocida del mundo:** datos canónicos de qué especies pueden habitar una zona.
- **Avistamiento:** el jugador tuvo contacto visual o una observación válida de una criatura concreta.
- **Estudio:** el jugador completó una acción deliberada de investigación y registró información adicional.

No debe desbloquearse una especie en la enciclopedia sólo por pisar un tile donde su hábitat podría existir. Antes de cambiar esa ruta se debe localizar el punto de observación real de Creature/WorldEntityManager y añadir una prueba de regresión.

## Pilares de progresión

### 1. Cartografía

El mapa debe diferenciar:
- Terreno recorrido y conocido.
- Biomas y ecosistemas identificados.
- Hábitats registrados.
- Puntos de interés visitados.
- Rutas seguras o verificadas.
- Lugares que el jugador conoce por rumores, pero aún no ha visitado.

La exploración por tiles debe continuar siendo eficiente y compatible con los saves actuales. No se debe guardar una recompensa por tile ni disparar escrituras completas por cada paso. Los descubrimientos nuevos se agrupan y el guardado sigue el coordinador actual de GameState.

### 2. Diario de campo y conocimiento naturalista

El diario debe registrar hallazgos con procedencia y nivel de certeza:
- Identificación de bioma/ecosistema/hábitat.
- Avistamiento de criatura.
- Observación repetida o comportamiento relevante.
- Fenómeno ambiental/Oris documentado.
- Material o recurso localizado y confirmado.

Un registro puede pasar por estados como desconocido, indicio, observado y estudiado, sólo cuando existan acciones de gameplay que justifiquen cada transición. No se simulará investigación mediante contadores sin interacción.

El Garudex sigue siendo su sección propia y conserva la regla de que los Garumis se conocen por contacto y vínculo, no por captura ni combate.

### 3. Preparación y expediciones

Una expedición es una actividad con principio, decisiones y cierre:
1. Elegir destino y objetivo.
2. Consultar información conocida y rumores disponibles.
3. Preparar herramientas, equipo y suministros.
4. Salir y recorrer una ruta.
5. Descubrir, observar, recolectar o investigar.
6. Gestionar riesgos y recursos durante el trayecto.
7. Regresar, registrar hallazgos y resolver consecuencias.

No se debe introducir desgaste, hambre, sed, oxígeno u otra necesidad nueva sin diseño y aprobación. Las reglas existentes de Eterium, salud, inventario, clima y mundo son las restricciones iniciales.

El sistema debe permitir exploración libre sin obligar a iniciar una misión formal.

### 4. Dominio y capacidades

La progresión se organiza por actividades que el jugador realmente practica:
- Exploración y cartografía.
- Investigación naturalista y fenómenos de Oris.
- Recolección y trabajo de materiales.
- Fabricación y uso de herramientas.
- Combate y defensa.
- Relaciones, comercio y oficios.

El dominio no debe convertirse en seis barras de XP. Se expresa en registros de práctica, técnicas, permisos, planos o acceso a nuevas actividades cuando el canon y el diseño lo justifiquen. No se agregan atributos, niveles ni recompensas numéricas hasta definir sus efectos y balance.

### 5. Mundo reactivo

Los descubrimientos deben alimentar sistemas existentes:
- Misiones y diálogos pueden consultar conocimiento real del jugador.
- NPC con oficios pertinentes pueden reaccionar a materiales, rutas y hallazgos.
- Comercios pueden habilitar intercambios por productos realmente descubiertos o suministrados.
- Edificios pueden ofrecer servicios de investigación, preparación o expedición.
- Las regiones pueden cambiar su información disponible, sin regenerar arbitrariamente el canon.

La reacción debe ser idempotente y persistible. Un mismo hallazgo no debe pagar dos veces ni duplicar recompensas al cargar una partida.

## Arquitectura propuesta

No crear una segunda autoridad de datos ni convertir GameState en un monolito nuevo.

- **Supabase / WorldData:** identidad, relaciones y datos canónicos de biomas, ecosistemas, hábitats, criaturas, objetos, recetas, misiones y requisitos.
- **DiscoveryState:** snapshot persistible de qué conoce esta partida y su estado de investigación.
- **Exploration runtime:** detecta hechos del mundo (tile nuevo, avistamiento real, punto de interés visitado); no decide recompensas ni presenta UI.
- **Progression service:** traduce hechos validados a cambios de dominio idempotentes y evalúa requisitos. No contiene copias del catálogo.
- **Expedition service:** gestiona preparación, estado de expedición, objetivo, cierre y resultado.
- **MissionManager:** continúa siendo dueño del ciclo de vida de misiones; recibe eventos o consultas de progreso, no una implementación paralela.
- **UI:** mapa, diario, preparación y resumen de expedición muestran estado; no mutan directamente el progreso.
- **GameState:** coordina persistencia local e inyección de dependencias. No debe adquirir lógica de diseño de recompensas.

Los eventos de dominio deben ser pequeños, versionables y comprobables. Las operaciones que cambian estado deben ser idempotentes.

## Fases de implementación

### Fase A — Integridad de descubrimientos
1. Separar distribución potencial de especies y avistamiento real.
2. Definir una API única para registrar avistamientos y estudios.
3. Verificar qué sistema conoce la visibilidad/interacción real de las criaturas.
4. Mantener compatibilidad de lectura de saves antiguos.
5. Añadir contratos de idempotencia, persistencia y no descubrimiento prematuro.

**Criterio de salida:** caminar por un hábitat no completa la enciclopedia; observar una criatura real sí registra el avistamiento una sola vez; recargar conserva el resultado.

### Fase B — Cartografía útil
1. Auditar el mapa actual y el formato de terreno explorado.
2. Distinguir terreno recorrido, zonas identificadas y puntos de interés.
3. Añadir marcadores de hallazgos con origen/certeza.
4. Evitar coste por frame y guardados por tile.
5. Cubrir mapas grandes y roundtrip de saves.

**Criterio de salida:** el mapa comunica qué se sabe, qué se vio y qué queda por investigar sin confundirlos.

### Fase C — Diario de campo
1. Vista de registros de biomas, ecosistemas, hábitats y criaturas.
2. Estados de conocimiento basados en acciones verificables.
3. Evidencias, notas y contexto ambiental procedentes de WorldData.
4. Integración con Garudex sin alterar su identidad de sistema.
5. Pruebas de persistencia, filtros y datos incompletos.

**Criterio de salida:** el jugador puede consultar qué descubrió, dónde y cómo lo sabe.

### Fase D — Expediciones
1. Preparación y objetivo.
2. Requisitos de equipo/herramientas derivados de datos existentes.
3. Estado de viaje y cierre seguro.
4. Resumen de resultados y registro de hallazgos.
5. Integración gradual con rutas, clima, inventario y misiones.

**Criterio de salida:** una expedición puede iniciarse, interrumpirse, guardarse, reanudarse y cerrarse sin duplicar resultados ni perder objetos.

### Fase E — Progresión y mundo reactivo
1. Mapear permisos/licencias y progresión ya existentes.
2. Definir dominios de práctica con efectos concretos.
3. Habilitar objetivos de misión basados en descubrimientos.
4. Conectar NPC, comercios y edificios con conocimiento real.
5. Balancear recompensas y desbloqueos usando datos y pruebas.

**Criterio de salida:** cada desbloqueo tiene una causa comprensible, una consecuencia jugable y persistencia comprobada.

## Reglas de implementación y calidad

- No cambiar tablas, RPC, políticas ni datos de Supabase sin aprobación explícita.
- No inventar biomas, criaturas, objetos, recetas, misiones, herramientas ni nombres canónicos.
- No añadir XP genérica ni números de balance sin pruebas y decisión de diseño.
- No crear UI antes de que exista el contrato de dominio que la alimenta.
- No volver a implementar sistemas que ya existen; extenderlos desde su dueño real.
- Cada fase debe incluir contratos automatizados, compatibilidad de saves y revisión de coste de runtime.
- CI correcta demuestra compilación/contratos, no sustituye pruebas visuales ni una sesión real de gameplay.
- La prioridad inmediata es la Fase A; no iniciar contenido masivo hasta que la semántica de descubrimiento sea fiable.


## Auditoría de implementación — 2026-12-08

Esta sección registra el estado observado en la rama de trabajo; distingue sistemas existentes de capacidades que todavía no forman un ciclo completo.

### Fase 3 — Historias del mundo y diario

**Ya existe**
- Conversaciones de NPC, recuerdos sociales y eventos cotidianos con estado propio.
- OmnisiaStoryBase conserva capítulos, hitos y estados persistentes; los hitos repetidos no avanzan dos veces.
- Descubrimiento de biomas, ecosistemas, hábitats y terreno persistido.
- Misiones con origen NPC y requisitos conversacionales.

**Brecha**
- No hay una capa común de diario que explique qué descubrió el jugador, dónde y mediante qué evidencia.
- El conocimiento ecológico estaba mezclando distribución potencial de especies con observación real.
- OmnisiaStoryBase cubre capítulos de historia específicos, pero no una red general de pistas/rumores reutilizable para todas las regiones.
- No hay una red general de pistas/rumores que conecte lugares, personajes y acontecimientos sin convertir todo en una misión obligatoria.
- Las decisiones persistentes entre capítulos y sus consecuencias a largo plazo no están resueltas por la base de hitos.

**Condiciones narrativas por descubrimiento**
- `DialogueConditionEvaluator` ya puede evaluar hechos del mundo: biomas, ecosistemas, hábitats y criaturas descubiertas.
- Para criaturas también distingue `estudiado`; permite `no_descubierto` para variantes de rumor que solo deben aparecer antes de conocer una región.
- La condición solo consulta el estado de la partida; no inventa diálogos, misiones ni canon.
- Contrato de ejemplo: `{"tipo":"descubrimiento","campo":"criatura","valor":"<id>","operador":"estudiado"}`.
- Prueba de regresión añadida a `test_dialogue_condition_evaluator`.

**Condiciones narrativas por conocimiento individual**
- El evaluador también consulta el registro de conocimiento del NPC concreto que habla, no un conjunto global.
- `{"tipo":"conocimiento_npc","campo":"luces_cantera"}` exige que ese NPC conozca el dato.
- `{"tipo":"conocimiento_npc","campo":"luces_cantera","operador":"verificacion","valor":"rumor_no_verificado"}` distingue un testimonio no confirmado de un hecho confirmado.
- `operador: "no_conoce"` permite que un personaje pregunte por algo que todavía no le han contado.
- Las transmisiones ya existentes entre habitantes siguen siendo la fuente del conocimiento; esta condición sólo permite que el diálogo reaccione a él.

**Implementación iniciada**
- DiscoveryState registra procedencia espacial y origen de los hallazgos en diario_campo.
- El terreno registra biomas, ecosistemas y hábitats; una especie requiere avistamiento real.
- El registro de hallazgos conserva IDs canónicos y no copia ni inventa texto de lore. La presentación narrativa se construirá desde los datos y diálogos existentes.

### Fase 4 — Misiones flexibles

**Ya existe**
- MissionManagerService admite aceptación, rechazo, origen NPC, objetivos encadenados mediante requiere_objetivo_clave, progreso por eventos, finalización y estado de recompensa reclamada persistible.
- Los objetivos pueden avanzar mediante conversación, recolección, derrota y otros eventos tipados.
- Los contratos de misión prueban idempotencia de finalización y roundtrip del estado.

**Brecha**
- El sistema no tiene todavía una integración completa con todos los hechos de exploración e investigación.
- Las consecuencias narrativas entre misiones, NPC y regiones no están reunidas en una capa común de hechos del mundo.
- El catálogo de misiones sigue siendo la autoridad de definición; el runtime no debe inventar misiones locales ni duplicar el catálogo.

**Implementación iniciada**
- Los hallazgos de bioma, ecosistema y hábitat notifican al MissionManager mediante objetivos descubrir_bioma, descubrir_ecosistema y descubrir_habitat.
- Los avistamientos reales notifican avistar_criatura. Las definiciones que usen esos objetivos deben existir en el catálogo autorizado; no se agregan misiones automáticamente.

### Fase 5 — Expediciones

**Ya existe**
- ZoneManager administra la entrada, el retorno, el origen y la posición de salida.
- Hay rutas/zonas diferenciadas para Bosque, Saltus y Marino; el inicio de Marino está temporalmente bloqueado. También existen zonas de historia como Omnisia y Reserva Carmesí.
- Bosque tiene ExpeditionRouteController, hitos persistentes y desvío opcional; Saltus dispone de ciclo de entrada/retorno propio.
- La ruta de bosque conserva ID estable, semilla/bioma forzados, hitos y coleccionables; existen contratos para viaje, retorno y reanudación.

**Brecha**
- La implementación sigue dividida por rutas y contratos específicos en ZoneManager; todavía no existe un contrato genérico común de preparación, objetivos, resultados y cierre.
- Faltan preparación configurable, objetivos elegibles, registro de evidencias, resumen de hallazgos y cierre reutilizable entre expediciones.
- No se deben agregar hambre, sed, oxígeno ni desgaste arbitrario. La primera iteración debe reutilizar inventario, herramientas, clima, salud y Eterium ya existentes.

**Implementación iniciada**
- `ZoneManager` conserva objetivo elegido, hitos registrados, fecha de inicio, reanudaciones y estado del ciclo (`en_curso/pausada/completada`).
- Regresar antes de completar la ruta deja el viaje pausado y reanudable; volver a entrar con el mismo ID conserva objetivo e hitos.
- El resumen combina hitos, estado de ruta, coleccionables y hallazgos del diario de campo asociados a `expedicion:bosque`.
- `ExpeditionRouteController` informa los checkpoints físicos y el refugio secreto al ciclo general. Los hitos se deduplican.
- Se amplió `test_expedition_travel_contract` para cubrir objetivo, hitos, pausa, reanudación y conservación de progreso.
- `preparar_objetivo_expedicion` permite elegir desde Torres/Froslia una misión activa antes de salir; al iniciar un ciclo nuevo, ZoneManager transfiere ese identificador al estado persistente y limpia la selección temporal. Una expedición pausada conserva su objetivo anterior.
- El Centro de Expediciones consulta el inventario runtime, muestra equipo equipado y objetos apilables disponibles, y permite seleccionar la carga prevista. Al guardar, contrasta los IDs y cantidades con el inventario vivo; ZoneManager persiste la selección y la transfiere al nuevo ciclo. La carga queda como planificación: los objetos siguen en el inventario y no se simula peso, consumo ni transferencia física.

**Pendiente**
- La selección de carga prevista ya tiene interfaz y validación de cantidades contra el inventario runtime. Falta definir si los objetos se transfieren a un almacén de expedición o permanecen en la mochila; no hay todavía peso, consumo ni requisitos obligatorios por ruta.
- El Centro de Expediciones ya muestra estado, objetivo, cantidad de hitos y hallazgos de la última salida; el resumen filtra evidencias por fecha de inicio para no contar hallazgos de expediciones anteriores.
- La Biblioteca incorpora una sección Diario de campo que consulta los registros persistidos y muestra tipo de hallazgo, evidencia, fecha, zona y coordenadas.
- Saltus y Marino conservan sus estados específicos. Marino sigue bloqueado; no se declara generalizada la expedición hasta unificar esos contratos sin romper sus reglas.

### Fase 6 — Progresión y reactividad del mundo

**Ya existe**
- DonesSystemService administra catálogo, aprendizaje, asignaciones, categorías, efectos y requisitos de Dones; DonesRepositoryService usa operaciones de Supabase.
- Los Dones son una progresión de capacidades específica, no una progresión general de oficio, exploración o conocimiento.
- Las relaciones, la economía de hogares, las rutinas de NPC y el sistema de misiones ya aportan fuentes reales para reacciones del mundo.

**Brecha**
- No existe un árbol general de habilidades que conecte práctica, conocimiento, permisos y técnicas.
- La interfaz de Dones está temporalmente desactivada (DONES_UI_TEMPORALMENTE_DESACTIVADOS); no debe confundirse la infraestructura de aprendizaje con un árbol ya jugable.
- Las reacciones de NPC/regiones a hallazgos no forman aún un sistema común y no deben resolverse con diálogos genéricos o recompensas automáticas.

**Dirección recomendada para habilidades**

La propuesta detallada de dominios, evidencias y contrato de nodo está en [DOMAIN_SKILL_TREES.md](DOMAIN_SKILL_TREES.md). Es un documento de diseño, no canon ni autorización para modificar Supabase.
- Usar ramas de dominio, no niveles globales: exploración/cartografía, estudio naturalista/Oris, oficio y herramientas, combate/defensa y relaciones/comercio.
- Cada nodo debe desbloquear una capacidad comprobable: una técnica, permiso, método de estudio, plano ya existente o acceso a una actividad. Evitar nodos que solo sumen porcentajes sin cambiar decisiones del jugador.
- La práctica se registra como evidencia de acciones reales; no como una barra de XP universal.
- Los Dones permanecen en su sistema propio. Un árbol de dominio puede habilitar condiciones o acceso, pero no duplicar aprendizaje, asignación, coste ni efectos de Dones.
- Los nodos, requisitos, efectos y balance deben venir de datos canónicos autorizados. No se crean filas ni se modifican tablas de Supabase sin aprobación explícita.

### Continuidad social en condiciones de diálogo

El `RelationshipSystem` ya conserva asuntos pendientes y promesas entre NPC con identidad, participantes y estado persistente. El evaluador de diálogo ahora puede consultarlos sin crear otro registro social:

- `{"tipo":"asunto_pendiente","campo":"reparar_herramienta"}` exige un asunto pendiente del NPC que habla. `valor` puede limitar la consulta a `personaje_relacionado`.
- `{"tipo":"promesa_pendiente","campo":"llevar_harina","valor":"npc_elian"}` exige una promesa pendiente cuyo promitente sea el NPC que habla y cuyo destinatario coincida.
- `operador":"no_existe"` permite condicionar una variante a que ese asunto o promesa ya no esté pendiente.

Las promesas se consultan desde el punto de vista del promitente, de acuerdo con el contrato actual de `obtener_promesas_pendientes_npc`. No se ha ampliado la API para que el destinatario vea la promesa como propia. Las pruebas usan registros aislados y verifican coincidencia, ausencia y destinatario. Esto añade infraestructura de condiciones; no crea textos ni cambia diálogos canónicos de Supabase.

### Orden de trabajo resultante

1. Cerrar y probar la semántica de avistamiento/estudio y el diario de campo.
2. Conectar hechos de exploración con objetivos de misión y consecuencias verificables.
3. Generalizar hitos/resultados de expedición sobre ZoneManager y la ruta existente.
4. Diseñar el catálogo de dominios y nodos con datos reales antes de implementar UI o balance.
5. Conectar reacciones de NPC y regiones a hechos persistidos, con deduplicación y pruebas de recarga.

No se marca ninguna de estas fases como terminada por la existencia de una clase o una prueba aislada. La integración visual y la sesión completa de gameplay siguen pendientes de validación.
