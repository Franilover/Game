# Garlia — Sistema de dones

**Estado:** especificación aprobada e implementación inicial aplicada; pruebas integradas en curso  
**Fecha:** 2026-12-01  
**Fuente canónica:** Supabase  
**Ejecución:** Godot 4.7.2  
**Alcance:** tipos de magia, catálogo, aprendizaje, asignación, activación, costes, objetivos, canalización, efectos y administración.

> Este documento registra las reglas aprobadas y el estado real de implementación. No introduce Dones, elementos, Oris, Pactos ni contenido de lore nuevo.

## 1. Principios

1. Supabase es la fuente de verdad del catálogo, definiciones, requisitos, aprendizaje y asignaciones.
2. Godot interpreta y ejecuta las definiciones recibidas; no inventa reglas canónicas que deban proceder del catálogo.
3. Supabase nunca entrega código ejecutable. Solo identificadores de comportamientos reconocidos y parámetros validados.
4. Los comportamientos especiales deben estar implementados en Godot.
5. Una modificación publicada del catálogo afecta globalmente a todas las partidas.
6. El aprendizaje y las asignaciones pertenecen al personaje y no al catálogo global.
7. El estado temporal de ejecución pertenece a la partida.
8. Se reutilizarán sistemas existentes cuando sus responsabilidades y contratos sean compatibles.
9. No se creará un sistema de guardado paralelo.
10. Ninguna migración o modificación de canon se ejecutará sin aprobación explícita.

## 2. Tipos de magia y categorías

Los cuatro tipos definidos son:
- Elementales.
- Oris.
- Vacío.
- Pactos.

Solo puede estar activo un tipo a la vez. Al cambiar de tipo se bloquean nuevas activaciones del tipo anterior. Los efectos ya aplicados continúan según sus propias reglas.

Cada tipo tendrá sus categorías correspondientes. Una categoría podrá representar un elemento, un Oris u otra categoría propia del tipo.

Cambiar de elemento, Oris o categoría durante una preparación o canalización se configura por don.

## 3. Espacios y asignaciones

Cada categoría dispone de tres espacios independientes.

Reglas acordadas:
- Solo se asignan dones aprendidos y habilitados.
- Un don no puede ocupar dos espacios de la misma categoría.
- Los espacios pueden quedar vacíos.
- Reasignar no elimina el aprendizaje.
- Cambiar de categoría conserva las asignaciones anteriores.
- Desaprender libera automáticamente el espacio.
- Deshabilitar un don impide ejecutarlo, pero no borra su aprendizaje ni su configuración.
- El cooldown pertenece al don, no al espacio ni a la categoría.

## 4. Controles implementados

| Entrada | Acción |
|---|---|
| CTRL + R | Seleccionar tipo de magia |
| R | Seleccionar elemento, Oris o categoría |
| CTRL + 1 / 2 / 3 | Editar el espacio correspondiente |
| 1 / 2 / 3 | Ejecutar el don asignado |
| CTRL + X | Abrir el selector general de los tres espacios |

Los controles se procesan desde `GameplayInputRouter`. El router bloquea la entrada cuando el inventario o una interfaz modal está abierta; el clic izquierdo selecciona el objetivo manual pendiente.

## 5. Estructura funcional de un don

Una definición puede incluir los siguientes bloques. Los campos se vuelven obligatorios solo cuando la modalidad o el efecto los necesita.

### Identidad
- Identificador único estable.
- Nombre y descripción.
- Icono.
- Tipo y categoría asociados.
- Estado administrativo.
- Versión de definición.

### Activación
- Modalidad: instantánea, dirigida, direccional, área, canalizada o preparada con confirmación.
- Tiempo de preparación.
- Duración máxima de canalización.
- Intervalo entre pulsos.
- Primer pulso inmediato o diferido.
- Cantidad máxima de pulsos.
- Selección de objetivos.
- Reglas de cambio de objetivo.
- Interrupciones.

### Recursos
- Modelo de coste.
- Coste inicial, total o por pulso.
- Reserva y consumo.
- Cooldown.

### Composición
- Efectos reutilizables y sus parámetros.
- Orden de aplicación.
- Comportamiento especial opcional registrado en Godot.

### Persistencia
- Duración de los efectos.
- Política de repetición.
- Instancias máximas configurables: por objetivo por defecto o globales.
- Compatibilidades e incompatibilidades.
- Condiciones de finalización.

### Aprendizaje y visibilidad
- Requisitos.
- Visibilidad de la existencia del don.
- Visibilidad de los requisitos.
- Configuración de descubrimiento.

## 6. Composición de efectos

Los dones comunes se construyen combinando efectos reutilizables. Los dones especiales pueden utilizar un comportamiento propio ya implementado en Godot.

El editor visual deberá permitir:
1. Seleccionar una familia de efectos.
2. Elegir un efecto registrado.
3. Configurar parámetros dentro de rangos validados.
4. Definir objetivo y duración cuando corresponda.
5. Establecer orden de aplicación.
6. Configurar persistencia, repetición y compatibilidad.

Familias técnicas candidatas (no son canon ni catálogo aprobado): daño, curación, protección, movimiento, estados, zonas, interacción, modificación del entorno y creación de entidades.

Un efecto es una definición reutilizable. Una instancia es una aplicación concreta de ese efecto en el mundo o sobre un objetivo. Cada instancia debe identificar el don que la originó.

## 7. Condiciones de ejecución

Las condiciones se podrán combinar mediante grupos Y/O.

Familias técnicas previstas:
- Recursos.
- Estado del personaje.
- Objetivo.
- Distancia.
- Mundo.
- Equipamiento.
- Cooldown.
- Efectos activos.

Si una condición falla:
- El don no se ejecuta.
- No se consume Eterium.
- No comienza cooldown.
- El espacio muestra el motivo.
- El feedback no bloquea el movimiento del jugador.

## 8. Costes y Eterium

El Eterium se reserva al iniciar la operación correspondiente y se consume cuando la aplicación se completa. Si se cancela antes de completarse, se libera la reserva pendiente.

El modelo de coste es configurable por don:
- **Total:** reserva el coste total al comenzar.
- **Por pulso:** cada aplicación reserva y consume su propio coste.
- **Híbrido:** combina coste inicial y coste por pulso.

El coste total se distribuye exactamente entre pulsos mediante cociente y resto; los pulsos iniciales reciben las unidades sobrantes.

Si falta Eterium para continuar una canalización:
1. Se cancela inmediatamente.
2. Los pulsos ya completados conservan sus efectos y costes.
3. Se liberan las reservas pendientes.
4. No se ejecutan más pulsos.
5. No se aplica el pulso que no pudo pagarse.

El cooldown comienza al completar correctamente una acción. Una canalización interrumpida tras uno o más pulsos completados aplica el cooldown completo; si no alcanzó a completar ningún pulso, no aplica cooldown.

## 9. Canalización y pulsos

Una canalización puede aplicar efectos repetidamente mientras se mantiene activa.

- **Canalización:** periodo de acción mantenida.
- **Pulso:** aplicación individual de uno o varios efectos.

Cada don puede configurar:
- Primer pulso inmediato o después del primer intervalo.
- Intervalo entre pulsos.
- Cantidad máxima de pulsos.
- Duración máxima.
- Modelo de coste.
- Interrupciones.
- Comportamiento al cambiar de tipo o categoría.
- Comportamiento ante pérdida del objetivo.

Cada pulso debe validar recursos, condiciones y objetivos antes de aplicar sus efectos.

El coste pendiente se libera al cancelar. Los pulsos ya completados no se revierten automáticamente.

## 10. Objetivos

La selección es configurable por don:
- Automática.
- Manual.

La configuración podrá establecer filtros de tipo de entidad, alcance, estado, compatibilidad, prioridades y exclusiones.

Cada don puede definir:
- Si conserva el objetivo inicial.
- Si permite cambiarlo durante la preparación.
- Si cambiarlo reinicia la preparación.
- Qué ocurre si desaparece o deja de ser válido.
- Si busca automáticamente otro objetivo.

El objetivo se valida nuevamente justo antes de aplicar cada efecto o pulso.

## 11. Interrupciones

Las interrupciones son configurables por don.

Eventos contemplados:
- Recibir daño.
- Moverse.
- Cambiar tipo de magia.
- Cambiar elemento, Oris o categoría.
- Perder el objetivo.
- Perder condiciones necesarias.
- Cancelación manual.

Cada don define qué eventos interrumpen su preparación o canalización.

Si la acción se interrumpe antes de aplicar un efecto, se libera la reserva pendiente y no se inicia cooldown. Los efectos ya aplicados permanecen según sus propias reglas.

Debe distinguirse entre preparación, canalización, pulsos completados y efectos persistentes. Interrumpir una canalización no equivale a deshacer los pulsos anteriores.

## 12. Áreas

El comportamiento del área es configurable por don. Modalidades candidatas:
- Fija al iniciar.
- Fija al completar.
- Centrada en el personaje.
- Centrada en el objetivo.
- Dinámica.

Cuando corresponda, la definición podrá incluir forma, radio, duración y reglas de actualización.

## 13. Efectos persistentes y simultáneos

Los efectos persistentes pueden coexistir, con incompatibilidades configurables por don.

Políticas de repetición previstas:
- Reemplazar.
- Acumular.
- Renovar duración.
- Permitir coexistencia.

Cada instancia mantiene su propio identificador, origen, objetivo cuando corresponda, parámetros y temporizador.

El límite está cerrado: por objetivo por defecto, con alcance global configurable; el máximo se configura por Don.

## 14. Cooldown

El cooldown pertenece al don:
- Moverlo entre espacios no reinicia el cooldown.
- Cambiar de categoría no lo reinicia.
- No se puede eludir moviendo la asignación.
- Comienza al completar correctamente la acción.

Los cooldowns persisten como timestamps Unix de finalización en el guardado local y siguen transcurriendo mientras el juego está cerrado.

## 15. Aprendizaje y descubrimiento

Por ahora, solo Admin puede conceder o retirar dones. Las acciones afectan al personaje actualmente jugado.

Se admitirán requisitos para futuras mecánicas de progresión. Cumplirlos no concede el don automáticamente mientras el aprendizaje siga restringido a Admin.

Estados funcionales previstos:
- No descubierto.
- Descubierto.
- Requisitos cumplidos.
- Aprendido.
- Retirado.

La visibilidad se configura individualmente por don:
- Existencia: pública, descubrible u oculta.
- Requisitos: públicos, parciales o privados.

Retirar un don libera su espacio, pero no elimina su definición. Deshabilitar no equivale a desaprender. Un cambio de requisitos no retira automáticamente dones ya aprendidos.

El historial administrativo es obligatorio: el catálogo y sus composiciones se registran en `dones_catalogo_auditoria`; las concesiones y retiradas se registran en `dones_auditoria`.

## 16. Editor de Admin

La administración de dones se integrará como subpestaña dentro de Admin en el inventario, reutilizando la estructura visual existente.

La primera versión se integra en Inventario > Admin > Dones y navega tipo → categoría → Dones.

Acciones disponibles:
- Crear y editar categorías.
- Crear y editar definiciones.
- Configurar composición, activación, coste, condiciones, objetivos, interrupciones, persistencia y requisitos.
- Validar, publicar, deshabilitar y archivar.
- Conceder o retirar el Don al personaje actual.
- Consultar el historial de cambios del Don.

Estados disponibles: borrador, validado, publicado, deshabilitado y archivado. Validar no publica; publicar no significa que el personaje haya aprendido el Don.

## 17. Publicación y versiones

Las modificaciones publicadas afectan globalmente a todas las partidas.

Regla implementada: una acción ya iniciada conserva una instantánea de la definición con la que comenzó; las nuevas activaciones usan la última definición publicada.

Se necesita versionar las definiciones y planificar migraciones para cambios incompatibles. No se conservará una copia independiente del catálogo por personaje.

## 18. Cierre de partida

Al cerrar la partida:
- Se cancelan preparaciones y canalizaciones.
- Se liberan las reservas pendientes.
- Se eliminan los efectos temporales activos.
- No se restauran esos efectos al cargar nuevamente.

Los cooldowns permanecen en el guardado local y siguen contando mientras la aplicación está cerrada.

## 19. Seguridad y sincronización

- Supabase verifica los permisos administrativos.
- El cliente no puede concederse dones ni modificar el catálogo mediante peticiones manipuladas.
- Las asignaciones solo pueden referenciar dones aprendidos y habilitados.
- Las definiciones y parámetros se validan antes de ejecutarse.
- Godot rechaza comportamientos desconocidos o incompatibles.
- Los datos de catálogo se cargan mediante repositorios/servicios y el transporte compartido existente.

## 20. Arquitectura conceptual de Godot

Responsabilidades candidatas:
- Catálogo y validación de definiciones.
- Loadout y asignaciones.
- Activación.
- Condiciones.
- Selección de objetivos.
- Interrupciones.
- Efectos e instancias.
- Cooldowns.
- Feedback.

No implica crear un script por cada responsabilidad: la división final debe respetar las reglas de ingeniería del proyecto y evitar abstracciones innecesarias.

La interfaz no decide por sí sola si un don puede ejecutarse. La validación pertenece al sistema central de ejecución.

## 21. Guardado

- Cada personaje creado tiene un UUID v4 estable en `flags.personaje.personaje_instancia_id`.
- Las partidas antiguas reciben el UUID mediante una migración local idempotente.
- El UUID es independiente de `auth.uid()` y `active_save_id`.
- Supabase registra el personaje y vincula su propietario a `auth.uid()`.
- Aprendizaje y asignaciones se guardan en Supabase por UUID de personaje.
- Los cooldowns se guardan en el guardado local como fecha/hora Unix de finalización. Siguen transcurriendo mientras el juego está cerrado.
- Las preparaciones y canalizaciones se cancelan al cerrar. Las reservas de Eterium pendientes se devuelven antes del guardado final.
- Los efectos temporales se eliminan al cerrar o suspender la aplicación; no se restauran al cargar.

## 22. Criterios de aceptación

1. No se ejecutan dones no aprendidos o deshabilitados.
2. No se duplica un don en dos espacios de la misma categoría.
3. Cambiar de categoría conserva asignaciones.
4. Mover un don no reinicia su cooldown.
5. Fallar una condición no consume Eterium ni cooldown.
6. Las reservas se liberan ante interrupciones.
7. Los pulsos completados conservan sus efectos.
8. La falta de Eterium cancela la canalización.
9. Los efectos persistentes respetan compatibilidades y reglas de repetición.
10. Los cambios publicados afectan globalmente a nuevas activaciones de todas las partidas.
11. Cerrar la partida cancela acciones y elimina efectos temporales.
12. Ningún comportamiento desconocido se ejecuta.
13. Los permisos administrativos se comprueban en Supabase.
14. El sistema no degrada el rendimiento ni rompe la recuperación de partidas.

## 23. Decisiones cerradas

- Límite por defecto: 1 instancia para reemplazar/refrescar; 3 para apilar/coexistir, configurable hasta 20.
- Alcance del límite: por objetivo por defecto; también admite alcance global.
- El coste total se distribuye exactamente entre pulsos por cociente y resto. Los pulsos iniciales reciben las unidades sobrantes.
- El cooldown persiste mientras el juego está cerrado.
- La definición y composición del Don se copian al comenzar la activación. Los cambios publicados afectan a futuras activaciones.
- El historial administrativo es obligatorio para creación, edición, validación, publicación, deshabilitación, archivo y composición.
- Si una canalización se interrumpe después de completar uno o más pulsos, comienza el cooldown completo. Si no completó ningún pulso, no hay cooldown.
- Aprendizaje y loadout son remotos por personaje; los cooldowns permanecen en el guardado local.

## 24. Pendientes técnicos restantes

- Versionado y migración de cambios incompatibles en definiciones publicadas.
- Incorporar comportamientos especiales concretos a la allowlist cuando se implementen en Godot.
- Añadir nuevos efectos reutilizables al registro mediante migraciones revisadas.
- Ejecutar y aprobar la suite de Dones en Godot 4.7.2 y completar pruebas RLS con una cuenta Admin y una cuenta normal.


## 25. Implementación técnica inicial

### Supabase
- Catálogo canónico de cuatro tipos: Elementales, Oris, Vacío y Pactos.
- Categorías derivadas del catálogo canónico: 67 elementos y 10 Oris existentes.
- Registro de efectos con cuatro contratos iniciales: daño directo, curación directa, restauración de Eterium y escudo temporal.
- Catálogo visible mediante `dones_catalogo_visible`; los requisitos privados se redactan para jugadores y las definiciones ocultas solo aparecen a personajes que ya las aprendieron.
- Las escrituras del catálogo y su composición pasan por RPCs Admin auditadas. El cliente no puede escribir directamente esas tablas.
- Aprendizaje, retirada y asignaciones están protegidos por RLS y funciones que verifican propiedad del personaje.
- La allowlist de comportamientos especiales está creada y permanece vacía hasta que exista un handler real en Godot.

### Godot
- Autoloads `DonesRepository` y `DonesSystem`.
- Selector de tipos/categorías y editor de tres espacios.
- Barra rápida de tres espacios con nombre y cooldown.
- Activación instantánea, dirigida, direccional, de área, preparada y canalizada.
- Selección automática o manual de objetivo; los Garumis quedan excluidos de los objetivos de combate.
- Costes total, por pulso e híbrido; reserva y devolución de Eterium ante cancelaciones.
- Condiciones, interrupciones configurables, cooldown por Don y snapshot de definición al activar.
- Efectos temporales con reemplazar, apilar, refrescar duración y coexistir; se limpian al suspender/cerrar.
- Panel Admin en Inventario > Dones para categorías, definiciones, composición, publicación, concesión/retiro e historial.

### Efectos iniciales
- `danio_directo`: usa el resolvedor de combate existente.
- `curacion_directa`: restaura salud de un objetivo o del jugador.
- `restaurar_eterium`: utiliza el coordinador vital del jugador.
- `escudo_temporal`: reduce daño recibido durante un intervalo y aplica las políticas de instancias.

No se insertaron Dones de contenido en el catálogo. El Admin puede crear y publicar los primeros desde el panel; el runtime solo ejecuta definiciones publicadas y efectos registrados.


## 26. Correcciones de integración — 2026-12-01

- La creación de categorías usa `admin_crear_categoria_don_v1`, con validación Admin, registro de auditoría y sin permisos de escritura directa del cliente sobre `dones_categorias`.
- El efecto `escudo_temporal` modifica el daño real recibido por entidades y por jugadores con vida/Eterium compartidos.
- El alcance global de los efectos temporales se conserva aunque desaparezca el objetivo original.
- Las canalizaciones respetan `activacion.duracion_maxima_s`; al agotarse, finalizan con cooldown si hubo pulsos y cancelan sin cooldown si no hubo ninguno.
- La prueba de runtime ahora incluye daño real reducido y un escudo global aplicado a otra entidad.
- La prueba dedicada `DonesRuntimeContract` pasó en Godot 4.7 headless, con importación y compilación correctas; incluye daño real mitigado y alcance global entre entidades.
- La suite general terminó fallando en `test_expedition_travel_contract` por nodos de escena ausentes (`ExpeditionEntrance` y `casa_vacia_05` en Torres). Los pasos posteriores, incluidos otros tests de combate, quedaron omitidos. Este fallo no ocurrió en la prueba de Dones.
- Falta la validación manual dentro del editor/juego y las pruebas RLS con cuentas Admin y normal.
