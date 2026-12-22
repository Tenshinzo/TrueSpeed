shader_type spatial;
// UV2.x = Höhe über dem Meer, UV2.y = Steilheit, COLOR.r = Landschaft, COLOR.g = Breitengrad.
// UV wiederholt sich ganzzahlig über alle Kachelstufen, daher keine Nähte.
#include "res://shaders/toon.gdshaderinc"
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;

vec3 pal(float b, vec3 green, vec3 gold, vec3 heath) {
	return mix(mix(green, gold, smoothstep(0.35, 0.55, b)), heath, smoothstep(0.6, 0.78, b));
}

// Harte Kante, die in der Ferne weich genug bleibt, um nicht zu flimmern
float cut(float edge, float x, float soft) {
	return smoothstep(edge - soft, edge + soft, x);
}

void fragment() {
	float dist = length(VERTEX);
	float soft = 0.006 + 0.10 * smoothstep(80.0, 1500.0, dist);
	float broad = texture(noise_tex, UV).r;
	float mid = texture(noise_tex, UV * 7.0).r;
	float fine = texture(noise_tex, UV * 37.0).r;
	float b = clamp(COLOR.r + (broad - 0.5) * 0.14, 0.0, 1.0);
	float h = UV2.x;
	vec3 base = pal(b, vec3(0.47, 0.70, 0.36), vec3(0.88, 0.74, 0.40), vec3(0.68, 0.52, 0.74));
	vec3 dark = pal(b, vec3(0.34, 0.60, 0.35), vec3(0.78, 0.59, 0.32), vec3(0.54, 0.40, 0.65));
	vec3 light = pal(b, vec3(0.62, 0.79, 0.41), vec3(0.95, 0.84, 0.52), vec3(0.79, 0.64, 0.82));
	// Flächige Farbinseln statt Rauschen, dazu kurze Pinselstriche in der Nähe
	vec3 grass = mix(dark, base, cut(0.44, broad * 0.6 + mid * 0.4, soft));
	grass = mix(grass, light, cut(0.60, broad * 0.4 + mid * 0.6, soft));
	float near = 1.0 - smoothstep(120.0, 420.0, dist);
	grass = mix(grass, dark, cut(0.66, fine, 0.02) * 0.7 * near);
	grass = mix(grass, light, cut(0.66, 1.0 - fine, 0.02) * 0.7 * near);
	// Feine Tupfen direkt vor der Figur, an ihnen liest das Auge das Tempo ab
	float close = 1.0 - smoothstep(25.0, 90.0, dist);
	float grain = texture(noise_tex, UV * 151.0).r;
	grass = mix(grass, dark, cut(0.63, grain, 0.02) * 0.55 * close);
	vec3 rock = mix(vec3(0.55, 0.46, 0.50), vec3(0.72, 0.62, 0.60), cut(0.5, mid, soft));
	vec3 sand = mix(vec3(0.96, 0.86, 0.66), vec3(0.90, 0.77, 0.56), cut(0.58, mid, soft));
	vec3 snow = mix(vec3(0.95, 0.97, 1.0), vec3(0.80, 0.87, 0.98), cut(0.56, mid, soft));
	// Wüste: gerippter Sand in warmen Tönen
	vec3 dune = mix(vec3(0.95, 0.78, 0.50), vec3(0.88, 0.66, 0.40), cut(0.52, mid * 0.6 + broad * 0.4, soft));
	dune = mix(dune, vec3(0.80, 0.57, 0.35), cut(0.62, fine, 0.02) * 0.5 * near);
	dune = mix(dune, vec3(0.99, 0.87, 0.62), cut(0.62, grain, 0.02) * 0.6 * close);
	grass = mix(grass, dune, cut(0.5, COLOR.b + (broad - 0.5) * 0.35, 0.02 + soft * 0.5));
	rock = mix(rock, vec3(0.74, 0.47, 0.35) * (0.9 + 0.25 * cut(0.5, fract(h / 9.0), 0.05)), cut(0.5, COLOR.b, 0.2));
	vec3 c = mix(grass, rock, cut(0.10, UV2.y + (mid - 0.5) * 0.05, 0.003 + soft * 0.1));
	c = mix(c, rock, cut(285.0, h + (mid - 0.5) * 90.0, 2.0 + soft * 100.0));
	c = mix(c, snow, cut(415.0, h + (mid - 0.5) * 110.0 + smoothstep(0.82, 0.97, COLOR.g) * 420.0, 2.0 + soft * 100.0));
	c = mix(sand, c, cut(3.2, h + (mid - 0.5) * 4.0, 0.15 + soft * 4.0));

	float water = smoothstep(0.08, -0.08, h);
	if (water > 0.0) {
		float w1 = texture(noise_tex, UV * 9.0 + TIME * 0.02).r;
		float w2 = texture(noise_tex, UV * 13.0 - TIME * 0.027).r;
		float fade = 1.0 - smoothstep(200.0, 1800.0, dist);
		vec3 sea = mix(vec3(0.16, 0.42, 0.68), vec3(0.21, 0.54, 0.70), cut(-26.0, h + (mid - 0.5) * 14.0, 1.0));
		sea = mix(sea, vec3(0.33, 0.68, 0.72), cut(-7.0, h + (mid - 0.5) * 5.0, 0.4));
		// Gezeichnete Wellenlinien und Schaumkante am Ufer
		float lines = 1.0 - smoothstep(0.008, 0.016, abs((w1 + w2) * 0.5 - 0.53));
		sea = mix(sea, vec3(0.93, 0.99, 1.0), lines * fade * 0.75);
		float foam = h + (w1 - 0.5) * 3.0 + sin(TIME * 1.3) * 0.25;
		sea = mix(sea, vec3(0.97, 1.0, 1.0), cut(-0.9, foam, 0.08));
		c = mix(c, sea, water);
	}
	ALBEDO = pow(c, vec3(1.65));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
