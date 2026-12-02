shader_type canvas_item;

// Viento ambiental discreto para copas de árboles pixel-art.
// La base del sprite permanece estable; sólo se desplaza suavemente la zona superior.
uniform float wind_speed : hint_range(0.05, 1.5, 0.05) = 0.42;
uniform float wind_strength : hint_range(0.0, 1.5, 0.05) = 0.65;
uniform float wind_scale : hint_range(0.1, 3.0, 0.05) = 0.85;
uniform vec2 player_world_position = vec2(-100000.0, -100000.0);
uniform vec2 player_velocity = vec2(0.0, 0.0);
uniform float player_reaction_radius : hint_range(8.0, 120.0, 1.0) = 54.0;
uniform float player_reaction_strength : hint_range(0.0, 2.0, 0.05) = 0.9;
varying vec2 posicion_mundo;

void vertex() {
	posicion_mundo = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float canopy_mask = 1.0 - smoothstep(0.30, 0.78, UV.y);
	float world_phase = posicion_mundo.x * 0.013 + posicion_mundo.y * 0.007;
	float primary_wave = sin(TIME * wind_speed + world_phase + UV.y * 2.4);
	float secondary_wave = sin(TIME * wind_speed * 0.47 + world_phase * 1.7 + UV.y * 4.1) * 0.28;
	float gust = 0.72 + 0.28 * sin(TIME * 0.16 + world_phase * 0.6);
	float displacement = (primary_wave + secondary_wave) * wind_strength * gust * canopy_mask;
	vec2 shifted_uv = UV;
	shifted_uv.x += displacement * TEXTURE_PIXEL_SIZE.x * wind_scale;

	// La vegetación cede suavemente cuando el jugador pasa cerca.
	vec2 desde_jugador = posicion_mundo - player_world_position;
	float distancia_jugador = length(desde_jugador);
	float cercania = 1.0 - smoothstep(player_reaction_radius * 0.25, player_reaction_radius, distancia_jugador);
	float movimiento_jugador = clamp(length(player_velocity) / 90.0, 0.0, 1.0);
	vec2 direccion_empuje = desde_jugador / max(distancia_jugador, 0.001);
	vec2 reaccion = direccion_empuje * player_reaction_strength * cercania * movimiento_jugador * canopy_mask;
	shifted_uv += reaccion * TEXTURE_PIXEL_SIZE * 1.35;
	COLOR = texture(TEXTURE, shifted_uv) * COLOR;
}
