shader_type canvas_item;

// Desplaza la muestra del propio atlas Marino.png para que el agua se mueva.
// La fase usa coordenadas de mundo y se mantiene continua entre tiles.
varying vec2 posicion_mundo;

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

	// Marino.png es un atlas 4x4. Se deforma la región del tile actual
	// sin tomar píxeles de las celdas vecinas del atlas.
	vec2 origen_tile = floor(UV * 4.0) / 4.0;
	vec2 uv_local = fract(UV * 4.0);
	float onda_x = sin(fase_larga + sin(fase_cruzada) * 0.42);
	float onda_y = cos(fase_larga * 0.73 - fase_cruzada * 0.31);
	uv_local.x += onda_x * desplazamiento_uv;
	uv_local.y += onda_y * desplazamiento_uv * 0.42;
	uv_local = clamp(uv_local, vec2(0.012), vec2(0.988));

	vec2 uv_deformada = origen_tile + uv_local / 4.0;
	COLOR = texture(TEXTURE, uv_deformada) * COLOR;
}
