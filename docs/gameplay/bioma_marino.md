# Bioma Marino — expedición de navegación

Estado: primera implementación integrada; requiere prueba visual y de movimiento en Godot.

## Canon y acceso

- Bioma canónico Supabase: `Marino`.
- ID: `4c7ac11b-98d2-4ef8-862c-6739f5b3ccec`.
- Textura de terreno: `res://assets/tilesets/Marino.png`.
- La opción `Mar · Navegación` aparece en la sección Biomas de la mesa del Centro de Expediciones.
- Tipo de zona: `expedicion:mar`.
- Escena: `res://scenes/world/expedicion_mar.tscn`.

No se crea una segunda definición del bioma en Supabase: se reutiliza la fila canónica existente. La expedición conserva el reino y la posición de origen para regresar a Torres o Froslia.

## Terreno y presentación

- `MarineExpedition` crea un mapa fijo de 128 × 64 celdas de agua.
- Reutiliza `WorldTerrainVisual` y la zona de terreno 4, que apunta al atlas Marino y al shader compartido `agua_marina.gdshader`.
- El shader mantiene coordenadas de mundo y anima ondas largas, reflejos y ondulaciones secundarias sobre la superficie de los tiles.
- El mapa se procesa en tandas de 512 celdas para evitar un único flush visual grande.

## Navegación

- El jugador principal permanece como actor de gameplay y conserva inventario, apariencia y cámara.
- Un barco pixel-art se dibuja bajo el personaje y sigue su posición.
- El casco gira hacia el rumbo del desplazamiento, se balancea suavemente y deja estelas laterales y ondas de proa y popa a medida que aumenta la velocidad.
- El bioma usa el multiplicador de velocidad de terreno acuático ya existente.
- Salto y dash quedan desactivados mientras se navega para evitar que el personaje abandone visualmente la cubierta.
- El retorno se realiza desde el selector de reinos; `ZoneManager.salir_expedicion()` reconoce el viaje marítimo y restaura el reino y las coordenadas de origen.

## Validación pendiente

El contrato `tests/world/test_expedition_travel_contract.gd` ahora comprueba que la mesa muestra el bioma, que la zona crea su terreno, que el jugador queda montado en el barco y que el retorno restaura la posición. Esta prueba todavía debe ejecutarse con Godot 4.7; también falta revisar en pantalla el tamaño del barco, la lectura del agua y el movimiento de las ondas.
