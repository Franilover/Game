shader_type canvas_item;

// Variación superficial determinista para Pradera.
// Combina iluminación escalonada y matices verdes discretos.
// El patrón usa un origen de mundo fijo por DisplayLayer para continuar entre tiles y chunks, independiente de la cámara.
varying vec2 posicion_local;
uniform vec2 origen_mundo = vec2(0.0);
uniform vec4 pisadas[8];
uniform int cantidad_pisadas = 0;

uniform float escala_mancha : hint_range(0.004, 0.05, 0.001) = 0.014;
uniform float intensidad : hint_range(0.0, 0.22, 0.005) = 0.11;
uniform float escala_detalle : hint_range(0.02, 0.16, 0.002) = 0.052;
uniform float variacion_color : hint_range(0.0, 0.6, 0.01) = 0.35;

float hash_2d(vec2 p) {
	// Hash compacto sin funciones trigonométricas: más apropiado para GPU integrada.
	return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

float ruido_valor(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);

	float a = hash_2d(i);
	float b = hash_2d(i + vec2(1.0, 0.0));
	float c = hash_2d(i + vec2(0.0, 1.0));
	float d = hash_2d(i + vec2(1.0, 1.0));

	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	posicion_local = VERTEX;
}

void fragment() {
	vec4 base = texture(TEXTURE, UV) * COLOR;

	// Cuantizar la posición evita ruido subpíxel y conserva el aspecto pixel art.
	vec2 mundo_pixel = floor((posicion_local + origen_mundo) / 2.0) * 2.0;
	float manchas = ruido_valor(mundo_pixel * escala_mancha);
	float detalle = ruido_valor(mundo_pixel * escala_detalle);
	float tono = mix(manchas, detalle, 0.22);

	// Cuatro niveles de iluminación, sin introducir colores ajenos al sprite.
	float tono_escalonado = floor(tono * 4.0) / 3.0;
	float variacion_luz = (tono_escalonado - 0.5) * intensidad;
	base.rgb *= 1.0 + variacion_luz;

	// Matices verdes muy próximos entre sí forman pequeñas zonas de hierba densa.
	float zona_color = floor(manchas * 3.0) / 2.0;
	vec3 verde_sombra = vec3(0.975, 1.018, 0.965);
	vec3 verde_sol = vec3(1.015, 1.025, 0.955);
	vec3 tinte = mix(verde_sombra, verde_sol, zona_color);
	base.rgb *= mix(vec3(1.0), tinte, variacion_color);
	base.rgb = clamp(base.rgb, vec3(0.0), vec3(1.0));

	// Pisadas efímeras: huellas discretas integradas en el propio shader del suelo.
	float marca_pisada = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= cantidad_pisadas) { break; }
		vec4 pisada = pisadas[i];
		vec2 diferencia = mundo_pixel - pisada.xy;
		float coseno = cos(pisada.w);
		float seno = sin(pisada.w);
		vec2 local = vec2(coseno * diferencia.x + seno * diferencia.y, -seno * diferencia.x + coseno * diferencia.y);
		float forma = 1.0 - smoothstep(0.72, 1.0, length(vec2(local.x / 2.4, local.y / 4.4)));
		float vigencia = 1.0 - smoothstep(0.0, 1.6, pisada.z);
		marca_pisada = max(marca_pisada, forma * vigencia);
	}
	base.rgb = mix(base.rgb, base.rgb * vec3(0.70, 0.78, 0.66), marca_pisada * 0.14);

	// La transparencia original del atlas se conserva en los bordes DualTileMap.
	COLOR = base;
}
