# Garlia

Proyecto de juego desarrollado con Godot 4.7.

## Fuente de verdad

Supabase mantiene la autoridad sobre el canon, los catálogos y los datos persistentes de Garlia. Godot ejecuta el juego, presenta y simula el mundo, y utiliza los snapshots locales como caché de ejecución cuando corresponde.

## Estructura del repositorio

- `scenes/`: escenas del juego, organizadas por tipo y ámbito.
- `scripts/`: lógica de ejecución, presentación, mundo e infraestructura.
- `assets/`: arte, fuentes, materiales, shaders de producción y tilesets.
- `resources/`: recursos compartidos de Godot.
- `data/`: snapshots locales distribuibles; no son un canon alternativo.
- `supabase/`: migraciones y contratos del backend.
- `tests/`: pruebas y recursos de prueba.
- `tools/`: herramientas de editor y scripts de exportación.
- `docs/`: arquitectura, contratos y documentación técnica.

## Documentación útil

- [Estructura de archivos](docs/architecture/FILE_STRUCTURE_V1.md)
- [Arquitectura de renderizado](docs/architecture/ARQUITECTURA_RENDER_GARLIA.md)

## Exportación

Los scripts de exportación consultan el RPC `get_mundo_inicial()` para actualizar `data/world_initial.json`. Si no pueden obtener un snapshot válido, conservan el anterior. Los scripts `tools/build_release.*` generan los paquetes de distribución en `dist/`; los presets de exportación del editor (`export_presets.cfg`) conservan `EXPORT/` como destino.

Linux:

```bash
./tools/build_release.sh
```

Windows PowerShell:

```powershell
.\tools\build_release.ps1
```

## Pruebas

Las pruebas automatizadas se encuentran en `tests/`. Los workflows de GitHub Actions ejecutan los conjuntos configurados para cada área.
