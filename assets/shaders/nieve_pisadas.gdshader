shader_type canvas_item;

// Huellas temporales comprimidas en la nieve existente de Froslia.
// No crea sprites ni texturas: modifica únicamente los píxeles del TileMap.
varying vec2 posicion_mundo;
uniform vec4 huellas[16];
uniform int cantidad_huellas = 0;

void vertex() {
	posicion_mundo = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 base = texture(TEXTURE, UV) * COLOR;
	vec2 pixel_mundo = floor(posicion_mundo / 2.0) * 2.0;
	float compresion = 0.0;
	float nieve_suelta = 0.0;
	for (int i = 0; i < 16; i++) {
		if (i >= cantidad_huellas) { break; }
		vec4 huella = huellas[i];
		vec2 diferencia = pixel_mundo - huella.xy;
		float c = cos(huella.w);
		float s = sin(huella.w);
		vec2 local = vec2(c * diferencia.x + s * diferencia.y, -s * diferencia.x + c * diferencia.y);
		float forma = 1.0 - smoothstep(0.72, 1.0, length(vec2(local.x / 2.7, local.y / 5.2)));
		float vida = 1.0 - smoothstep(0.0, 3.2, huella.z);
		compresion = max(compresion, forma * vida);
		float halo = (1.0 - smoothstep(5.0, 10.0, length(diferencia))) * (1.0 - smoothstep(0.0, 0.42, huella.z));
		nieve_suelta = max(nieve_suelta, halo);
	}
	base.rgb = mix(base.rgb, vec3(0.58, 0.69, 0.79), compresion * 0.30);
	base.rgb *= 1.0 - compresion * 0.13;
	base.rgb = mix(base.rgb, vec3(0.94, 0.98, 1.0), nieve_suelta * 0.075);
	COLOR = base;
}
