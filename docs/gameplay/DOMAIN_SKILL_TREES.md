# Propuesta: progresión por dominios de práctica

Estado: propuesta de diseño. No es canon ni autoriza cambios en Supabase.

## Diagnóstico del código

- No existe un árbol de habilidades del personaje jugador ni un sistema general de XP/niveles del jugador.
- Sí existe progresión de Garumis con XP y niveles. Es propia de Garumis y no debe reutilizarse para el jugador.
- DonesSystemService ya tiene catálogo, aprendizaje, requisitos, asignaciones y efectos; la interfaz está temporalmente desactivada. No duplicar ese sistema.
- Las licencias, oficios, recetas, herramientas, combate, relaciones y exploración ya tienen sistemas que pueden actuar como requisitos o efectos verificables.
- DiscoveryState y el diario de campo ya empiezan a registrar evidencias de exploración, avistamiento y estudio.

## Decisión de diseño recomendada

La progresión del jugador debería representar conocimiento y dominio adquirido, no una barra universal de experiencia. El jugador mejora al realizar acciones relevantes, descubrir métodos y aprender de personas o lugares. Los desbloqueos deben abrir decisiones o capacidades reales.

### Dominios candidatos

Son categorías de trabajo para diseñar el sistema, todavía no IDs canónicos:

1. **Exploración y cartografía** — orientación, lectura de rutas, documentación de regiones y reconocimiento de lugares.
2. **Investigación naturalista y Oris** — observación, estudio, comparación de hábitats y análisis de fenómenos.
3. **Oficios y herramientas** — técnicas de producción, mantenimiento y uso especializado de herramientas.
4. **Combate y defensa** — técnicas, lectura de amenazas y dominio de armas; sin reemplazar licencias ni Dones.
5. **Relaciones y comercio** — negociación, conocimiento de redes económicas y acceso a acuerdos sociales.

Los Dones permanecen fuera de estos dominios. Un nodo puede requerir un Don o permitir aplicar una capacidad, pero no aprende, equipa ni modifica el Don.

## Cómo se desbloquea

- **Evidencia:** el runtime registra acciones reales con identificadores estables: descubrir un hábitat, estudiar una criatura, completar un hito de expedición, fabricar una receta, reparar una herramienta, ejecutar una técnica o resolver una negociación.
- **Requisito:** cada nodo comprueba evidencias, condiciones del mundo, licencias, herramientas, relación o capítulo. No se desbloquea por repetir una acción sin contexto.
- **Aprendizaje:** el nodo se habilita cuando se cumplen requisitos. El aprendizaje puede necesitar una fuente coherente existente —por ejemplo, un instructor, edificio, libro o descubrimiento— si ese vínculo está definido.
- **Efecto:** el nodo cambia una posibilidad del juego: nueva interacción, método de estudio, técnica, permiso, acceso o receta existente. No entregar porcentajes sin consecuencia jugable.
- **Persistencia:** el catálogo y las definiciones serán canónicos en Supabase tras aprobación; el estado desbloqueado por partida se guarda localmente. No duplicar definiciones en GameState.

## Contrato de nodo propuesto

Cada nodo debería tener, como mínimo:

| Campo | Propósito |
|---|---|
| id | Identidad estable del nodo |
| dominio_id | Rama a la que pertenece |
| requisitos | Evidencias y condiciones verificables |
| fuente_aprendizaje | Instructor, libro, lugar o método, si aplica |
| efecto_tipo | Capacidad concreta que habilita |
| efecto_referencia | ID del sistema/objeto/acción afectado |
| prerrequisitos | Nodos previos, sin obligar a una única ruta |
| visible | Si el jugador ya conoce que existe |
| orden_visual | Organización de la interfaz, no potencia |

El runtime solo debe evaluar el contrato y aplicar efectos mediante los sistemas propietarios. Por ejemplo, una licencia sigue perteneciendo al sistema de licencias; una receta sigue perteneciendo al catálogo de recetas; un Don sigue perteneciendo a Dones.

## Estructura de árbol y libertad

- Cada dominio puede tener varias ramas, con cruces limitados cuando exista una relación real entre conocimientos.
- Los nodos iniciales deben ser accesibles por estilos distintos de juego.
- No bloquear la historia principal detrás de un árbol.
- Evitar puntos de habilidad escasos que obliguen a reiniciar la partida para experimentar.
- No dar recompensas por acciones repetidas de forma automática; exigir variedad, contexto o descubrimiento.
- Permitir que un jugador experto en exploración sea distinto de uno experto en oficios, sin que uno sea universalmente superior.

## Interfaz propuesta

Una pantalla sobria con una rama por dominio, nodos conectados y cuatro estados claros: desconocido, bloqueado, disponible y aprendido. Al seleccionar un nodo debe mostrar qué evidencia falta y qué capacidad concreta habilita. No mostrar niveles globales, puntos sin uso ni porcentajes vacíos.

## Orden de implementación

1. Cerrar la procedencia y fiabilidad de las evidencias existentes.
2. Auditar eventos reales de oficios, combate, relaciones y comercio para no inventar fuentes.
3. Proponer nodos concretos con sus efectos y requisitos; revisión de diseño antes de canonizar.
4. Obtener aprobación de los dominios, nodos y efectos.
5. Crear migración SQL y catálogo canónico en Supabase.
6. Implementar evaluador local y estado persistido por partida.
7. Construir la interfaz y pruebas de desbloqueo, deduplicación, guardado y compatibilidad.

## No hacer

- No reutilizar la XP de Garumis como XP del jugador.
- No duplicar DonesSystemService.
- No crear un árbol de combate que contradiga licencias, Eterium o armas existentes.
- No agregar nodos, requisitos, recompensas o balances arbitrarios al catálogo.
- No introducir cambios de Supabase antes de la aprobación explícita.
## Auditoría de fuentes de evidencia ya disponibles

| Dominio candidato | Fuente existente comprobada | Estado |
|---|---|---|
| Exploración/cartografía | `GameState.registrar_descubrimiento_mundo`, `registrar_avistamiento_criatura`, `registrar_estudio_criatura`; `ZoneManager.registrar_hito_expedicion` | Parcialmente utilizable |
| Investigación naturalista/Oris | Avistamiento y estudio en `DiscoveryState`; condiciones de diálogo pueden comprobar criatura estudiada | Parcial; no existe todavía un registro general de experimentos Oris |
| Relaciones/comercio | `RelationshipSystem.relacion_cambiada`, recuerdos de diálogo, conocimientos individuales y transmisiones entre NPC; gestor de economía | Hay hechos persistidos y ahora consultables desde condiciones narrativas; falta definir dominio sin premiar repetición |
| Oficios/herramientas | Recetas canónicas, producción de NPC y stock de edificios | No se ha validado aún un evento unificado de práctica del jugador |
| Combate/defensa | Sistema de combate y Dones tienen sus propios efectos | No se ha validado aún un evento unificado de técnica dominada por el jugador |

**Decisión de implementación:** no crear aún un servicio que otorgue progreso a partir de estos eventos. Primero hay que identificar los puntos de confirmación de acciones exitosas del jugador (no intentos, animaciones ni acciones de NPC) en oficios y combate. Para exploración, usar los hechos ya registrados y evitar volver a contar un mismo descubrimiento como progreso infinito.

## Infraestructura narrativa añadida

El evaluador de variantes de diálogo acepta ahora una condición declarativa:
- `{"tipo":"descubrimiento","campo":"bioma","valor":"<id>"}` exige que el bioma esté descubierto.
- `{"tipo":"descubrimiento","campo":"criatura","valor":"<id>","operador":"estudiado"}` exige estudio real previo.
- `operador: "no_descubierto"` permite rumores o variantes que solo aparecen antes del hallazgo.

Esto es infraestructura de condiciones; no añade variantes, textos ni hechos canónicos por sí sola.


## Primera capa técnica: proyección de evidencias

Se implementó `PlayerProgressionEvidenceService` como proyección de solo lectura sobre los hechos ya persistidos. `GameState.obtener_evidencias_progresion()` expone el resumen a futuras interfaces y evaluadores.

| Dominio | Evidencia actualmente utilizable | Estado |
|---|---|---|
| Exploración | IDs únicos de biomas, ecosistemas y hábitats; tiles explorados | Fuente validada |
| Investigación | Criaturas avistadas y marcas de estudio confirmadas; diario de campo | Fuente validada |
| Expediciones | Hitos únicos y estado del ciclo actual de ZoneManager | Fuente parcial; aún no existe historial completo de ciclos |
| Oficios | Fabricación confirmada en CraftingUI y procesamiento de recetas en Herbolario | Fuente validada; conserva fabricaciones, recetas/productos únicos y categorías |
| Combate | Daño efectivo confirmado por CombatDamage, filtrado al jugador activo | Fuente validada; registra impactos, daño total y armas usadas |
| Relaciones/comercio | Hay hechos sociales y transacciones, pero falta separar aprendizaje del jugador de cambios de NPC/transferencias | Sin fuente validada |

Reglas de esta capa:
- No crea XP, niveles, puntos, nodos ni desbloqueos.
- Exploración/investigación se derivan de `DiscoveryState` y expediciones de `ZoneManager`; oficios/combate mantienen agregados mínimos bajo `progresion_evidencias_v1`.
- Ordena e identifica evidencias de forma estable; deduplica hitos repetidos.
- Los dominios sin fuente validada se devuelven explícitamente como `sin_fuente_validada`; oficios y combate ya tienen fuentes instrumentadas.
- No cambia Supabase ni el catálogo canónico.

Contrato de regresión: `tests/progression/test_player_progression_evidence.tscn`.


## Segunda capa técnica: práctica confirmada en oficios y combate

Las fuentes ya no se limitan a exploración e investigación:

- **Oficios:** la fabricación manual y el procesamiento en las mesas del Herbolario registran práctica únicamente después de que `InventoryRuntime.fabricar` confirma el consumo de ingredientes y la entrega del resultado. Se conservan el número de fabricaciones, recetas únicas, productos únicos y categorías practicadas.
- **Combate:** `CombatSystem` registra el impacto únicamente después de que `CombatDamage` devuelve daño efectivo positivo y sólo cuando el atacante es el jugador activo. Incluye melee, armas y proyectiles. Los contactos sin daño, ataques rechazados y acciones de NPC/IA no cuentan como práctica del jugador.
- **Persistencia:** ambos registros se agregan bajo `world_state.flags.progresion_evidencias_v1` y usan el guardado agrupado de GameState. No crean escrituras independientes ni duplican el inventario.
- **Sin XP:** estos contadores son evidencias para requisitos concretos; todavía no asignan puntos, niveles ni efectos de habilidades.
- **Sin canon nuevo:** no se cambió Supabase ni se inventaron recetas, armas o balance.

Contrato de regresión ampliado: `tests/progression/test_player_progression_evidence.tscn`. Comprueba fabricación repetida, recetas/productos únicos, rechazo de datos incompletos, impactos con daño efectivo y rechazo de impactos con daño cero.


## Tercera capa técnica: evaluador genérico de nodos

Se añadió `DomainSkillTreeEvaluator`, que recibe nodos procedentes del catálogo, un resumen de evidencias y el estado aprendido por partida. Evalúa:
- evidencias declarativas por ID estable;
- contadores mínimos de un dominio/campo;
- prerrequisitos entre nodos;
- visibilidad y estado aprendido.

Devuelve `desconocido`, `bloqueado`, `disponible` o `aprendido`, además de los requisitos que faltan. No crea definiciones, no persiste nodos, no asigna puntos y no ejecuta efectos.

Esto permite probar el motor antes de aprobar el catálogo. Los nodos reales, fuentes de aprendizaje y referencias de efectos siguen pendientes de diseño y aprobación explícita; no se añadieron datos locales ni se modificó Supabase.


## Cuarta capa técnica: aprendizaje validado y persistente

Se añadió `DomainSkillTreeStateService` y su fachada en `GameState`:

- El estado aprendido se guarda por partida en `flags.habilidades_dominios_v1.aprendidos`, separado de evidencias y de Dones.
- Cada registro conserva el dominio y la fecha Unix de aprendizaje.
- Para aprender, el servicio exige que el ID exista en el catálogo recibido y que el evaluador lo marque como `disponible`.
- Si el nodo declara `fuente_aprendizaje`, también exige que el contexto de interacción coincida exactamente en tipo y referencia (por ejemplo, instructor y su ID).
- Un nodo bloqueado, oculto, desconocido o inexistente no modifica el guardado.
- Aprender un nodo por segunda vez es idempotente.
- `GameState.evaluar_arbol_habilidades(nodos)` combina catálogo, evidencias actuales y aprendizaje persistido.
- `GameState.aprender_habilidad(nodos, nodo_id)` valida y solicita el guardado agrupado sólo cuando hay un aprendizaje nuevo.

El servicio no concede efectos: las futuras capacidades seguirán ejecutándose desde sus sistemas propietarios. Tampoco incluye nodos de ejemplo en runtime ni realiza llamadas a Supabase. Las definiciones deben proceder del catálogo aprobado.

- El contrato de pruebas verifica fuentes ausentes, fuentes con tipo incorrecto y una fuente válida.


## Quinta capa técnica: entrada de catálogo desde WorldData

Se preparó la lectura opcional de `habilidades_dominios_game` desde el snapshot de mundo:

- `WorldDataService.obtener_habilidades_dominios_game()` devuelve copias defensivas de las definiciones.
- Se ignoran registros sin `id`, sin `dominio_id` y IDs duplicados, manteniendo el orden original de los registros válidos.
- El validador del snapshot reconoce el nuevo campo como catálogo opcional y exige que sea un array cuando está presente.
- `GameState.obtener_catalogo_habilidades_dominios()` y `evaluar_arbol_habilidades()` usan esa fuente cuando el llamador no proporciona nodos.
- Si el snapshot todavía no contiene el campo, el catálogo queda vacío y no se habilita ningún aprendizaje. No hay nodos de respaldo locales.

Esto deja preparado el transporte sin crear tablas, filas, migraciones ni cambios canónicos en Supabase. Para activar contenido real, el catálogo debe incorporarse al snapshot desde la fuente aprobada.


## Interfaz inicial del árbol

La pestaña `Habilidades` del inventario usa el catálogo que entrega `WorldData` y el estado evaluado por `GameState`:

- Las ramas se generan únicamente a partir de dominios con nodos visibles o ya aprendidos.
- Cada nodo muestra su estado y se ordena por profundidad de prerrequisitos y orden visual del catálogo.
- Los conectores de rama reflejan las relaciones de prerrequisito declaradas en los nodos.
- El panel de detalle expone descripción, requisitos faltantes, efecto descriptivo y fuente de aprendizaje.
- Los nodos autónomos disponibles pueden aprenderse desde el panel; los que requieren instructor u otra fuente quedan bloqueados para aprendizaje directo.
- Si el catálogo no está publicado, se informa que no hay contenido y no se crean ramas de ejemplo.

Esta primera interfaz es una lista de ramas conectadas, no un editor libre de nodos ni un grafo de posiciones manuales. Los efectos siguen sin ejecutarse desde la UI: cada habilidad necesitará enlazarse a la implementación del sistema propietario antes de publicarse.

## Interfaz técnica integrada

La pestaña **Habilidades** ya está integrada en el inventario del jugador y consume el catálogo de WorldDataService mediante GameState. Presenta ramas por dominio, nodos conectados por prerrequisitos, estado, descripción, evidencias pendientes, efecto declarado y fuente de aprendizaje.

- No contiene nodos locales de ejemplo ni crea dominios por su cuenta.
- Si el catálogo está vacío, explica que aún no hay habilidades publicadas.
- Si sólo existen nodos reservados, mantiene las ramas ocultas y muestra un estado informativo.
- Los nodos que exigen instructor/libro/lugar no pueden aprenderse desde el inventario sin aportar el contexto de esa fuente.
- El aprendizaje autónomo usa el método de GameState y el estado local de partida.
- El panel no ejecuta efectos de gameplay. El efecto de cada nodo debe conectarse al sistema propietario correspondiente antes de publicar ese nodo.

La interfaz se implementó antes de poblar el catálogo para poder probar navegación, visibilidad y requisitos sin alterar el canon. La siguiente etapa técnica es validar y enrutar efectos concretos hacia los sistemas existentes; después se proponen nodos y se solicita aprobación antes de migrar el catálogo a Supabase.
## Primer efecto de gameplay conectado

Se integró el efecto `desbloquear_receta` para el dominio de Oficios:

- El nodo declara `efecto_tipo = desbloquear_receta` y `efecto_referencia = <id de receta>`.
- GameState prepara aprendizaje y efecto sobre una copia de flags y confirma ambos juntos; si el efecto no está soportado, no guarda el aprendizaje.
- CraftingUI oculta únicamente las recetas que declaran explícitamente `propiedades.requiere_habilidad = true` hasta que se desbloquee su ID.
- Las recetas existentes que no declaran ese requisito siguen disponibles como antes.
- El efecto es idempotente y persiste dentro del guardado local de la partida.
- Los tipos de efecto sin manejador siguen bloqueados en la interfaz y no pueden aprenderse.

Esto habilita una primera consecuencia real sin modificar recetas ni añadir nodos al catálogo. La siguiente integración debe añadir un efecto sólo cuando exista un sistema propietario y un contrato de prueba que demuestre su resultado.