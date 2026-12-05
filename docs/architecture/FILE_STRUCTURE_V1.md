# Garlia — Estructura de archivos objetivo v1

Estado: propuesta operativa para la fase de reorganización.
Rama de trabajo: `work/design-and-architecture`.

## 1. Criterios

- Supabase conserva la autoridad sobre el canon, catálogos y datos persistentes.
- Godot conserva ejecución, presentación, simulación y cachés runtime.
- No se crea una carpeta por clase ni por moda arquitectónica.
- Una carpeta física debe agrupar varias piezas relacionadas o representar un límite real.
- Scenes, scripts y assets se organizan por dominio/función; no se exige que cada ruta tenga un espejo exacto.
- Los UID de Godot (`.uid`) se conservan al mover scripts.
- Los movimientos se realizan en lotes pequeños y cada lote debe poder validarse.
- No se elimina código por ausencia de referencias textuales: también se revisan cargas dinámicas, escenas, autoloads, grupos, señales y herramientas.
- No se mezclan cambios de arquitectura con cambios de gameplay, canon o rendimiento.

## 2. Estructura objetivo

La estructura objetivo parte de la organización existente. No implica crear todas las carpetas de inmediato.

```text
/
├── addons/                  # Plugins de terceros y herramientas de editor
├── assets/
│   ├── art/                 # Arte fuente y exportado
│   ├── audio/               # Música y efectos
│   ├── fonts/
│   ├── materials/
│   ├── shaders/             # Shaders usados por recursos del juego
│   └── tilesets/
├── data/                    # Snapshots y datos locales distribuibles; nunca canon alternativo
├── docs/
│   ├── architecture/
│   ├── contracts/
│   ├── gameplay/
│   ├── multiplayer/
│   └── technical/
├── resources/               # Recursos .tres compartidos y datos serializados de Godot
├── scenes/
│   ├── characters/
│   ├── creatures/
│   ├── dev/
│   ├── garumis/
│   ├── previews/
│   ├── story/
│   ├── ui/
│   └── world/
│       ├── kingdoms/
│       └── expeditions/
├── scripts/
│   ├── characters/          # Entidades y presentación/comportamiento del personaje
│   ├── creatures/           # Criaturas y su comportamiento
│   ├── core/                # Contratos y coordinación transversal
│   ├── dev/                 # Debug, profiling y herramientas de desarrollo
│   ├── gameplay/            # Reglas jugables
│   │   ├── combat/
│   │   ├── dones/
│   │   ├── interaction/
│   │   ├── inventory/
│   │   └── player/
│   ├── infrastructure/      # Supabase, autenticación, red y persistencia
│   ├── state/               # Estado runtime y serializable
│   ├── ui/                  # Controladores de presentación
│   └── world/               # Mundo, terreno, streaming, navegación y generación
│       ├── procedural/
│       └── render/
├── shaders/                 # Sólo si se confirma que contiene shaders globales del proyecto
├── supabase/                # Migraciones, configuración y contratos backend
├── tests/
├── tools/
└── project.godot
```

## 3. Decisiones de organización

### Scripts

Se conserva la división actual entre `characters`, `creatures`, `core`, `dev`, `gameplay`, `infrastructure`, `state`, `ui` y `world`.

No se crea una carpeta física `domain` ni una carpeta genérica `systems`. El concepto de dominio se expresa mediante las carpetas que ya describen la responsabilidad real.

Las subcarpetas se crean cuando hay un grupo de archivos relacionado. No se debe anidar un archivo aislado sólo para que el árbol parezca uniforme.

### Scenes

Las escenas se agrupan por tipo de escena. Las escenas de reinos pertenecen conceptualmente al mundo; antes de moverlas se revisarán todas sus rutas, UID, instanciaciones y referencias externas.

Garumis mantienen su categoría separada de criaturas mientras su modelo de interacción y naturaleza de juego siga siendo distinto.

### Assets y shaders

Se debe determinar qué contiene cada una de estas ubicaciones antes de consolidarlas:
- `shaders/`
- `assets/shader/`
- `assets/shaders/`

No se moverá un shader hasta revisar sus referencias en materiales, escenas y recursos importados.

### NPC

El comportamiento NPC está distribuido entre `scripts/world` y `scripts/gameplay`. No se moverá en bloque:
- navegación y ubicación física deben permanecer cerca de los sistemas del mundo;
- conversación, memoria social y relaciones deben pertenecer a gameplay/personajes según su responsabilidad;
- horarios y rutinas requieren revisar su relación con navegación, calendario y persistencia.

El destino final se decide archivo por archivo, no por el prefijo `npc_`.

## 4. Candidatos de auditoría, todavía no autorizados para mover

| Ubicación actual | Candidato | Condición |
|---|---|---|
| `scripts/ai/garumi_brain.gd` | `scripts/creatures/garumi_brain.gd` | Migrado conservando el UID; se actualizaron documentación y workflow |
| `scripts/previews/` | `scripts/dev/` o mantener | Confirmar si son herramientas de editor o controladores de escenas de preview |
| `scenes/SceneManager.tscn` | Mantener en raíz o agrupar en core | Revisar instanciaciones y contrato del autoload |
| `scenes/kingdom/` | `scenes/world/kingdoms/` | Revisar referencias en escenas, scripts y recursos |
| `scripts/world/npc_*.gd` | Mantener o redistribuir por responsabilidad | Revisar dependencias entre horario, navegación, diálogo y memoria |
| `assets/shader/` + `assets/shaders/` + `shaders/` | Una ubicación coherente | Inventariar referencias y distinguir shaders de proyecto y assets |

## 5. Migración aplicada\n\n- `scripts/ai/garumi_brain.gd` y su `.uid` se trasladaron a `scripts/creatures/garumi_brain.gd` y `.uid`.\n- `docs/garumis/ia-configuracion.md` y `.github/workflows/garumi-encyclopedia-test.yml` apuntan a la nueva ruta.\n- El UID `uid://boonuyc1xavn3` se conservó.\n\n## 6. Orden de migración

1. Congelar el árbol base de esta rama y registrar el commit de partida.
2. Inventariar rutas, UID, autoloads, clases globales, referencias de escenas y cargas dinámicas.
3. Resolver las convenciones de assets, shaders, scenes y scripts.
4. Migrar grupos pequeños conservando los UID.
5. Corregir referencias explícitas y rutas serializadas.
6. Validar importación, parseo, carga de escenas y pruebas afectadas.
7. Actualizar documentación y mapa de rutas.
8. Repetir por dominio hasta completar la migración.

## 7. Validación mínima por lote

- Ninguna referencia `res://` al path anterior queda sin resolver.
- Los `.uid` de scripts movidos se conservan.
- `project.godot` mantiene autoloads, plugins y escena principal válidos.
- Las escenas afectadas se pueden cargar.
- Los recursos importados mantienen sus rutas y metadatos.
- Las pruebas de contrato relacionadas siguen pasando.
- No cambian datos canónicos ni migraciones de Supabase.
- No se introduce trabajo adicional por frame ni carga síncrona nueva.

## 8. Fuera de alcance

Esta fase no rediseña mecánicas, IA, combate, guardado, streaming ni contenido narrativo. Tampoco modifica tablas, políticas o datos de Supabase. Si la auditoría descubre un problema funcional, se documenta y se separa de la migración salvo que impida validar una ruta.

## 9. Fuente de verdad documental

Este archivo define la convención física de carpetas para la migración. Los documentos de arquitectura describen responsabilidades y dependencias; no deben mantener árboles de carpetas contradictorios. Al cerrar cada lote se actualizan los documentos que dependan de las rutas cambiadas.
