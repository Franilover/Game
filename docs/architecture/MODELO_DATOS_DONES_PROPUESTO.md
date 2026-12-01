# Modelo de datos — Sistema de Dones

**Estado:** modelo inicial aplicado en Supabase; los cambios posteriores requieren migraciones versionadas  
**Fecha:** 2026-12-01  
**Proyecto:** Garlia / Supabase Franiloverart  
**Fuente canónica:** Supabase; Godot mantiene el runtime temporal y la presentación.

## 1. Objetivo

Representar en Supabase el catálogo global de dones, su composición, condiciones, aprendizaje por personaje y asignaciones. Godot ejecutará los comportamientos registrados y mantendrá el estado temporal de runtime.

Este documento describe el esquema aplicado, sus límites de dominio y los contratos de seguridad. Los nombres y relaciones implementados se verifican contra las migraciones y el catálogo remoto.

## 2. Límites de dominio

### Catálogo global
- Tipos de magia.
- Categorías.
- Definiciones de dones.
- Composición de efectos.
- Condiciones y requisitos.
- Comportamientos especiales reconocidos.
- Estado de publicación y versión.

### Estado por personaje
- Descubrimiento.
- Aprendizaje o retiro.
- Asignación a los tres espacios de una categoría.

### Runtime de partida
- Preparación y canalización en curso.
- Reservas temporales de Eterium.
- Pulsos pendientes.
- Objetivos seleccionados durante una acción.
- Instancias de efectos temporales.
- Cooldowns activos.

El runtime se mantiene en Godot. Las canalizaciones reservan Eterium de forma lógica mediante gasto inicial y devolución ante cancelación; al cerrar se cancelan acciones, se devuelven reservas pendientes y se eliminan efectos temporales. Los cooldowns persisten como timestamps locales de finalización.

## 3. Entidades candidatas

### 3.1. Tipos de magia
Catálogo de los cuatro tipos acordados: Elementales, Oris, Vacío y Pactos.

Campos conceptuales:
- clave estable.
- nombre.
- orden.
- estado activo.

Antes de crear una tabla, comprobar si existe una fuente canónica adecuada para estos cuatro tipos. No asumir que `subsistemas_magia` representa exactamente esta clasificación.

### 3.2. Categorías mágicas
Representa las categorías que cuelgan de cada tipo.

Debe poder relacionarse con:
- un elemento existente;
- un Oris existente;
- una categoría propia de Vacío o Pactos cuando su modelo esté definido.

No usar una FK polimórfica sin integridad. La solución SQL deberá decidir entre una tabla de categorías unificada con referencias tipadas y restricciones, o tablas de asociación específicas. No se deben crear categorías de lore para llenar el esquema.

### 3.3. Dones
Identidad y definición global.

Campos conceptuales:
- id UUID.
- clave estable única.
- nombre y descripción.
- tipo y categoría.
- icono.
- estado administrativo (borrador, validado, publicado, deshabilitado, archivado).
- visibilidad de existencia.
- visibilidad de requisitos.
- versión de definición.
- identificador de comportamiento especial opcional.
- configuración de activación y recursos, en estructura validable.

La modificación publicada actualiza la definición global para todas las partidas. No crear copias de dones por personaje.

### 3.4. Composición de dones
Relación ordenada entre un don y sus bloques de efecto.

Campos conceptuales:
- don_id.
- efecto_clave.
- orden.
- parámetros JSONB validados.
- versión de contrato del efecto.
- objetivo/duración cuando corresponda.

El registro de efectos debe ser una lista permitida por Godot. La base guarda claves y parámetros, no scripts ni código ejecutable.

### 3.5. Condiciones y requisitos
Separar dos conceptos:
- Condiciones de ejecución: se evalúan al iniciar o durante la acción.
- Requisitos de aprendizaje: determinan si el personaje cumple las condiciones para recibir el don.

Los grupos Y/O pueden representarse mediante un árbol estructurado versionado. Los operadores y tipos de condición deben pertenecer a un registro permitido. No ejecutar expresiones arbitrarias ni SQL enviado desde la base.

### 3.6. Aprendizaje por personaje
Relación entre personaje y don.

Campos conceptuales:
- personaje_id.
- don_id.
- estado (descubierto, aprendido, retirado; requisitos cumplidos puede ser derivado).
- fecha de descubrimiento.
- fecha de aprendizaje.
- fecha de retiro.
- origen administrativo.
- motivo opcional.

Restricción conceptual: una sola relación vigente por pareja personaje/don. Conceder de nuevo restaura el estado; no crea duplicados.

La identidad y propiedad del personaje jugable aún debe auditarse. No asumir que `personajes`, `personajes_game` y `perfiles` son intercambiables.

### 3.7. Asignaciones
Relación entre personaje, categoría, espacio y don.

Campos conceptuales:
- personaje_id.
- categoria_id.
- espacio (1, 2 o 3).
- don_id.

Restricciones:
- espacio limitado a 1, 2 o 3.
- una única asignación por personaje/categoría/espacio.
- un mismo don no puede repetirse en dos espacios de la misma categoría.
- solo se asignan dones aprendidos y habilitados.
- retirar aprendizaje elimina o invalida la asignación de forma transaccional.

El contrato debe permitir espacios vacíos sin filas.

### 3.8. Historial administrativo

El historial es obligatorio y está dividido por responsabilidad:
- `dones_catalogo_auditoria`: creación, edición, validación, publicación, deshabilitación, archivo, composición y creación de categorías.
- `dones_auditoria`: concesión y retirada de aprendizaje por personaje.

Las escrituras se realizan desde funciones privilegiadas con identidad Admin y restricciones de propiedad.

## 4. Relaciones conceptuales

```text
Tipo de magia
    └── Categoría
          └── Don
                ├── Composición de efectos
                ├── Condiciones de ejecución
                ├── Requisitos de aprendizaje
                └── Configuración de activación / recursos

Personaje
    ├── Aprendizaje ───── Don
    └── Asignaciones ──── Categoría + espacio 1/2/3 + Don
```

## 5. Reutilización de tablas existentes

### Candidatas a reutilización semántica
- `elementos`: catálogo existente de elementos.
- `oris`: catálogo existente de Oris.
- `perfiles`: identidad de cuenta y rol administrativo, no identidad de personaje.
- `personajes` / `personajes_game`: deben revisarse para resolver la identidad del personaje jugable.

### No reutilizar automáticamente
- `conjuraciones`: catálogo existente ligado a Oris/procesos e instrucciones IUM/Eterium. No equivale al nuevo catálogo general.
- `personaje_conjuraciones`: su política RLS actual solo comprueba que exista una sesión autenticada; no sirve como patrón de propiedad seguro.
- `ordenes_eterium`: registro operativo de órdenes de Eterium, objetivos, preparación y ejecución; no es catálogo de dones.
- `subsistemas_magia`: subsistemas configurables JSONB, no se ha demostrado que modele los cuatro tipos y sus categorías.
- `garumi_movimientos*`: pertenece al dominio de Garumis, que está fuera de este sistema.

## 6. Seguridad aplicada

- Lectura pública solo de dones publicados y visibles.
- Borradores y configuración interna solo para Admin.
- Conceder, retirar y publicar solo mediante autorización de servidor.
- El jugador solo puede modificar las asignaciones de su propio personaje jugable; las RPCs verifican propiedad antes de escribir.
- RLS debe verificar propiedad de personaje, no solo `auth.uid() IS NOT NULL`.
- Las políticas UPDATE requieren `USING` y `WITH CHECK`.
- No usar `user_metadata` como autoridad de rol.
- Las RPCs privilegiadas verifican identidad/rol, usan grants mínimos y fijan `search_path`; las funciones no deben exponerse a `anon`.
- Los parámetros JSONB se validan en servidor y Godot; los efectos y comportamientos especiales están limitados a allowlists.

## 7. Publicación y versión

- Borrador: editable, no ejecutable por el jugador.
- Validado: estructura y comportamiento compatibles.
- Publicado: visible según reglas de visibilidad y disponible para aprendizaje/uso.
- Deshabilitado: bloquea nuevas activaciones, conserva aprendizaje y asignaciones.
- Archivado: fuera del catálogo normal, conserva referencias históricas.

Las nuevas activaciones usan la última versión publicada. Una acción iniciada conserva una instantánea de la definición y composición con la que comenzó.

## 8. Eterium y runtime

El runtime de Dones implementa reservas lógicas usando las operaciones existentes de Eterium:
- Modelo total: descuenta el total al iniciar y devuelve la parte pendiente al cancelar.
- Modelo por pulso: descuenta cada pulso antes de aplicarlo.
- Modelo híbrido: descuenta la parte inicial al comenzar y cada coste por pulso antes de su efecto.
- Si falta Eterium, la canalización se cancela y no ejecuta el pulso impago.
- Las reservas pendientes se devuelven al cancelar o cerrar.

La implementación respeta la fisiología donde vida y Eterium son compartidos; no añade una segunda barra ni una economía paralela.

Las órdenes existentes de Eterium contienen una evaluación transaccional y bloqueo de saldo que sirve como referencia de consistencia, pero no se debe asumir que son el runtime de los dones.

## 9. Datos que no deben persistirse como catálogo

No guardar en tablas globales:
- temporizadores de cada instancia de efecto;
- objetivo temporal de una canalización;
- reserva transitoria de Eterium;
- estado de animación;
- progreso de preparación de una acción en curso.

Estos datos pertenecen al runtime. El cierre de partida cancela acciones y limpia efectos temporales.

## 10. Estado de aplicación y mantenimiento

El modelo inicial ya está aplicado. Las nueve migraciones de Dones están versionadas en `supabase/migrations/` y registradas en el historial remoto con sus versiones correspondientes. No se ha reconstruido ni reparado masivamente el historial histórico del proyecto.

Mantenimiento requerido:
1. Toda modificación de esquema se incorpora como una nueva migración versionada.
2. Las escrituras del catálogo se realizan mediante RPCs Admin auditadas.
3. Los cambios de RLS se verifican para Admin, propietario, otro usuario y sesión anónima.
4. Los cambios incompatibles de definiciones publicadas requieren versionado y migración explícita.
5. Los nuevos efectos o comportamientos especiales deben estar implementados en Godot antes de habilitarse en Supabase.

## 11. Estado

El esquema y las funciones iniciales están aplicados en Supabase. Este documento describe el modelo real y sus límites; no debe tratarse como una migración SQL.


## 12. Identidad estable del personaje creado por el jugador — implementada

### Estado actual observado

- El ID del archivo de partida se genera como una cadena `save_<timestamp>_<aleatorio>`; no es UUID.
- La configuración del personaje creado se almacena dentro de `estado.flags.personaje`.
- Esa configuración no contiene un identificador estable de personaje.
- `Player.get_jugador_id()` devuelve el ID de la cuenta autenticada, no un ID de personaje.
- `SAVE_VERSION` actual es 3. La migración de partidas ya normaliza los datos en `_migrar_datos_partida()` y persiste el resultado al abrir la partida cuando cambió.
- En la auditoría inicial no existía una tabla para avatares creados por jugadores; ahora `personajes_instancias` registra el UUID y su propietario. No existe sincronización de slots de guardado.
- `personajes` y `personajes_game` representan el catálogo de personajes del mundo/NPC, y no deben usarse como identidad del avatar creado por el jugador.
- `simulador_eterium_jugador` se relaciona con `perfil_id`; es por cuenta, no por personaje/partida.

### Identidad local aplicada

El campo real es `personaje_instancia_id`, guardado en `estado.flags.personaje`:
1. Cada personaje nuevo recibe un UUID v4.
2. Los saves antiguos sin UUID reciben uno mediante `_migrar_datos_partida()`.
3. La migración local es idempotente y conserva el valor en cargas posteriores.
4. El UUID es independiente de `auth.uid()` y `active_save_id`.
5. Cambiar nombre o apariencia no genera una identidad nueva.

### Registro remoto aplicado

La tabla real es `personajes_instancias`:
- `id`: UUID del avatar.
- `propietario_id`: usuario autenticado propietario.
- `nombre` y `especie_id`: metadatos mínimos.

`registrar_personaje_instancia_dones_v1` registra o actualiza de forma idempotente el avatar y rechaza que un UUID perteneciente a otro usuario sea reasignado. Aprendizaje y asignaciones referencian ese UUID; RLS y RPCs verifican la propiedad mediante `auth.uid()`.

### Por qué no reutilizar tablas existentes

- `perfiles.id` identifica la cuenta.
- `personajes.id` identifica personajes del mundo.
- `personajes_game.id` identifica registros de personajes/NPC de juego, enlazados a `personajes`, `criaturas` y `reinos_game`.
- `simulador_eterium_jugador.perfil_id` identifica el saldo por cuenta.

Ninguna de esas entidades identifica el avatar creado por el jugador. `personajes_instancias` mantiene ese dominio separado de cuenta, NPC y slot local.

### RLS que no deben copiarse

Las políticas observadas en `personaje_social_v1` y `personaje_regalos_v1` permiten `ALL` a cualquier usuario autenticado con `USING (true)` y `WITH CHECK (true)`. Son demasiado permisivas para aprendizaje y loadouts. El nuevo modelo requiere propiedad por personaje, comprobación de Admin y pruebas de acceso cruzado entre cuentas.

### Alcance aplicado

- UUID en la configuración del personaje y migración local idempotente de saves antiguos.
- Registro remoto por RPC con propiedad de usuario.
- Aprendizaje y loadout remotos por UUID de personaje.
- Cooldowns en el save local; preparaciones, canalizaciones y efectos temporales no se restauran tras cerrar.
- El guardado asíncrono, el snapshot de mundo y el repositorio de archivos se mantienen separados.


---

## Estado de implementación (2026-12-01)

El modelo inicial fue aprobado por el usuario y aplicado en Supabase. Las tablas y contratos reales son:

| Objeto | Responsabilidad |
|---|---|
| `dones_tipos` | Los cuatro tipos de Dones |
| `dones_categorias` | Categorías vinculadas a elementos, Oris o categorías propias |
| `dones_catalogo` | Definición canónica, estado, visibilidad, modalidad y parámetros |
| `dones_catalogo_visible` | Vista filtrada para runtime y Admin |
| `dones_efectos_registro` | Allowlist de efectos genéricos implementados |
| `dones_comportamientos_especiales` | Allowlist de handlers especiales de Godot |
| `dones_composicion` | Efectos ordenados por Don |
| `personajes_instancias` | UUID estable del avatar y propietario |
| `dones_aprendidos` | Aprendizaje por personaje |
| `dones_asignaciones` | Tres espacios por categoría |
| `dones_auditoria` | Concesión y retirada de aprendizaje |
| `dones_catalogo_auditoria` | Historial de edición y publicación |

### RPCs y permisos

- `registrar_personaje_instancia_dones_v1`: registra de forma idempotente el personaje y verifica el propietario.
- `admin_conceder_don_v1` / `admin_retirar_don_v1`: aprendizaje administrativo sobre el personaje actual, con auditoría.
- `asignar_don_v1`: verifica propiedad, aprendizaje, publicación, categoría y unicidad del espacio.
- `admin_guardar_don_v1`: crea/edita definiciones y registra cada cambio.
- `admin_guardar_composicion_don_v1`: reemplaza la composición atómicamente y audita la versión.

Las funciones privilegiadas usan `SECURITY DEFINER`, `search_path` fijo, comprobación de `auth.uid()` y `is_admin()`. El cliente no tiene permisos directos de escritura sobre catálogo, composición, tipos ni registro de efectos. La vista de catálogo redacta los requisitos privados y filtra borradores/deshabilitados para jugadores.

### Categorías y efectos cargados

- 67 categorías Elementales derivadas de `public.elementos`.
- 10 categorías Oris derivadas de `public.oris`.
- Vacío y Pactos admiten categorías propias desde el panel Admin.
- Efectos registrados: `danio_directo`, `curacion_directa`, `restaurar_eterium` y `escudo_temporal`.
- La tabla de comportamientos especiales no contiene handlers hasta que exista código Godot concreto que los implemente.

### Identidad y guardado

El UUID del avatar se guarda en `estado.flags.personaje.personaje_instancia_id`. No reutiliza el ID de cuenta ni el ID de slot. Aprendizaje y asignaciones son remotos por personaje. Los cooldowns se guardan en el save local como timestamps de finalización; las instancias temporales se eliminan al cerrar/suspender.

### Migraciones

Las migraciones aplicadas están versionadas en `supabase/migrations/` y sus timestamps coinciden con el historial remoto. No se ejecutó `db push`, `migration repair` ni una sincronización masiva del historial histórico.
