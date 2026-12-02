shader_type canvas_item;

// Deforma la muestra del propio atlas Marino.png.
// La coordenada de mundo mantiene la fase de la onda continua entre tiles.
varying vec2 posicion_mundo;

uniform float intensidad_onda : hint_range(0.0, 0.35) = 0.19;
uniform float escala_onda : hint_range(0.005, 0.08) = 0.025;
uniform float velocidad_onda : hint_range(0.0, 2.0) = 0.42;
uniform float desplazamiento_uv : hint_range(0.0, 0.08) = 0.045;

void vertex() {
	posicion_mundo = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = posicion_mundo;
	float tiempo = TIME * velocidad_onda;

	float fase_larga = p.y * escala_onda + p.x * escala_onda * 0.34 - tiempo;
	float fase_cruzada = p.x * escala_onda * 0.58 + tiempo * 0.31;
	float fase_corta = (p.x - p.y * 0.28) * escala_onda * 1.9 + tiempo * 1.25;

	// UV del atlas Marino.png: 4 x 4 regiones de 32 px.
	// La deformación queda dentro de la celda para no muestrear tiles vecinos.
	vec2 origen_tile = floor(UV * 4.0) / 4.0;
	vec2 uv_local = fract(UV * 4.0);
	float onda_horizontal = sin(fase_larga + sin(fase_cruzada) * 0.42);
	float onda_vertical = cos(fase_larga * 0.73 - fase_cruzada * 0.31);
	uv_local.x += onda_horizontal * desplazamiento_uv;
	uv_local.y += onda_vertical * desplazamiento_uv * 0.42;
	uv_local = clamp(uv_local, vec2(0.012), vec2(0.988));

	vec2 uv_deformada = origen_tile + uv_local / 4.0;
	vec4 base = texture(TEXTURE, uv_deformada) * COLOR;

	// La luz acompaña la deformación del agua; no se dibujan crestas superpuestas.
	float cresta = smoothstep(0.18, 0.92, onda_horizontal);
	float reflejo = smoothstep(0.70, 0.98, sin(p.y * escala_onda * 1.56 - p.x * escala_onda * 0.48 + tiempo * 0.72) * 0.5 + 0.5);
	float brillo = smoothstep(0.66, 0.96, sin(fase_corta) * 0.5 + 0.5);
	float pulso = onda_horizontal * 0.5 + 0.5;

	base.rgb *= 1.0 + (pulso - 0.5) * intensidad_onda;
	base.rgb += vec3(0.10, 0.17, 0.20) * cresta * intensidad_onda * 0.24;
	base.rgb += vec3(0.15, 0.21, 0.22) * reflejo * intensidad_onda * 0.16;
	base.rgb += vec3(0.12, 0.20, 0.22) * brillo * intensidad_onda * 0.10;
	COLOR = base;
}
