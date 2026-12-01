# Auditoría inicial — Sistema de dones Garlia

**Fecha:** 2026-11-30  
**Rama inspeccionada:** `work/design-and-architecture`  
**Proyecto Supabase:** `Franiloverart` (`ftdxthnizdosaaavjhah`)  
**Tipo de auditoría:** solo lectura  
**Cambios ejecutados:** ninguno

## 1. Resumen ejecutivo

Garlia ya contiene infraestructura importante de Oris, conjuraciones, preparación y coste de Eterium. No existe actualmente un catálogo de dones generales que cubra el diseño acordado. La implementación debe reutilizar los componentes compatibles sin convertir las conjuraciones Oris ni los movimientos de Garumis en el sistema nuevo.

Hallazgos principales:
1. Hay tablas existentes de magia, conjuraciones, órdenes de Eterium y ejecución de interacciones.
2. No se encontró una tabla pública cuyo nombre sea `dones` o `don`.
3. El catálogo `conjuraciones` está ligado a Oris y procesos; no equivale al catálogo general de dones.
4. El runtime de Eterium del jugador permite gastar y restaurar, pero no expone reserva/liberación de Eterium.
5. La pestaña Admin actual no incluye Dones.
6. Las partidas se guardan localmente en JSON; no se guardan en Supabase.
7. Existe una diferencia importante entre el historial remoto de migraciones y los archivos de migración presentes en la rama. No se debe crear una migración hasta reconciliarla.
8. La política RLS de `personaje_conjuraciones` requiere revisión antes de usar ese patrón para aprendizaje de dones.

## 2. Supabase — infraestructura encontrada

Proyecto activo:
- Nombre: Franiloverart.
- Ref: `ftdxthnizdosaaavjhah`.
- Región: `sa-east-1`.
- PostgreSQL: versión 17.6.1.063.

La inspección de tablas públicas devolvió 585 tablas. Todas las tablas relevantes revisadas tienen RLS habilitado.

### Tablas relevantes

| Tabla | Filas observadas | Uso/estructura observada |
|---|---:|---|
| `elementos` | 67 | Catálogo de elementos de Garlia |
| `oris` | 0 | Catálogo de Oris |
| `subsistemas_magia` | 0 | Subsistemas con canales, filtros y complementos JSONB |
| `conjuraciones` | 79 | Definiciones vinculadas a Oris y procesos |
| `personaje_conjuraciones` | 0 | Relación personaje/conjuración con campo `dominado` |
| `ordenes_eterium` | 0 | Órdenes con objetivo, personaje, coste, duración, preparación y referencias a conjuración/proceso |
| `interaccion_ejecuciones` | 0 | Registro de evaluación/aplicación/rechazo/error de interacciones |
| `eterium_reglas_juego_v1` | 0 | Parámetros de Eterium de runtime |
| `simulador_eterium_jugador` | 3 | Saldo de Eterium por perfil |

### Interpretación

- `conjuraciones` contiene campos como `oris_id`, `proceso_id`, `instruccion_eterium`, `instruccion_ium`, `requisitos_biologicos`, `efectos_observables`, `costo_eterium_calculado` y publicación.
- `ordenes_eterium` ya contempla `personaje_id`, `objetivo_tipo`, `objetivo_id`, `costo_eterium`, evaluación de coste, duración máxima, tasa de Eterium y referencias a ejecución, proceso y conjuración.
- `subsistemas_magia` es una estructura de subsistemas y configuración JSONB, no un catálogo completo de dones.
- Las tablas `garumi_movimientos`, `garumi_movimiento_elementos`, `garumi_movimientos_aprendidos` y sus relaciones pertenecen al dominio de Garumis. No deben reutilizarse para los dones del personaje.

## 3. RLS — observaciones de seguridad

Políticas observadas:

### `conjuraciones`
- `conjuraciones_admin_write`: escritura para `authenticated` con `is_admin()`.
- `conjuraciones_read_public`: lectura de filas publicadas.

### `personaje_conjuraciones`
- `personaje_conjuraciones_auth`: política `ALL` para `public` cuya condición observada es `auth.uid() IS NOT NULL`.

La condición de `personaje_conjuraciones` solo exige una sesión autenticada y no restringe la fila al personaje/perfil propietario. Debe considerarse demasiado amplia para copiarla al nuevo sistema. Antes de usar o ampliar esta tabla, revisar sus políticas, grants, vistas y funciones relacionadas. El aprendizaje nuevo deberá aplicar autorización administrativa en el servidor y restricciones de propiedad por personaje.

### `subsistemas_magia`
Hay políticas de administración y de propietario superpuestas, además de una política universal administrativa. No se debe copiar su patrón sin revisar la política efectiva y la función `is_admin()`.

## 4. Historial de migraciones

La consulta de historial remoto devolvió 3.095 migraciones. En la rama inspeccionada se encontraron 19 archivos dentro de `supabase/migrations/`.

Esta diferencia es un bloqueo para generar/aplicar migraciones nuevas: primero hay que reconciliar qué historial pertenece al proyecto remoto, qué migraciones están versionadas en el repositorio y cuál es el flujo de despliegue vigente. No ejecutar `apply_migration`, `db pull` ni crear archivos de migración hasta resolverlo.

El historial incluye migraciones históricas de `hechizos_dones`, `conjuros`, renombrados hacia `conjuraciones`, además de infraestructura de órdenes y coste de Eterium. Esto confirma que hubo iteraciones previas del dominio mágico y que hay que leerlas antes de diseñar nuevas tablas.

## 5. Godot — Admin

Archivo inspeccionado: `scripts/ui/admin_inventory.gd`.

Las pestañas actuales creadas por el panel son:
- Criaturas.
- Objetos.
- Aldeanos.
- Diálogos.
- Edificios.
- Tiempo.

No se encontró una pestaña Dones en este panel. El panel verifica el rol Admin desde la configuración del personaje, pero la comprobación visual del cliente no reemplaza RLS ni la autorización del servidor.

La futura subpestaña Dones debe integrarse sin duplicar el panel ni reemplazar el flujo existente.

## 6. Godot — SupabaseClient

Archivo inspeccionado: `scripts/infrastructure/supabase_client.gd`.

El cliente es el transporte compartido y ya carga catálogos y reglas como Eterium, especies, reglas de especie, relaciones ecológicas y reinos de juego. Expone solicitudes REST/RPC y señales de finalización.

No se encontró un repositorio/servicio de dones o conjuraciones en los scripts revisados. La integración debe añadir un adaptador de dominio que use el cliente compartido, no crear un HTTPRequest o transporte Supabase independiente dentro de la interfaz o gameplay.

## 7. Godot — Eterium

Archivos inspeccionados:
- `scripts/gameplay/player/player_eterium_runtime.gd`
- `scripts/gameplay/player/player_eterium_coordinator.gd`

El runtime del jugador expone operaciones como:
- Consultar Eterium actual y máximo.
- Gastar Eterium.
- Restaurar Eterium.
- Recuperación pasiva.
- Coste de carrera.
- Curación y absorción.

No se encontró una API de reserva y liberación de Eterium. El sistema de dones necesita ese contrato para poder reservar al iniciar, consumir al completar y liberar al cancelar sin modificar el saldo de manera inconsistente. Debe diseñarse encima del runtime actual, no crear una segunda barra o economía.

## 8. Guardado y recuperación

Archivos inspeccionados:
- `scripts/core/game_state.gd`
- `scripts/infrastructure/save_file_repository.gd`
- pruebas de contrato de guardado y restauración de Eterium.

Hechos observados:
- Las partidas normales se guardan en archivos JSON bajo `user://partidas/`.
- La versión actual del formato es 3.
- El autosave se solicita cada 10 segundos.
- El cierre de la aplicación espera el worker y realiza un guardado final síncrono.
- El repositorio usa archivo temporal y respaldo `.bak` para recuperación.
- El sistema valida el payload y conserva compatibilidad con saves legacy.

Implicación: el aprendizaje y las asignaciones necesitan un contrato claro de persistencia por personaje. El estado temporal (preparaciones, canalizaciones y efectos activos) se cancela al cerrar según la decisión de diseño. No se debe tocar el guardado hasta definir el contrato y añadir pruebas de roundtrip/migración.

## 9. Documentación de arquitectura existente

Se revisaron:
- `docs/architecture/ENGINEERING_RULES.md`
- `docs/architecture/SUPABASE_BOUNDARY.md`

Las reglas existentes refuerzan:
- Reutilizar antes de duplicar.
- Separar catálogo, runtime y presentación.
- Usar repositorios/servicios y transporte compartido.
- Tratar cachés locales como runtime cache, no como fuente de verdad.
- No romper contratos de guardado ni APIs.
- Mantener cambios pequeños y probados.

## 10. Arquitectura recomendada a partir de la auditoría

Sin aprobar todavía tablas ni código:

1. Catálogo de dones en Supabase, separado de `conjuraciones` si sus dominios no son equivalentes.
2. Relaciones de categoría y tipo de magia utilizando catálogos existentes solo cuando su semántica coincida.
3. Efectos y comportamientos identificados por claves estables y versiones.
4. Aprendizaje y asignaciones por personaje con RLS de propietario y escritura administrativa.
5. Repositorio de dones en Godot que use `SupabaseClient`.
6. Runtime de activación integrado con `PlayerEteriumRuntime`, añadiendo reserva/liberación como contrato explícito.
7. Estado temporal en memoria, cancelado al cerrar.
8. Persistencia de aprendizaje/asignaciones integrada con el esquema de guardado existente, sin duplicar el guardado local.

## 11. Bloqueos antes de implementar

- Reconciliar las 3.095 migraciones remotas con los 19 archivos de la rama.
- Revisar definiciones SQL históricas de conjuraciones, órdenes y resolución de Eterium.
- Revisar función `is_admin()`, grants y políticas RLS.
- Determinar el identificador real del personaje jugable y su relación con `personajes_game`, `personajes` y `perfiles`.
- Definir reserva/liberación de Eterium sin romper la fisiología compartida ni el runtime existente.
- Definir persistencia de aprendizaje y loadouts sin duplicar estado.

## 12. Alcance de esta auditoría

Esta auditoría fue de solo lectura. No se ejecutaron escrituras SQL, migraciones, cambios de archivos de juego, cambios de UI ni despliegues.


## 13. Funciones y contratos de Eterium revisados

Se inspeccionaron las definiciones de:
- `is_admin()`
- `get_eterium_runtime_v1()`
- `preparar_orden_eterium_v1(uuid)`
- `aplicar_consumo_eterium_orden_v1(uuid)`

Observaciones:
- `is_admin()` consulta `perfiles.rol` mediante `auth.uid()` y devuelve verdadero cuando el rol es `admin`. Está declarada `SECURITY DEFINER` y fija `search_path` a `public, pg_temp`.
- `get_eterium_runtime_v1()` también está declarada `SECURITY DEFINER`, fija `search_path` y devuelve reglas globales y organismos de Eterium. No se debe asumir que es una API adecuada para datos privados de personajes o dones.
- Las funciones de preparar y consumir órdenes existentes no están declaradas `SECURITY DEFINER` en las definiciones consultadas. Su flujo se centra en órdenes de Eterium, conciencia, Oris, preparación IUM y procesos.
- `aplicar_consumo_eterium_orden_v1` vuelve a validar disponibilidad y saldo bajo bloqueo de la fila de concentración antes de registrar consumo. Es una referencia útil para estudiar consistencia transaccional, pero no equivale al contrato de reserva por pulso que requieren los dones.
- Antes de reutilizar cualquier función `SECURITY DEFINER`, revisar ACL/EXECUTE, exposición por Data API, comprobación de identidad y autorización. No añadir funciones privilegiadas en `public` sin un diseño de seguridad específico.

## 14. Identidad del personaje jugable

Se observó:
- `perfiles.id` referencia `auth.users.id`.
- `personajes_game` tiene `id`, `criatura_id` y `personaje_id`.
- `personajes_game.personaje_id` referencia `personajes.id`.
- `personajes` contiene el catálogo de personajes y parámetros asociados, pero no una relación directa visible con el perfil propietario en las columnas inspeccionadas.

La identidad del personaje jugable y su propiedad no queda resuelta por estas tablas. Antes de diseñar políticas RLS para aprendizaje y asignaciones hay que rastrear el flujo actual de creación/selección del personaje del jugador en Godot y cualquier tabla de vínculo adicional.

## 15. Consecuencia para el diseño de dones

El sistema nuevo debe separar:
- Definición global del don.
- Relación de aprendizaje por personaje.
- Asignación a los tres espacios por categoría.
- Estado temporal de ejecución en Godot.

No se debe reutilizar `personaje_conjuraciones` sin una revisión de semántica y seguridad. Tampoco se debe usar `ordenes_eterium` como catálogo de dones: representa órdenes operativas de Eterium y tiene dependencias propias de Oris/IUM/procesos.


## 16. Identidad de la partida/personaje creado por el jugador

Se inspeccionaron `scripts/characters/player.gd`, `scripts/state/player_state.gd`, `scripts/ui/character_creation.gd` y los accesores de personaje en `scripts/core/game_state.gd`.

Hechos observados:
- `Player.get_jugador_id()` devuelve el ID de usuario autenticado de `GarliaAuth`; no devuelve un ID de personaje.
- La creación de personaje construye una configuración local con nombre, género, especie, personalización y reino inicial. En el payload inspeccionado no se genera un identificador UUID estable del personaje.
- `GameState.obtener_configuracion_personaje()` lee `world_state.flags["personaje"]`.
- `GameState.establecer_configuracion_personaje()` normaliza reino/nacionalidad y guarda la configuración en flags; no genera un ID de personaje.
- `PlayerState` guarda vida, Eterium, stamina y posición; no contiene identidad de personaje.
- `personajes_game.personaje_id` apunta al catálogo de `personajes`; no demuestra ser el personaje creado por el jugador.

Conclusión: actualmente no hay un identificador estable demostrado para el personaje jugable creado localmente. No usar `auth.uid()` como `personaje_id`, porque eso mezcla identidad de cuenta con identidad de cada partida/personaje.

Antes de crear aprendizaje y loadouts en Supabase, se debe definir una identidad estable por personaje creado/partida y su relación con el usuario autenticado. Una alternativa técnica para evaluar es generar un UUID al crear el personaje, persistirlo en el save local y registrar en Supabase una fila propiedad del perfil. Esta alternativa es propuesta, no decisión aprobada.


## 17. Reconciliación del historial de migraciones (segunda pasada)

Se compararon los 19 archivos de `supabase/migrations/` de la rama con el historial remoto y con la tabla interna `supabase_migrations.schema_migrations`.

### Resultado cuantitativo

- Historial remoto: **3.095 entradas**.
- Archivos SQL locales: **19**.
- Versiones locales únicas: **18**.
- Nombres locales encontrados en el historial remoto: **13 de 19**.
- Coincidencias exactas de versión y nombre: **3**.
- Mismo nombre, versión remota diferente: **10**.
- Nombres locales sin coincidencia remota: **6**.
- La rama no contiene `supabase/config.toml`.

### Coincidencias por nombre y versión

| Archivo local | Versión local | Versión remota | Resultado |
|---|---:|---:|---|
| create_game_crafting_recipes | 20261003221139 | 20261003221139 | Versión coincidente |
| add_craftable_wood_and_stone_swords | 20261003233000 | 20261003222528 | Versión distinta |
| add_large_stone_prop_requires_stone_pickaxe | 20261003234500 | 20261003223155 | Versión distinta |
| add_tree_world_prop | 20261003240000 | — | Sin nombre coincidente |
| add_seasonal_environment_profiles | 20261111200000 | 20261111233727 | Versión distinta |
| seed_seasonal_environment_profiles | 20261111214500 | 20261111234752 | Versión distinta |
| seed_seasonal_climate_weights | 20261112001000 | 20261112000209 | Versión distinta |
| seed_torres_npcs_and_routines_v1 | 20261113190000 | 20261113185026 | Versión distinta |
| add_elian_social_mission_v1 | 20261113200000 | 20261113192323 | Versión distinta |
| fix_elian_mission_objective_text | 20261113203000 | 20261113194453 | Versión distinta |
| refine_elian_social_mission_v2 | 20261113203000 | 20261113192658 | Versión distinta |
| add_torres_npc_gift_preferences | 20261114060452 | 20261114060452 | Versión coincidente |
| expand_torres_personal_story_chains | 20261114110000 | — | Sin nombre coincidente |
| connect_torres_personal_stories | 20261114120000 | — | Sin nombre coincidente |
| add_small_food_healing_effects | 20261115211500 | — | Sin nombre coincidente |
| update_item_descriptions_natural_tone | 20261116024901 | 20261116024901 | Versión coincidente |
| add_green_flower_item_and_world_props | 20261118150000 | — | Sin nombre coincidente |
| add_vivero_herbolario_seeds_and_recipes | 20261118193000 | — | Sin nombre coincidente |
| create_item_instances_and_links_v1 | 20261119030000 | 20261119030357 | Versión distinta |

### Hallazgo crítico: timestamp duplicado

Dos archivos locales diferentes comparten la versión `20261113203000`:
- `fix_elian_mission_objective_text`
- `refine_elian_social_mission_v2`

El historial remoto los registra como dos migraciones distintas, con versiones `20261113194453` y `20261113192658`. La carpeta local no puede reconstruir correctamente el orden remoto usando sus nombres actuales.

### Diferencia de cabeza

- Última migración remota: `20261129214525_add_partes_libro_sistema`.
- Último archivo local: `20261119030000_create_item_instances_and_links_v1.sql`.

La rama no representa el historial remoto completo ni su versión más reciente.

### Fuente adicional disponible

La tabla interna `supabase_migrations.schema_migrations` contiene `version`, `statements`, `name`, `created_by`, `idempotency_key` y `rollback`. Por tanto, el SQL registrado remotamente puede compararse con los archivos locales; el nombre o la versión por sí solos no demuestran que el contenido sea idéntico.

### Decisión técnica

No se modificó el historial remoto ni se renombraron archivos. La reconciliación debe:
1. Comparar el SQL local normalizado con `statements` remoto para cada nombre coincidente.
2. Revisar los seis archivos sin nombre coincidente y determinar si su contenido se aplicó bajo otro nombre, fue reemplazado o nunca se ejecutó.
3. Recuperar el orden real de las dos migraciones con timestamp duplicado.
4. Incorporar a la fuente de migraciones del repositorio los cambios remotos que no estén representados, sin recrear operaciones ya aplicadas.
5. Añadir configuración reproducible de Supabase CLI solo después de decidir cuál será la fuente de migraciones mantenida.
6. Validar la reconstrucción en una base de desarrollo antes de aplicar cualquier cambio a producción.

**No ejecutar `db push`, `migration repair`, `migration up`, `apply_migration` ni `reset` para “arreglar” este desfase.**

## 18. Contrato propuesto de identidad para personajes creados por el jugador

### Flujo local comprobado

Se rastreó el flujo desde `scripts/ui/character_creation.gd` hasta `GameState` y el repositorio de partidas.

- El formulario de creación emite una configuración con nombre, género, especie, personalización y reino inicial. No incluye un UUID de personaje.
- `GameState.crear_partida()` genera `active_save_id` con el formato `save_<unix_timestamp>_<random_1000_9999>`. Este identificador sirve para localizar el archivo; no es un UUID y pertenece al slot/archivo de guardado.
- `_estado_base_partida()` guarda la configuración del personaje en `estado.flags.personaje`.
- `iniciar_partida()` recupera el mismo `active_save_id` al abrir el archivo.
- Renombrar el mundo no cambia el identificador del archivo.
- `actualizar_personaje_partida()` modifica nombre, género y skin, conservando el resto de las claves del objeto de personaje.
- `_migrar_datos_partida()` normaliza actualmente versión, semilla y versión del generador; todavía no migra identidad de personaje.
- `Player.get_jugador_id()` devuelve la identidad de la cuenta autenticada, no la identidad del personaje de esa partida.

Por lo tanto, ya existe una identidad estable del archivo/slot, pero no una identidad separada del personaje. No conviene reutilizar `active_save_id` como UUID de personaje ni usar `auth.uid()` como personaje.

### Confirmación del esquema remoto

La consulta de columnas y claves foráneas confirma:

- No se encontró una tabla de partidas/slots del jugador en Supabase.
- `personajes` es el catálogo de personajes de canon.
- `personajes_game` representa instancias del juego vinculadas a `personajes`, criaturas y, opcionalmente, reinos de juego. No representa al avatar local creado desde el formulario.
- `personaje_conjuraciones.personaje_id` referencia `personajes.id`, por lo que tampoco es una relación adecuada para el avatar local.
- No se encontró una relación directa entre el personaje local y el perfil propietario.

No reutilizar esas tablas para registrar avatares del jugador.

### Contrato técnico propuesto — pendiente de aprobación

1. Cada personaje creado recibe un `personaje_instancia_id` UUID v4, distinto de `active_save_id` y de `auth.uid()`.
2. El UUID se guarda dentro de `estado.flags.personaje`, junto con la configuración ya existente. Así viaja con el personaje cuando se carga, se renombra el mundo o se actualiza su apariencia.
3. El UUID se genera una sola vez al crear el personaje. No se regenera al cargar, guardar, cambiar de nombre o editar la apariencia.
4. Los saves antiguos sin este campo reciben un UUID una sola vez mediante una migración local idempotente. La migración no cambia la identidad de la cuenta ni los datos del personaje.
5. Supabase tendrá un registro separado para personajes creados por jugadores, con propietario asociado al perfil autenticado. El nombre concreto de la tabla y sus columnas finales quedan pendientes del diseño SQL.
6. La propiedad se determina en el servidor a partir de `auth.uid()`; el cliente no puede elegir el perfil propietario ni cambiarlo. Las operaciones de aprendizaje y asignación referenciarán el UUID del personaje y verificarán su propiedad.
7. La creación/sincronización remota será idempotente por UUID. Si no hay conexión, el save local seguirá siendo válido y la sincronización podrá reintentarse; no se bloqueará la carga del mundo por una petición remota.
8. Los dones aprendidos y sus asignaciones serán datos remotos por personaje, no se copiarán al catálogo canónico `personajes`. La caché local, si se incorpora, será solo una copia de lectura/runtime y no una segunda fuente de verdad.
9. Al borrar un save local no se borrará automáticamente el registro remoto ni el progreso de dones. La eliminación remota necesitará una acción explícita y una política de retención definida.

### Compatibilidad y pruebas requeridas antes de implementar

- Definir qué significa duplicar/copiar un archivo de guardado: conservar el mismo personaje o clonar su identidad. No asumirlo hasta revisar si existe esa función.
- Añadir pruebas para creación nueva, carga repetida, renombrado, edición de apariencia, migración de save antiguo y dos saves distintos del mismo usuario.
- Verificar que una cuenta con varias partidas no mezcla dones ni loadouts entre personajes.
- Verificar que un usuario no puede consultar ni modificar dones de un personaje ajeno cambiando el UUID en una petición.
- Si se añade un campo obligatorio al contrato del save, evaluar el incremento de `SAVE_VERSION` y la migración correspondiente antes de tocar el guardado.

**Estado:** propuesta técnica documentada; no aprobada como canon/contrato definitivo. No se modificó Godot, Supabase, RLS ni el historial de migraciones.

## 19. Antecedentes históricos del dominio de dones en Supabase

Se recuperaron directamente de `supabase_migrations.schema_migrations` las sentencias registradas de cuatro migraciones relevantes:

| Versión remota | Migración | Resultado |
|---|---|---|
| `20260426004604` | `rls_hechizos_dones` | Añadió políticas de lectura pública y escritura Admin a `hechizos`, `dones`, `personaje_hechizos` y `personaje_dones`. |
| `20260426004842` | `hechizos_dones_quien_as_fk_criatura` | Añadió `criatura_id` a hechizos/dones, migró coincidencias desde `quien` y eliminó esa columna de texto. |
| `20261010185500` | `drop_hechizos_legacy` | Eliminó con `CASCADE` `hechizo_criaturas`, `personaje_hechizos`, `don_criaturas`, `personaje_dones`, `dones` y `hechizos`. |
| `20261026033214` | `create_garumi_dones_habilidades` | Creó catálogo y asignaciones de capacidades vinculadas explícitamente a `garumis`. |

### Conclusión

- Las tablas antiguas de dones/hechizos no son una base vigente para el sistema de dones del personaje: la migración remota `drop_hechizos_legacy` las eliminó deliberadamente.
- Las políticas antiguas no son reutilizables. Además de ser de otro modelo, incluían lectura pública y patrones de autorización anteriores.
- El catálogo `garumi_dones_habilidades_catalogo` y su tabla de asignaciones pertenecen al dominio Garumi. No se reutilizan para el personaje jugable, de acuerdo con la separación funcional ya acordada.
- `conjuraciones` pertenece al flujo Oris/IUM/Eterium y tampoco sustituye al catálogo general de dones.
- El modelo nuevo debe ser independiente y mantener separados: catálogo global de dones, aprendizaje por personaje jugable, asignaciones de slots y runtime temporal.

La sentencia de eliminación histórica confirma que no se debe asumir que existan filas antiguas recuperables en `dones` o `personaje_dones`. No se ejecutó recuperación, recreación ni modificación de datos.

**Estado:** auditoría histórica de solo lectura. Ninguna tabla, política o migración fue modificada.

## 20. Conciliación de historial de migraciones — inventario de solo lectura

Se volvió a consultar `supabase_migrations.schema_migrations` y el árbol completo del branch `work/design-and-architecture`.

### Inventario remoto

- El historial remoto contiene **3.095 versiones** únicas.
- Rango temporal: `20260318082349` a `20261129214525`.
- Hay **3.093 nombres distintos**: dos nombres aparecen dos veces, cada uno con versiones distintas:
  - `cerrar_geometria_contacto_termico_v1`: `20260829213521` y `20260901211816`.
  - `v238_alias_unidades_geometricas`: `20260831151600` y `20260831151611`.
- Distribución por mes: marzo 14, abril 12, mayo 1, junio 19, julio 69, agosto 855, septiembre 1.411, octubre 682 y noviembre 32.
- La cantidad es alta, pero las versiones son únicas y están concentradas en un periodo continuo de desarrollo. No se debe concluir que sean duplicados solo por su volumen.

### Inventario local del branch

- Hay **19 archivos SQL** en `supabase/migrations/`.
- El repositorio no contiene `supabase/config.toml` en el branch auditado.
- Dos archivos locales comparten la misma versión `20261113203000`:
  - `20261113203000_fix_elian_mission_objective_text.sql`
  - `20261113203000_refine_elian_social_mission_v2.sql`
- Esa colisión impide tratar el conjunto como una secuencia local inequívoca de migraciones hasta corregirla de forma controlada.

### Comparación de nombres y versiones

- **13 de los 19** nombres locales aparecen en el historial remoto.
- De esos 13, solo **3** tienen la misma versión local y remota.
- **10** tienen el mismo nombre, pero distinto timestamp remoto/local.
- **6** nombres locales no aparecen en el historial remoto:
  - `add_tree_world_prop`
  - `expand_torres_personal_story_chains`
  - `connect_torres_personal_stories`
  - `add_small_food_healing_effects`
  - `add_green_flower_item_and_world_props`
  - `add_vivero_herbolario_seeds_and_recipes`

La cifra conciliada es 6 ausentes y 13 presentes por nombre. De los 13 presentes, 3 coinciden también en versión y 10 tienen versión diferente.

### Interpretación y riesgo

1. El historial remoto es la referencia de lo que Supabase registra como ejecutado; los 19 archivos locales no son una réplica completa del historial.
2. Los nombres coincidentes con timestamps diferentes sugieren que se recrearon/renombraron archivos o se registraron versiones con otra hora. El nombre por sí solo no demuestra igualdad del SQL.
3. Los archivos locales ausentes del historial podrían no haberse aplicado, haberse aplicado bajo otro nombre, o corresponder a trabajo local pendiente. No se debe inferir cuál opción es correcta sin comparar SQL y estado de datos.
4. La colisión `20261113203000` debe resolverse en el repositorio antes de usar Supabase CLI con ese directorio.
5. La ausencia de `supabase/config.toml` indica que el directorio no está configurado como un proyecto Supabase CLI completo en este branch.
6. No se ejecutó `db pull`, `db push`, `migration repair`, `apply_migration` ni ninguna operación DDL.

### Procedimiento seguro recomendado

1. Conservar intactos los 19 archivos originales.
2. Obtener una copia de referencia de las sentencias remotas por versión y nombre.
3. Comparar cada SQL local con las sentencias registradas, distinguiendo igualdad exacta, igualdad semántica y divergencia.
4. Para los archivos locales sin entrada remota, inspeccionar las tablas/filas/funciones/policies que debían crear o modificar y buscar evidencia de ejecución.
5. Crear un manifiesto de conciliación con estado por archivo: aplicado idéntico, aplicado con versión distinta, divergente, no aplicado o indeterminado.
6. Solo después de revisar ese manifiesto, decidir cómo reconstruir un directorio de migraciones limpio. No marcar versiones como aplicadas ni ejecutar archivos pendientes automáticamente.

**Estado:** inventario y consultas de solo lectura; no se alteró el historial remoto ni el directorio de migraciones.

## 21. Verificación del estado real de las seis migraciones locales sin nombre remoto

Se compararon los seis archivos locales que no aparecen por nombre en `schema_migrations` con el estado actual de las tablas afectadas. Esta comprobación evita confundir ausencia de registro con ausencia de cambios.

| Archivo local | Evidencia consultada en Supabase | Resultado |
|---|---|---|
| `20261003240000_add_tree_world_prop.sql` | `props_game` contiene una fila con `clave='arbol'`. | Cambio presente; origen exacto aún no atribuido. |
| `20261114110000_expand_torres_personal_story_chains.sql` | Las claves esperadas de Elian, Bruna, Darven, Saira y Narel no aparecen en los diálogos principales. | Contenido de esta migración no encontrado. |
| `20261114120000_connect_torres_personal_stories.sql` | Las claves de la historia comunitaria de la carreta tampoco aparecen en los diálogos principales. | Contenido de esta migración no encontrado. |
| `20261115211500_add_small_food_healing_effects.sql` | Manzana tiene uso de consumo y cura 4 de vida; Pan tiene uso de consumo y cura 6. | Resultado presente y valores coincidentes. |
| `20261118150000_add_green_flower_item_and_world_props.sql` | Existe un item Flor Verde y tres props: `flor_verde`, `flor_verde_bosque_humedo`, `flor_verde_bosque_interior`. | Resultado presente; origen exacto aún no atribuido. |
| `20261118193000_add_vivero_herbolario_seeds_and_recipes.sql` | Existen los cinco items de semillas/pétalos/extracto y cuatro recetas de categoría `herbolario`. | Resultado presente; origen exacto aún no atribuido. |

### Lectura correcta

- Cuatro de los seis archivos tienen sus resultados esperados presentes en Supabase.
- Dos archivos de historias personales/comunitarias no muestran sus claves esperadas en los diálogos principales.
- Para los cuatro presentes, esta comprobación no demuestra qué migración o proceso escribió los datos. Podrían provenir de SQL ejecutado manualmente, otra migración, una versión posterior o un cambio equivalente.
- Los dos archivos de diálogo no deben ejecutarse automáticamente: primero hay que revisar si sus temas siguen aprobados y si el contenido fue reemplazado por una versión posterior.
- Las consultas fueron de solo lectura; no se insertaron, actualizaron ni eliminaron datos.

**Estado:** comprobación de datos completada para los seis archivos; atribución histórica pendiente.

## 22. Manifiesto inicial de los 19 archivos SQL locales

El estado siguiente combina nombre/versión remota y la inspección de datos disponible. **No certifica equivalencia del SQL** cuando el timestamp difiere.

| Archivo local | Registro remoto | Estado de conciliación |
|---|---|---|
| `20261003221139_create_game_crafting_recipes.sql` | `20261003221139` | Nombre y versión coinciden; comparación integral del SQL pendiente. |
| `20261003233000_add_craftable_wood_and_stone_swords.sql` | `20261003222528` | Nombre coincide; versión diferente; comparar sentencias antes de conciliar. |
| `20261003234500_add_large_stone_prop_requires_stone_pickaxe.sql` | `20261003223155` | Nombre coincide; versión diferente; comparar sentencias antes de conciliar. |
| `20261003240000_add_tree_world_prop.sql` | Sin nombre coincidente | Prop `arbol` presente; origen exacto indeterminado. |
| `20261111200000_add_seasonal_environment_profiles.sql` | `20261111233727` | Nombre coincide; versión diferente; comparar sentencias. |
| `20261111214500_seed_seasonal_environment_profiles.sql` | `20261111234752` | Nombre coincide; versión diferente; comparar sentencias. |
| `20261112001000_seed_seasonal_climate_weights.sql` | `20261112000209` | Nombre coincide; versión diferente; comparar sentencias. |
| `20261113190000_seed_torres_npcs_and_routines_v1.sql` | `20261113185026` | Nombre coincide; versión diferente; comparar sentencias. |
| `20261113200000_add_elian_social_mission_v1.sql` | `20261113192323` | Nombre coincide; versión diferente; comparar sentencias. |
| `20261113203000_fix_elian_mission_objective_text.sql` | `20261113194453` | Nombre coincide; versión diferente; comparar sentencias. |
| `20261113203000_refine_elian_social_mission_v2.sql` | `20261113192658` | Nombre coincide; versión diferente; colisión de timestamp local con el archivo anterior. |
| `20261114060452_add_torres_npc_gift_preferences.sql` | `20261114060452` | Nombre y versión coinciden; comparación integral del SQL pendiente. |
| `20261114110000_expand_torres_personal_story_chains.sql` | Sin nombre coincidente | Claves de diálogo esperadas no encontradas; contenido no aplicado o sustituido, por determinar. |
| `20261114120000_connect_torres_personal_stories.sql` | Sin nombre coincidente | Claves de diálogo esperadas no encontradas; contenido no aplicado o sustituido, por determinar. |
| `20261115211500_add_small_food_healing_effects.sql` | Sin nombre coincidente | Efectos Manzana 4 / Pan 6 presentes; origen exacto indeterminado. |
| `20261116024901_update_item_descriptions_natural_tone.sql` | `20261116024901` | Nombre y versión coinciden; comparación integral del SQL pendiente. |
| `20261118150000_add_green_flower_item_and_world_props.sql` | Sin nombre coincidente | Item y tres props presentes; origen exacto indeterminado. |
| `20261118193000_add_vivero_herbolario_seeds_and_recipes.sql` | Sin nombre coincidente | Cinco items y cuatro recetas presentes; origen exacto indeterminado. |
| `20261119030000_create_item_instances_and_links_v1.sql` | `20261119030357` | Nombre coincide; versión diferente; comparar sentencias y estado de tablas/policies. |

### Próximas verificaciones técnicas

1. Comparar el SQL remoto de las diez migraciones cuyo nombre coincide pero cuya versión difiere.
2. Comparar integralmente las tres migraciones con nombre y versión coincidentes.
3. Revisar las dependencias y el contenido de `dialogos_game` para decidir si los dos archivos de historias siguen siendo contenido vigente.
4. Investigar el origen de los cuatro cambios presentes sin migración con nombre coincidente.
5. Resolver la colisión local de timestamp y decidir si el directorio debe reconstruirse desde el historial remoto o mantenerse como un conjunto de migraciones pendientes documentadas.

Hasta completar estas verificaciones, el directorio local no se considera una fuente segura para ejecutar `db push`.

## 23. Comparación del SQL local contra las sentencias remotas

Se comparó el contenido completo de cada archivo local con el arreglo `statements` registrado por Supabase para la migración remota del mismo nombre. La comparación normalizó espacios/saltos de línea y retiró comentarios de línea SQL; no se modificó el contenido de ningún archivo.

**Resultado: 13 de 13 migraciones con nombre coincidente tienen SQL equivalente al registrado remotamente.**

- **3/13** coinciden en nombre, versión y contenido:
  - `20261003221139_create_game_crafting_recipes`
  - `20261114060452_add_torres_npc_gift_preferences`
  - `20261116024901_update_item_descriptions_natural_tone`
- **10/13** coinciden en nombre y contenido, pero tienen distinto timestamp local/remoto:
  - `add_craftable_wood_and_stone_swords`: local `20261003233000`, remoto `20261003222528`.
  - `add_large_stone_prop_requires_stone_pickaxe`: local `20261003234500`, remoto `20261003223155`.
  - `add_seasonal_environment_profiles`: local `20261111200000`, remoto `20261111233727`.
  - `seed_seasonal_environment_profiles`: local `20261111214500`, remoto `20261111234752`.
  - `seed_seasonal_climate_weights`: local `20261112001000`, remoto `20261112000209`.
  - `seed_torres_npcs_and_routines_v1`: local `20261113190000`, remoto `20261113185026`.
  - `add_elian_social_mission_v1`: local `20261113200000`, remoto `20261113192323`.
  - `fix_elian_mission_objective_text`: local `20261113203000`, remoto `20261113194453`.
  - `refine_elian_social_mission_v2`: local `20261113203000`, remoto `20261113192658`.
  - `create_item_instances_and_links_v1`: local `20261119030000`, remoto `20261119030357`.

### Consecuencia

La discrepancia de timestamps en estos diez archivos es de registro/nomenclatura, no una diferencia de SQL. No corresponde volver a aplicar sus sentencias. La colisión local `20261113203000` sigue siendo un problema real: dos migraciones distintas comparten el mismo prefijo local aunque sus versiones remotas son diferentes.

### Los seis archivos sin nombre coincidente

La búsqueda de firmas distintivas en las sentencias de las 3.095 migraciones no encontró coincidencias para:
- Los temas personales `prueba_compartida` y `revision_rueda_entrega` de las dos migraciones de historias.
- `flor_verde_bosque_humedo`, `Semillas de Flor Azul` y `Pétalos secos`, asociados a las migraciones de Flor Verde y Herbolario.

Los datos de Flor Verde y Herbolario siguen presentes en las tablas actuales, por lo que el historial no permite atribuir su creación a una migración remota identificable. Su origen queda indeterminado; no debe recrearse ni reinsertarse automáticamente.

Los temas de las dos migraciones narrativas no aparecen en los arreglos `temas_conversacion` de los diálogos principales consultados, y sus firmas no aparecen en las sentencias remotas. Esto confirma que esas dos migraciones locales no están reflejadas en el estado actual bajo el contenido esperado. No se decide aquí si deben aplicarse: el contenido narrativo requiere revisión/aprobación por separado.

### Estado consolidado

- **13 archivos:** SQL local equivalente a SQL remoto; diez requieren conciliar timestamp, no reejecución.
- **4 archivos sin nombre remoto:** sus resultados de datos están presentes, pero el origen exacto no se pudo rastrear.
- **2 archivos de historias:** contenido esperado ausente del estado actual y sin registro remoto identificable.
- **1 colisión de timestamp local:** debe resolverse antes de usar Supabase CLI.
- **0 operaciones de escritura en Supabase:** todas las comprobaciones fueron de lectura.

## 24. Procedimiento de despliegue: no localizado en el branch

Se revisó el árbol completo del branch y los archivos de arquitectura/automatización relacionados:

- No existe `supabase/config.toml` en el repositorio.
- No hay workflow de GitHub Actions que instale Supabase CLI, valide migraciones o ejecute `db push` / `migration up`.
- El workflow `.github/workflows/release.yml` construye y publica exportaciones de Godot; no despliega Supabase.
- `docs/architecture/SUPABASE_BOUNDARY.md` define correctamente Supabase como fuente canónica y exige que Godot consuma los datos mediante repositorios/adaptadores, pero no documenta cómo se versionan, validan y aplican las migraciones SQL.
- No se encontró en el árbol revisado un script de despliegue de migraciones.

### Conclusión

El repositorio no contiene evidencia suficiente para reconstruir el procedimiento operativo que generó las 3.095 entradas remotas. Por eso no se puede determinar todavía si:
- se utilizó otro repositorio/directorio de migraciones;
- se aplicaron migraciones manualmente desde SQL Editor o API;
- hubo un flujo anterior que fue retirado del branch;
- el directorio actual de 19 archivos representa sólo una selección/snapshot de cambios recientes.

No se debe inicializar un proyecto CLI vacío contra la base existente ni ejecutar `db push` desde este directorio. Primero hay que identificar el flujo real de despliegue y preservar una copia verificable del historial remoto.

### Recomendación operativa

Crear, después de confirmar el flujo con el usuario, una configuración CLI explícita y un proceso de conciliación/revisión que:
1. mantenga el historial remoto como evidencia de migraciones ya aplicadas;
2. use timestamps únicos y nombres estables;
3. valide diferencias antes de ejecutar DDL;
4. exija revisión humana para migraciones destructivas o cambios de canon;
5. nunca aplique automáticamente los seis archivos sin correspondencia remota.

Esta recomendación no es una instrucción para crear ahora `config.toml`, reparar versiones ni ejecutar migraciones.


---

## 25. Implementación inicial aplicada (2026-12-01)

El usuario autorizó explícitamente crear y aplicar el sistema de Dones. Se implementó una primera versión funcional sobre el modelo auditado, sin insertar Dones de contenido ni alterar canon de lore.

### Supabase aplicado
- Catálogo de tipos y categorías; 67 categorías Elementales y 10 Oris derivadas de sus catálogos canónicos.
- Registro de cuatro efectos genéricos: `danio_directo`, `curacion_directa`, `restaurar_eterium`, `escudo_temporal`.
- Registro vacío de comportamientos especiales; el runtime exige que un handler esté tanto en la allowlist Supabase como registrado en código.
- Tabla de auditoría de catálogo para crear, editar, validar, publicar, deshabilitar, archivar y cambiar composición.
- RPC Admin para guardar definiciones y composición; la composición se reemplaza atómicamente.
- Vista `dones_catalogo_visible` que filtra estados/visibilidad y redacta requisitos privados.
- Revocación de escrituras directas del cliente sobre tipos, categorías, catálogo, efectos y composición. El cliente usa RPCs auditadas.
- Las categorías propias se crean mediante RPC Admin y generan auditoría en `dones_catalogo_auditoria`.
- Las migraciones nuevas quedaron en `supabase/migrations/` con timestamps remotos exactos; no se usó Supabase CLI ni se reparó el historial histórico.

### Godot aplicado
- Autoloads `DonesRepository` y `DonesSystem`, con el transporte compartido `SupabaseClient`.
- El transporte añade el JWT cuando hay access token, también durante la carga inicial del perfil.
- UUID v4 estable para cada avatar en el guardado local y migración idempotente de saves antiguos.
- Registro del avatar en Supabase vinculado a `auth.uid()`.
- Selector de tipos/categorías, edición de espacios y barra rápida 1–2–3.
- Activación instantánea, dirigida, direccional, de área, preparada y canalizada; objetivo automático o manual.
- Costes total, por pulso e híbrido, con reserva, consumo y devolución.
- Interrupciones configurables; cooldown por Don guardado como timestamp local y válido aunque el juego esté cerrado.
- Snapshot de definición al comenzar la activación.
- Efectos temporales con políticas reemplazar, apilar, refrescar duración y coexistir; límites por objetivo o globales; limpieza al cerrar/suspender.
- Daño directo, curación, restauración de Eterium y escudo temporal conectados al runtime.
- Los objetivos de combate excluyen expresamente a Garumis.
- Pestaña Admin > Dones dentro del Inventario, con editor, composición, publicación, concesión/retiro y auditoría.

### Pruebas y estado
- Añadido `tests/dones/test_dones_runtime.gd` y su escena para probar identidad, cooldowns, costes, allowlist, políticas de efectos y presencia de UI.
- El workflow `Garlia Godot 4.7 Regression Tests` detectó errores de inferencia de tipos en dependencias y un identificador de catálogo sin declarar. Se corrigieron esos errores y se está verificando el nuevo resultado de CI.
- La prueba específica de Dones aún no se considera aprobada hasta que la fase de importación/compilación y el test dedicado terminen correctamente.

### Limitaciones conocidas de esta primera versión
- No hay Dones de contenido precargados. El Admin debe crear los primeros y publicarlos antes de que aparezcan para el personaje.
- No se han añadido handlers especiales concretos; el registro especial está vacío.
- La política de migración de versiones incompatibles de Dones publicados queda pendiente.
- El editor usa un constructor simple para parámetros comunes y JSON para condiciones, activación, persistencia y requisitos; todavía no es un editor visual avanzado de nodos.


## 26. Revisión de integración — 2026-12-01

### Supabase
- Aplicada `20261201012610_secure_dones_category_creation_and_audit_v1.sql`.
- `admin_crear_categoria_don_v1` es `SECURITY DEFINER`, fija `search_path`, verifica `auth.uid()` y `is_admin()`, valida tipo/clave/nombre y registra el cambio.
- `dones_categorias` conserva lectura autenticada; INSERT/UPDATE/DELETE directos para `authenticated` quedaron revocados.
- `dones_catalogo_auditoria` admite eventos de categoría mediante `categoria_id`; la restricción exige exactamente un objetivo: Don o categoría.
- Verificación remota: RPC disponible para `authenticated`, no ejecutable por `anon`; escritura directa sobre categorías denegada.

### Godot
- El escudo temporal quedó conectado al daño real en `Entity.take_damage` y en el camino de vida/Eterium compartidos de `Player.take_damage`.
- Los efectos de alcance global ya no dependen de la supervivencia del objetivo original y se aplican a otras entidades.
- Las canalizaciones respetan `activacion.duracion_maxima_s`; finalizar tras pulsos completos aplica cooldown, agotarse sin pulsos cancela sin cooldown.
- El repositorio elimina el camino genérico de mutación REST para el catálogo; la creación de categorías utiliza el RPC auditado.
- El editor Admin incorpora el campo de icono y expone parámetros iniciales de duración de canalización.

### Validación
- Se amplió `tests/dones/test_dones_runtime.gd` para comprobar daño real mitigado y alcance global entre entidades.
- `DonesRuntimeContract` pasó en Godot 4.7 headless y la importación/compilación del proyecto fue correcta.
- La suite general falló después en `test_expedition_travel_contract` por nodos de escena ausentes (`ExpeditionEntrance` y `casa_vacia_05` en Torres); los tests posteriores quedaron omitidos. El fallo no corresponde a la prueba dedicada de Dones.
- Falta validación manual en Godot y pruebas RLS con cuentas Admin y normal.
- El catálogo sigue sin Dones de contenido; no se añadieron nombres, efectos narrativos ni reglas de lore.
