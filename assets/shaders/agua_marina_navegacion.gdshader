shader_type canvas_item;

// La superficie se desplaza desde el vertex shader.
// Cada vértice usa coordenadas globales: los bordes de tiles vecinos
// reciben exactamente el mismo desplazamiento y el mar permanece unido.
varying vec2 posicion_mundo;

uniform float amplitud_horizontal : hint_range(0.0, 5.0) = 1.8;
uniform float amplitud_vertical : hint_range(0.0, 6.0) = 3.0;
uniform float escala_onda : hint_range(0.002, 0.04) = 0.014;
uniform float velocidad_onda : hint_range(0.0, 2.0) = 0.55;

void vertex() {
	vec2 mundo = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	float tiempo = TIME * velocidad_onda;

	float fase_a = mundo.x * escala_onda + mundo.y * escala_onda * 0.31 - tiempo;
	float fase_b = mundo.y * escala_onda * 0.82 - mundo.x * escala_onda * 0.24 + tiempo * 0.73;

	// Deformación geométrica del propio TileMapLayer; no crea una capa de olas.
	VERTEX.x += sin(fase_b) * amplitud_horizontal;
	VERTEX.y += sin(fase_a + sin(fase_b * 0.57) * 0.35) * amplitud_vertical;

	posicion_mundo = mundo;
}

void fragment() {
	// Se conserva el píxel original del atlas Marino.png.
	// El movimiento visible proviene de la geometría desplazada en vertex().
	COLOR = texture(TEXTURE, UV) * COLOR;
}
