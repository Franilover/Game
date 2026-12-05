# Bases reutilizables de interfaz

## Modos

- `2d_direcciones`: mundo 2D de movimiento en todas direcciones.
- `2d_lateral`: zonas 2D laterales, incluyendo Saltus.
- `3d_normal`: sesiones de exploración 3D en primera persona.

## Bases iniciales

- `original`: conserva la composición que ya tenía el juego. Las escenas y scripts originales no se duplican ni se reemplazan.
- `minima`: mantiene vida e interacción; oculta Eterium, hora, monedas y el indicador de dash. En 3D conserva los marcadores de proximidad.

Las preferencias se guardan localmente en `user://ui_bases.cfg`, fuera del guardado de la partida. Cada modo conserva su selección independiente.

## Fuentes visuales preservadas

- 2D: `scenes/ui/hud/hud.tscn` y `scripts/ui/hud/hud.gd`.
- 2D lateral: la misma base 2D, con el comportamiento contextual que ya utilizaba Saltus.
- 3D: la base HUD del runtime principal más `FirstPerson3DHUD`, que añade marcadores de proximidad y recarga del dash.

El selector de Configuración dibuja una previsualización orientativa de la composición. Los diseños finales se podrán ampliar en el catálogo sin crear una escena nueva por zona.

## Perfiles locales por zona

Añade `UIBaseScope` como nodo hijo de la escena o zona que necesite ocultar información. En el Inspector activa, por ejemplo, `ocultar_eterium` y `ocultar_hora`. El perfil se aplica al entrar y se restaura al salir.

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

Los perfiles locales se superponen a la base elegida por el usuario; no cambian ni guardan la preferencia global.
