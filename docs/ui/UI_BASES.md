# Preferencias de interfaz y modos de experiencia

## Configuración para jugadores

- **Original**: conserva la presentación habitual del HUD.
- **Minimalista**: reduce la información secundaria y conserva los elementos esenciales.
- La preferencia se guarda localmente en `user://ui_bases.cfg` y se aplica a todas las geometrías de HUD.

## Modos de experiencia (solo Admin)

- `original`: reglas habituales del juego.
- `terror`: en sesiones 3D, oculta Eterium y hora, mantiene una barra fija de energía en el lugar de Eterium, desactiva el dash y hace que CTRL permita correr consumiendo energía. Al soltar CTRL, la energía se recupera. La escalada con CTRL se conserva cuando hay una superficie escalable.
- El catálogo `obtener_experiencias()` es el punto de extensión para futuros modos. El selector solo se crea si `GarliaAuth.es_admin()` confirma una sesión con rol Admin.

## Detección automática de HUD

No existe un selector manual de 2D/3D. `obtener_modo_presentacion_actual()` resuelve el tipo de HUD con el contexto del runtime:

- `first_person_player` dentro de la escena activa: 3D normal o 3D Terror según la experiencia.
- `expedicion:saltus`: 2D lateral.
- Otras zonas 2D: 2D de todas direcciones.

La detección se actualiza al cambiar de zona. Las preferencias visuales y de experiencia se guardan fuera de la partida, en `user://ui_bases.cfg`.

## Fuentes visuales preservadas

- 2D: `scenes/ui/hud/hud.tscn` y `scripts/ui/hud/hud.gd`.
- 2D lateral: la misma base 2D, con el comportamiento contextual de Saltus.
- 3D: `FirstPerson3DHUD`, con marcadores y estado del dash; Terror reemplaza el dash por energía.

## Perfiles locales por zona

Añade `UIBaseScope` como nodo hijo de la escena o zona que necesite ocultar información del HUD. En el Inspector activa, por ejemplo, `ocultar_eterium` y `ocultar_hora`. El perfil se aplica al entrar y se restaura al salir.

También se puede controlar desde código:

```gdscript
var hud := get_tree().get_first_node_in_group("hud")
if is_instance_valid(hud):
	hud.establecer_perfil_local({
		"mostrar_eterium": false,
		"mostrar_hora": false,
	})

# Al terminar la zona:
if is_instance_valid(hud):
	hud.restablecer_perfil_local()
```
