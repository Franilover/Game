# Reorganización propuesta — ramas de habilidades

**Estado:** propuesta de diseño; no modifica el catálogo publicado en Supabase.  
**Objetivo:** que cada rama principal nombre una disciplina reconocible, con especializaciones internas claras y habilidades que representen capacidades distintas.  
**Regla de autoridad:** los cambios del catálogo jugable requieren aprobación explícita y después se realizan en Supabase mediante una migración revisable.

## Diagnóstico del catálogo actual

El catálogo publicado tiene cinco dominios y dos habilidades por dominio:

| Dominio actual | Habilidades publicadas | Problema de identidad |
|---|---|---|
| Exploración | Lectura del terreno; Rutas seguras | Nombre claro y coherente |
| Investigación | Observación sistemática; Estudio comparado | El nombre describe un método, pero deja fuera la identidad de las ciencias de Oris |
| Artes y técnicas | Técnica de recetas; Procesamiento especializado | Mezcla creación, transformación y oficios concretos bajo un nombre abstracto |
| Combate y defensa | Lectura de amenazas; Técnica de arma | Une enfrentamiento y protección, que pueden crecer como disciplinas distintas |
| Influencia | Lectura social; Negociación | Es demasiado abstracto y mezcla trato interpersonal con actividad comercial |

No conviene multiplicar ramas solo para que la lista parezca grande. Una rama principal debe tener suficiente profundidad, acciones propias y evidencia de progreso.

## Estructura principal recomendada

La propuesta pasa de cinco a seis disciplinas principales:

| Orden | Rama propuesta | Qué desarrolla | Especializaciones |
|---:|---|---|---|
| 1 | **Exploración** | Conocer y recorrer el territorio | Orientación, cartografía, rastreo, reconocimiento, expediciones |
| 2 | **Ciencias** | Obtener conocimiento mediante observación, estudio y experimentación | Naturalismo, ciencias de Oris, métodos de campo, análisis y documentación |
| 3 | **Oficios** | Transformar materiales y dominar procedimientos prácticos | Forja y metalurgia, herbolaria, carpintería, cocina y conservación, reparación y herramientas |
| 4 | **Combate** | Enfrentar amenazas mediante técnica y criterio | Armas, defensa, táctica, movilidad y lectura de enfrentamientos |
| 5 | **Supervivencia** | Prepararse y responder a las condiciones del entorno | Aprovisionamiento, campamento, gestión de recursos, prevención de riesgos y refugios |
| 6 | **Trato social** | Comprender a otras personas y construir acuerdos | Lectura social, persuasión, diplomacia, negociación y mediación |

### Límites entre disciplinas

- **Exploración / Supervivencia:** Exploración permite saber dónde ir y cómo reconocer el terreno. Supervivencia permite prepararse, mantenerse y responder a las condiciones del viaje. Una ruta conocida no concede automáticamente capacidad de sobrevivir a cualquier entorno.
- **Ciencias / Exploración:** descubrir un hábitat no equivale a comprenderlo. La primera registra el territorio; la segunda estudia evidencias, organismos y fenómenos.
- **Ciencias / Ciencias de Oris:** Naturalismo y Oris deben ser especializaciones separadas. Estudiar criaturas no otorga conocimiento automático de TASI, partículas, IUMs ni fenómenos Oris.
- **Oficios / Comercio:** Oficios transforma o produce bienes. Comercio intercambia, abastece, valora y organiza mercancías. Comprar o vender no debe aumentar una habilidad de fabricación.
- **Combate / Supervivencia:** Combate desarrolla respuestas ante un enfrentamiento. Supervivencia reduce riesgos de viaje y prepara recursos; no concede daño, licencias ni técnicas de arma.
- **Combate / licencias:** aprender una técnica nunca sustituye la licencia legal ni el entrenamiento requerido por el reino.
- **Trato social / autonomía NPC:** una habilidad puede habilitar mejores preguntas, argumentos o propuestas; no fuerza amistad, aceptación ni decisiones de un personaje.

## Ramas secundarias que podrían aparecer después

Estas áreas no se agregan como ramas principales todavía. Se convierten en dominios independientes únicamente cuando existan suficientes acciones jugables y evidencia verificable.

### Comercio

Posible rama futura si el jugador puede desarrollar una actividad comercial propia y el juego ofrece mecánicas específicas para ello:

- Evaluación de mercancías y calidades conocidas.
- Abastecimiento y gestión de existencias.
- Contratos, encargos y acuerdos de intercambio.
- Logística y rutas de suministro.
- Gestión de un puesto o negocio propio.

Por ahora, **negociación** pertenece a Trato social. Las transacciones normales no deben contar como dominio de Comercio por sí solas.

### Construcción

Posible rama futura si el jugador puede construir, ampliar y mantener estructuras con decisiones propias:

- Diseño y planificación de espacios.
- Carpintería estructural.
- Albañilería y materiales de construcción.
- Reparación y mantenimiento de edificios.

Mientras la construcción no tenga un ciclo jugable propio, sus técnicas pueden permanecer dentro de Oficios.

### Liderazgo

No se recomienda como rama inicial. Solo tendría sentido cuando el jugador pueda dirigir grupos, coordinar expediciones, asignar tareas o asumir responsabilidades reales. La reputación o la relación con NPCs por sí solas no justifican esta disciplina.

## Traslado de las diez habilidades actuales

Este mapeo conserva la intención de cada habilidad. No cambia IDs, dominio ni datos de Supabase; es una guía para una futura migración aprobada.

| Habilidad publicada | Rama propuesta | Ajuste de enfoque |
|---|---|---|
| Lectura del terreno | Exploración | Mantener |
| Rutas seguras | Exploración | Mantener; requiere historial de rutas completadas |
| Observación sistemática | Ciencias | Mantener como método científico de campo |
| Estudio comparado | Ciencias | Mantener; comparar únicamente rasgos registrados |
| Técnica de recetas | Oficios | Especializar después por proceso o disciplina; no desbloquear recetas sin vínculo canónico real |
| Procesamiento especializado | Oficios | Precisar qué estación y operación concreta habilita |
| Lectura de amenazas | Combate | Centrarla en reconocer señales y patrones de un enfrentamiento |
| Técnica de arma | Combate | Mantener; respetar licencias y habilitar una técnica concreta |
| Lectura social | Trato social | Mantener; interpretar información ya revelada |
| Negociación | Trato social | Mantener como capacidad interpersonal; separar de una futura rama de Comercio |

**Supervivencia** comienza sin habilidades publicadas. Antes de crear nodos, deben existir acciones reales de preparación, campamento, aprovisionamiento o respuesta ambiental y un registro de evidencias atribuible al jugador.

## Estructura de progresión dentro de cada rama

Cada disciplina debe tener tres capas, sin convertirlas en niveles globales:

1. **Fundamentos:** capacidades transversales y observables que habilitan prácticas iniciales.
2. **Especialización:** líneas concretas que profundizan en una actividad, como Cartografía, Naturalismo, Forja o Defensa.
3. **Dominio aplicado:** técnicas avanzadas que requieren evidencia variada, una fuente de aprendizaje válida y una situación de uso real.

Los nombres de especializaciones son agrupaciones de diseño. No deben aparecer como botones o nodos hasta que tengan habilidades publicadas y funcionales.

## Reglas para aceptar una nueva rama

Una rama nueva debe cumplir todo lo siguiente:

- Tener al menos tres habilidades candidatas con efectos diferentes y verificables.
- Tener evidencia generada por acciones del jugador, no por simulaciones de NPC.
- Tener una fuente de aprendizaje que exista en el mundo o una regla explícita de aprendizaje autónomo.
- No duplicar acciones ni efectos de otra rama.
- No sustituir sistemas autoritativos como licencias, Dones, recetas, inventario, relaciones o economía.
- Poder crecer con especializaciones sin convertirse en una lista de profesiones.

Si no cumple estas condiciones, debe ser una especialización de una rama existente.

## Orden de implementación recomendado

1. Aprobar los nombres y límites de las seis disciplinas.
2. Mantener el catálogo actual intacto hasta aprobar el cambio; no renombrar filas ni IDs en caliente.
3. Diseñar acciones y evidencia de Supervivencia antes de publicar habilidades en esa rama.
4. Precisar los efectos de las diez habilidades actuales y sus fuentes reales.
5. Integrar y probar una habilidad funcional por rama antes de ampliar el catálogo.
6. Evaluar Comercio, Construcción y Liderazgo cuando existan ciclos jugables propios.

## Decisión pendiente

La propuesta recomendada es **Exploración, Ciencias, Oficios, Combate, Supervivencia y Trato social**. Comercio, Construcción y Liderazgo quedan como posibles disciplinas futuras condicionadas a mecánicas reales.

No se han realizado cambios en Supabase ni en los nombres visibles del juego.
