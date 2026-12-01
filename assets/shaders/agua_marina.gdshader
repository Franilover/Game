shader_type canvas_item;

// Coordenadas de mundo para mantener una sola fase entre tiles y chunks.
// El movimiento ambiental nunca depende de la posición de la cámara.
varying vec2 posicion_mundo;

uniform float intensidad_onda : hint_range(0.0, 0.35) = 0.19;
uniform float escala_onda : hint_range(0.005, 0.08) = 0.025;
uniform float velocidad_onda : hint_range(0.0, 2.0) = 0.42;

void vertex() {
	posicion_mundo = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 base = texture(TEXTURE, UV) * COLOR;
	vec2 p = floor(posicion_mundo / 2.0) * 2.0;
	float tiempo = TIME * velocidad_onda;

	// Ondas largas que avanzan en diagonal y atraviesan los límites de cada tile.
	float fase = p.y * escala_onda + p.x * escala_onda * 0.34 - tiempo;
	float modulacion = sin(p.x * escala_onda * 0.58 + tiempo * 0.31) * 0.42;
	float onda = sin(fase + modulacion);
	float cresta = smoothstep(0.18, 0.92, onda);

	// Reflejos secundarios con otra dirección y velocidad.
	float fase_reflejo = p.y * escala_onda * 1.56 - p.x * escala_onda * 0.48 + tiempo * 0.72;
	float reflejo = smoothstep(0.70, 0.98, sin(fase_reflejo) * 0.5 + 0.5);
	float ondulacion_corta = sin((p.x - p.y * 0.28) * escala_onda * 1.9 + tiempo * 1.25);
	float brillo = smoothstep(0.66, 0.96, ondulacion_corta * 0.5 + 0.5);

	float pulso = onda * 0.5 + 0.5;
	base.rgb *= 1.0 + (pulso - 0.5) * intensidad_onda;
	base.rgb += vec3(0.10, 0.17, 0.20) * cresta * intensidad_onda * 0.72;
	base.rgb += vec3(0.15, 0.21, 0.22) * reflejo * intensidad_onda * 0.48;
	base.rgb += vec3(0.12, 0.20, 0.22) * brillo * intensidad_onda * 0.26;
	COLOR = base;
}
