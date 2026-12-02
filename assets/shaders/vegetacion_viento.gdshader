shader_type canvas_item;

// Viento ambiental discreto para copas de árboles pixel-art.
// La base del sprite permanece estable; sólo se desplaza suavemente la zona superior.
uniform float wind_speed : hint_range(0.05, 1.5, 0.05) = 0.42;
uniform float wind_strength : hint_range(0.0, 1.5, 0.05) = 0.65;
uniform float wind_scale : hint_range(0.1, 3.0, 0.05) = 0.85;

void fragment() {
	float canopy_mask = 1.0 - smoothstep(0.30, 0.78, UV.y);
	float world_phase = MODEL_MATRIX[3].x * 0.013 + MODEL_MATRIX[3].y * 0.007;
	float primary_wave = sin(TIME * wind_speed + world_phase + UV.y * 2.4);
	float secondary_wave = sin(TIME * wind_speed * 0.47 + world_phase * 1.7 + UV.y * 4.1) * 0.28;
	float gust = 0.72 + 0.28 * sin(TIME * 0.16 + world_phase * 0.6);
	float displacement = (primary_wave + secondary_wave) * wind_strength * gust * canopy_mask;
	vec2 shifted_uv = UV;
	shifted_uv.x += displacement * TEXTURE_PIXEL_SIZE.x * wind_scale;
	COLOR = texture(TEXTURE, shifted_uv) * COLOR;
}
