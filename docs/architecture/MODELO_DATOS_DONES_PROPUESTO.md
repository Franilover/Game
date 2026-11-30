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
