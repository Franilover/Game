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
