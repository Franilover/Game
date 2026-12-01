# Modelo de datos propuesto — Sistema de dones

**Estado:** propuesta conceptual; no es migración SQL  
**Fecha:** 2026-11-30  
**Proyecto:** Garlia / Supabase Franiloverart  
**Regla:** no crear tablas hasta reconciliar el historial de migraciones y aprobar el modelo.

## 1. Objetivo

Representar en Supabase el catálogo global de dones, su composición, condiciones, aprendizaje por personaje y asignaciones. Godot ejecutará los comportamientos registrados y mantendrá el estado temporal de runtime.

Este documento propone entidades y relaciones lógicas. No fija todavía nombres definitivos, tipos SQL, restricciones completas ni políticas RLS finales.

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

El runtime se mantiene en Godot. Al cerrar la partida se cancelan acciones, se liberan reservas y se eliminan efectos temporales, según la decisión funcional acordada. La persistencia de cooldowns sigue pendiente.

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

### 3.8. Historial administrativo (opcional)
Propuesta pendiente:
- personaje.
- don.
- acción.
- administrador.
- fecha.
- motivo.

No es necesario para ejecutar dones, pero permite trazabilidad de concesiones y retiros.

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

## 6. Seguridad propuesta

- Lectura pública solo de dones publicados y visibles.
- Borradores y configuración interna solo para Admin.
- Conceder, retirar y publicar solo mediante autorización de servidor.
- El jugador solo puede modificar asignaciones de su propio personaje jugable, si el contrato de identidad lo permite.
- RLS debe verificar propiedad de personaje, no solo `auth.uid() IS NOT NULL`.
- Las políticas UPDATE requieren `USING` y `WITH CHECK`.
- No usar `user_metadata` como autoridad de rol.
- Evitar funciones `SECURITY DEFINER` públicas sin verificación de identidad, grants mínimos y `search_path` fijo.
- Los parámetros JSONB se validan en servidor y Godot.

## 7. Publicación y versión

- Borrador: editable, no ejecutable por el jugador.
- Validado: estructura y comportamiento compatibles.
- Publicado: visible según reglas de visibilidad y disponible para aprendizaje/uso.
- Deshabilitado: bloquea nuevas activaciones, conserva aprendizaje y asignaciones.
- Archivado: fuera del catálogo normal, conserva referencias históricas.

Las nuevas activaciones usan la última versión publicada. Recomendación pendiente: una acción ya iniciada conserva una instantánea de la definición con la que comenzó.

## 8. Eterium y runtime

El runtime actual del jugador expone gasto y restauración, pero no reserva/liberación.

El contrato futuro necesita:
- consultar saldo total;
- consultar saldo disponible descontando reservas;
- reservar una cantidad identificada;
- confirmar/consumir una reserva;
- liberar una reserva;
- cancelar todas las reservas de una acción al interrumpirla o cerrar.

La reserva debe integrarse con `PlayerEteriumRuntime`, teniendo especial cuidado con la fisiología donde vida y Eterium son compartidos. No debe aparecer una segunda barra ni una segunda economía.

Las órdenes existentes de Eterium contienen una evaluación transaccional y bloqueo de saldo que sirve como referencia de consistencia, pero no se debe asumir que son el runtime de los dones.

## 9. Datos que no deben persistirse como catálogo

No guardar en tablas globales:
- temporizadores de cada instancia de efecto;
- objetivo temporal de una canalización;
- reserva transitoria de Eterium;
- estado de animación;
- progreso de preparación de una acción en curso.

Estos datos pertenecen al runtime. El cierre de partida cancela acciones y limpia efectos temporales.

## 10. Bloqueos para pasar a SQL

1. Reconciliar el historial remoto de 3.095 migraciones con los 19 archivos de migración presentes en la rama.
2. Resolver la identidad del personaje jugable y su relación con cuenta/perfil.
3. Revisar la semántica de categorías Elementales, Oris, Vacío y Pactos.
4. Definir el contrato de reserva de Eterium y su integración con vida/Eterium compartidos.
5. Cerrar los puntos funcionales pendientes del documento `docs/gameplay/SISTEMA_DONES.md`.
6. Diseñar RLS y permisos con pruebas de usuario propietario, usuario ajeno, Admin y sesión anónima.

## 11. Estado

Este documento es una propuesta conceptual para revisión. No contiene DDL ejecutable, no crea tablas y no autoriza una migración.


## 12. Identidad estable del personaje creado por el jugador — propuesta refinada

### Estado actual observado

- El ID del archivo de partida se genera como una cadena `save_<timestamp>_<aleatorio>`; no es UUID.
- La configuración del personaje creado se almacena dentro de `estado.flags.personaje`.
- Esa configuración no contiene un identificador estable de personaje.
- `Player.get_jugador_id()` devuelve el ID de la cuenta autenticada, no un ID de personaje.
- `SAVE_VERSION` actual es 3. La migración de partidas ya normaliza los datos en `_migrar_datos_partida()` y persiste el resultado al abrir la partida cuando cambió.
- No se encontraron tablas públicas para partidas/slots/guardados ni para personajes creados por jugadores.
- `personajes` y `personajes_game` representan el catálogo de personajes del mundo/NPC, y no deben usarse como identidad del avatar creado por el jugador.
- `simulador_eterium_jugador` se relaciona con `perfil_id`; es por cuenta, no por personaje/partida.

### Propuesta de identidad

Añadir un campo `personaje_uuid` a `estado.flags.personaje`:
1. En una partida nueva, generar el UUID una sola vez al construir el estado inicial del personaje.
2. En una partida antigua, si el campo falta o no es válido, generarlo durante `_migrar_datos_partida()`.
3. La migración de save debe conservar ese UUID y escribirlo en el archivo existente mediante el flujo normal de normalización.
4. Los guardados siguientes conservan el valor. Nunca regenerarlo al abrir inventario, cambiar reino, cambiar skin o volver a entrar al mundo.
5. Mantener separado el ID local del archivo de partida y el UUID del personaje.
6. No usar `auth.uid()` como UUID de personaje.

### Registro remoto propuesto

Evaluar una entidad nueva de Supabase, conceptualmente `personajes_jugador`, con:
- `id`: UUID del personaje creado por el jugador.
- `perfil_id`: propietario, vinculado a `perfiles.id` / `auth.uid()`.
- `save_id`: identificador local del slot, como referencia auxiliar y no como credencial.
- metadatos mínimos necesarios para validar y mostrar el personaje.
- timestamps.

El registro remoto se crea o sincroniza de forma idempotente cuando hay sesión y conectividad. Si la partida se crea offline, conserva el UUID local y lo sincroniza después. La política de conflicto debe rechazar que un UUID ya registrado por otro perfil se reasigne al usuario actual.

Las tablas de aprendizaje y asignación referenciarán el UUID del personaje registrado. Las políticas RLS comprobarán la propiedad mediante `perfil_id = auth.uid()`; las acciones administrativas usarán `is_admin()` en el servidor y seguirán limitadas al personaje jugable seleccionado según el contrato del juego.

### Por qué no reutilizar tablas existentes

- `perfiles.id` identifica la cuenta.
- `personajes.id` identifica personajes del mundo.
- `personajes_game.id` identifica registros de personajes/NPC de juego, enlazados a `personajes`, `criaturas` y `reinos_game`.
- `simulador_eterium_jugador.perfil_id` identifica el saldo por cuenta.

Ninguno identifica una partida/avatar creado por el jugador. La entidad propuesta evita mezclar esos dominios.

### RLS que no deben copiarse

Las políticas observadas en `personaje_social_v1` y `personaje_regalos_v1` permiten `ALL` a cualquier usuario autenticado con `USING (true)` y `WITH CHECK (true)`. Son demasiado permisivas para aprendizaje y loadouts. El nuevo modelo requiere propiedad por personaje, comprobación de Admin y pruebas de acceso cruzado entre cuentas.

### Alcance de implementación

La primera modificación de código, una vez aprobada, debe ser pequeña y aislada:
- UUID en la configuración del personaje.
- migración de saves legacy sin pérdida de datos.
- pruebas de creación, apertura repetida, estabilidad y roundtrip.
- sin tocar el guardado asíncrono, el snapshot de mundo ni el repositorio de archivos.
- sin modificar Supabase hasta aprobar el DDL y RLS del registro de personajes.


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
