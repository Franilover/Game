# Propuesta de catálogo — habilidades por dominios

**Estado:** cinco ramas y diez habilidades iniciales publicadas en el catálogo de prueba. Sus requisitos ya se evalúan; los efectos jugables siguen en integración.  
**Autoridad:** el catálogo de habilidades vive en Supabase; el runtime no crea definiciones locales.  
**Objetivo:** convertir acciones ya realizadas por el jugador en conocimiento y capacidades concretas, sin XP global ni niveles arbitrarios.

## Reglas que gobiernan el catálogo

1. Una habilidad debe cambiar una posibilidad real del juego. Una descripción bonita o un porcentaje sin consumidor no cuenta como efecto.
2. La evidencia procede de acciones confirmadas del jugador. No cuentan intentos, acciones de NPC/IA, distribución potencial de criaturas ni repeticiones infinitas de una misma acción.
3. Los descubrimientos y la práctica son evidencias; no son puntos que se gasten.
4. Aprender puede requerir una fuente del mundo (libro, instructor, edificio, estación o hallazgo). La fuente debe existir y validarse en runtime.
5. Las licencias siguen siendo autoridad del sistema de licencias; los Dones siguen siendo autoridad de DonesSystemService; recetas e inventario siguen siendo autoridad de sus sistemas.
6. No se bloquea la historia principal ni se exige completar todas las ramas.
7. Los IDs de este documento son identificadores de propuesta, no IDs canónicos publicados.

## Dominios propuestos

| Dominio | Propósito | Evidencia disponible | Estado |
|---|---|---|---|
| **Exploración** | Reconocer el territorio, orientarse, rastrear y preparar expediciones | Biomas, ecosistemas, hábitats, tiles y hitos de expedición | Fuente disponible; efectos por integrar |
| **Investigación** | Observar, estudiar, comparar y comprender fenómenos naturales y Oris | Avistamientos, estudios y diario de campo | Fuente disponible para criaturas; Oris requiere evidencia experimental propia |
| **Artes y técnicas** *(antes: Oficios)* | Dominar materiales, herramientas y procesos de transformación | Recetas, productos y categorías fabricadas con éxito | Fuente disponible |
| **Combate y defensa** | Desarrollar técnicas, lectura de amenazas, protección y táctica | Impactos efectivos y armas usadas por el jugador | Fuente parcial; no equivale a dominio técnico |
| **Influencia** *(antes: Relaciones y comercio)* | Comprender a las personas, negociar, persuadir y construir redes de intercambio | Transacciones y hechos sociales existentes | Reservado: falta una fuente de evidencia exclusiva del jugador |

## Inspiración de otros RPG y nueva identidad de las ramas

La estructura toma ideas de dos enfoques:

- **D&D:** habilidades concretas como Supervivencia, Investigación, Perspicacia, Persuasión, Intimidación, Naturaleza y Medicina. Cada una sirve para resolver situaciones distintas; no son clases ni profesiones completas.
- **Pathfinder 2e:** las competencias pueden habilitar acciones especializadas. Sus actividades de exploración —investigar, rastrear, orientarse, evitar ser detectado, explorar con cautela— muestran cómo una habilidad puede cambiar lo que el jugador hace durante el viaje.

Garlia no copiará sus listas ni sus tiradas. Se adapta el principio: las ramas representan campos de dominio y cada nodo desbloquea una acción, método, lectura o interacción verificable.

### Nombres recomendados

| Nombre visible | Qué abarca | Especializaciones posibles |
|---|---|---|
| **Exploración** | Territorio y desplazamiento fuera de asentamientos | Cartografía, rastreo, orientación, supervivencia, expediciones |
| **Investigación** | Conocimiento obtenido mediante observación y método | Naturalismo, anatomía y comportamiento, ciencias de Oris, análisis de fenómenos, documentación |
| **Artes y técnicas** | Transformar materiales y dominar procedimientos | Metalurgia y forja, herbolaria, carpintería, cocina y conservación, reparación y herramientas |
| **Combate y defensa** | Resolver amenazas y protegerse | Armas, defensa, movilidad, táctica y lectura de amenazas |
| **Influencia** | Interactuar con personas y sistemas sociales | Persuasión, diplomacia, intuición social, reputación, negociación y comercio |

**Por qué “Artes y técnicas”:** “Oficios” suena a lista de empleos. Esta rama debe representar el conocimiento práctico que comparten distintas actividades: reconocer materiales, preparar procesos, trabajar con herramientas, transformar recursos y reparar objetos. Los oficios concretos serían especializaciones internas, no ramas principales separadas.

**Por qué “Influencia”:** la rama no aumenta automáticamente la amistad ni fuerza a un NPC a aceptar algo. Representa capacidades del jugador: interpretar intenciones, argumentar, negociar condiciones, obtener información y construir acuerdos comerciales. La relación individual y la economía siguen teniendo sus propios sistemas.

### Principios de diseño para cada especialización

- **Exploración:** habilidades como Rastreador, Cartógrafo o Explorador metódico deben revelar información ganada por observación y mejorar la preparación de rutas, no descubrir todo el mapa automáticamente.
- **Investigación:** Naturalista y Ciencias de Oris deben ser líneas distinguibles. Estudiar una criatura no debe otorgar automáticamente conocimiento de TASI, partículas o IUMs.
- **Artes y técnicas:** una persona puede especializarse en Herbolaria sin ser automáticamente experta en Forja. Los nodos comunes deben ser fundamentos útiles y los avanzados depender de una práctica concreta.
- **Combate y defensa:** las técnicas deben respetar licencias y entrenamiento del reino. Aprender una técnica no concede permiso legal para usar un arma.
- **Influencia:** Persuasión, negociación, lectura social y comercio deben abrir opciones distintas. No deben convertirse en un multiplicador plano de precios o en control de voluntades.

## Habilidades iniciales publicadas

### Exploración y cartografía

| ID de propuesta | Habilidad | Requisitos candidatos | Fuente de aprendizaje | Efecto jugable propuesto | Estado técnico |
|---|---|---|---|---|---|
| `exploracion.lectura_del_terreno` | Lectura del terreno | Descubrir 2 hábitats distintos | Diario de campo o Centro de Expediciones | El mapa puede distinguir hábitats ya documentados de terreno solo recorrido; no revela zonas desconocidas | Efecto nuevo; requiere capa visual de mapa |
| `exploracion.rutas_seguras` | Rutas seguras | Registrar 2 hitos distintos de una expedición y regresar | Centro de Expediciones | Permite guardar y consultar rutas completadas como rutas conocidas, sin teletransporte | Efecto nuevo; requiere historial de expediciones completadas |

### Investigación naturalista y Oris

| ID de propuesta | Habilidad | Requisitos candidatos | Fuente de aprendizaje | Efecto jugable propuesto | Estado técnico |
|---|---|---|---|---|---|
| `investigacion.observacion_sistematica` | Observación sistemática | Avistar 3 criaturas distintas | Archivo, libro de ciencias o investigador habilitado | Habilita una ficha de observación estructurada para registrar rasgos vistos; no marca una criatura como estudiada automáticamente | Efecto nuevo; requiere acción y persistencia de observación |
| `investigacion.estudio_comparado` | Estudio comparado | Estudiar 2 criaturas distintas | Archivo o estación de investigación existente | Permite comparar en el diario únicamente rasgos realmente registrados en ambas fichas | Efecto nuevo; requiere datos comparables y UI |

**Límite Oris:** no se propone todavía una habilidad que otorgue comprensión de fenómenos TASI/IUM por acumular estudios de criaturas. Se necesita una fuente de evidencia específica de experimentos, instrumentos y resultados Oris antes de diseñar esa rama.

### Artes y técnicas

| ID de propuesta | Habilidad | Requisitos candidatos | Fuente de aprendizaje | Efecto jugable propuesto | Estado técnico |
|---|---|---|---|---|---|
| `oficios.tecnica_de_recetas` | Técnica de recetas | Fabricar con éxito 2 recetas distintas de una misma categoría | Taller o libro de oficio que exista en el mundo | Desbloquea una receta concreta que el catálogo canónico marque como dependiente de esta habilidad | Compatible con el efecto técnico `desbloquear_receta`; requiere que la receta y el nodo sean aprobados y vinculados |
| `oficios.procesamiento_especializado` | Procesamiento especializado | Fabricar 3 productos distintos y practicar 2 recetas de transformación | Herbolario o estación correspondiente | Habilita una operación de procesamiento concreta ya existente, no una bonificación genérica de rendimiento | Efecto por definir tras auditar las operaciones reales de cada estación |

No se debe publicar un nodo de receta sin una receta real con `propiedades.requiere_habilidad = true`, su ID canónico y un consumidor que respete el desbloqueo.

### Combate y defensa

| ID de propuesta | Habilidad | Requisitos candidatos | Fuente de aprendizaje | Efecto jugable propuesto | Estado técnico |
|---|---|---|---|---|---|
| `combate.lectura_de_amenazas` | Lectura de amenazas | Enfrentar criaturas distintas y sobrevivir a encuentros registrados | Instructor de guardia o manual existente | Muestra información de amenaza que el jugador haya observado; no revela estadísticas ocultas ni debilidades sin evidencia | Efecto nuevo; requiere registro de encuentros y UI |
| `combate.tecnica_de_arma` | Técnica de arma | Usar eficazmente un tipo de arma en encuentros distintos | Instructor autorizado | Habilita una técnica concreta del arma; nunca concede la licencia para portarla | Efecto nuevo; requiere definir técnica real y validar licencia por separado |

**Límite de balance:** no se proponen daño adicional, velocidad de ataque, críticos, reducción de daño ni regeneración. Primero se deben definir técnicas visibles y medibles que no contradigan el combate ni el sistema de licencias.

### Influencia

| ID | Habilidad | Requisito inicial | Efecto previsto | Estado |
|---|---|---|---|---|
| `influencia.lectura_social` | Lectura social | Una conversación significativa registrada por el jugador | Identificar información social que ya se haya revelado; no cambia la relación automáticamente | Evidencia y efecto pendientes |
| `influencia.negociacion` | Negociación | Tres negociaciones completadas por el jugador | Habilitar una interacción de negociación real, sin descuentos planos ni manipulación de NPC | Evidencia y efecto pendientes |

La rama está publicada para que su estructura ya exista en la interfaz. Permanece bloqueada porque aún no hay una fuente de evidencia exclusiva del jugador. La economía de NPC, salarios y transferencias nunca se cuentan como progreso del jugador.

## Reglas de aprendizaje y presentación

- Estados: desconocido, bloqueado, disponible y aprendido.
- Los nodos desconocidos no aparecen como contenido ya descubierto.
- Los nodos bloqueados explican qué evidencia concreta falta.
- Un nodo disponible solo puede aprenderse en su fuente declarada, salvo que se apruebe expresamente el aprendizaje autónomo.
- La interfaz no muestra XP, niveles globales ni puntos sin uso.
- Aprender un nodo es idempotente y queda guardado por partida.
- Los efectos se aplican atómicamente con el aprendizaje. Si el efecto no está implementado, el nodo no se puede aprender.
- Los requisitos se basan preferentemente en variedad y hechos únicos, no en repetir golpes o fabricar el mismo objeto muchas veces.

## Qué ya existe en el código y qué falta

| Pieza | Estado |
|---|---|
| Evidencias de exploración, avistamiento y estudio | Existe y se persiste en DiscoveryState |
| Hitos de expedición | Existe, pero falta un historial general robusto de expediciones completadas |
| Evidencias de fabricación confirmada | Existe; registra recetas, productos, categorías y fabricaciones |
| Evidencias de combate efectivo | Existe; registra impactos y armas, pero no encuentros/maestría |
| Evaluador de nodos, prerrequisitos y visibilidad | Existe |
| Estado aprendido por partida | Existe |
| Lectura de catálogo desde WorldData/Supabase snapshot | Existe; si el snapshot no trae registros, devuelve catálogo vacío |
| Efecto de desbloquear receta | Existe y tiene pruebas; todavía no hay un nodo publicado que lo consuma con una receta restringida real |
| Efectos de exploración, investigación, artes, combate e influencia | Pendientes de integración; los nodos se muestran como «En integración» y no se pueden aprender |
| Fuente de aprendizaje real desde instructores/libros/estaciones | Parcial; las 10 habilidades iniciales aún no declaran una fuente física |
| Catálogo de nodos | 10 habilidades publicadas en Supabase, organizadas en 5 dominios |

## Orden de trabajo recomendado

1. Cerrar e integrar un efecto jugable verificable por dominio; hasta entonces no permitir aprender nodos sin efecto.
2. Instrumentar evidencia exclusiva del jugador para Influencia, separada de las acciones autónomas de NPC.
3. Auditar las fuentes del mundo que actuarán como libros, instructores y estaciones; no inventar ubicaciones.
4. Probar una partida nueva y una existente, incluida persistencia de nodos aprendidos y compatibilidad de guardados.

## Decisiones pendientes

- Los cinco dominios y diez habilidades iniciales ya están publicados como catálogo de prueba.
- Los requisitos de las cuatro ramas con evidencia disponible se evalúan con datos reales; Influencia sigue sin fuente de evidencia del jugador.
- Los efectos jugables de los diez nodos y sus fuentes físicas de aprendizaje siguen pendientes.

La pestaña muestra las cinco ramas y diez habilidades del catálogo Supabase. Las habilidades sin efecto implementado aparecen como «En integración» y no pueden aprenderse todavía; no se simula un desbloqueo. El mensaje «Pestaña en proceso :P» queda únicamente como respaldo si el catálogo no llega.
