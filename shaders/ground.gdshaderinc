// UV2.x = Höhe über dem Meer, UV2.y = Steilheit, COLOR.r = Landschaft, COLOR.g = Breitengrad,
// COLOR.b = Wüste, COLOR.a = große Farbflächen ohne Wiederholung.
// UV läuft über eine ganze Würfelseite von 0 bis 256, ein Feld ist rund 195 m groß.
#include "res://shaders/toon.gdshaderinc"
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;

vec3 pal(float b, vec3 green, vec3 gold, vec3 heath) {
	return mix(mix(green, gold, smoothstep(0.35, 0.55, b)), heath, smoothstep(0.6, 0.78, b));
}

// Harte Kante, die in der Ferne weich genug bleibt, um nicht zu flimmern
float cut(float edge, float x, float soft) {
	return smoothstep(edge - soft, edge + soft, x);
}

// Rauschen mit gedrehtem Raster. Mehrere Lagen mit krummen Maßstäben decken sich erst nach vielen Kilometern.
float turned(vec2 uv, vec2 k) {
	return texture(noise_tex, vec2(uv.x * k.x - uv.y * k.y, uv.x * k.y + uv.y * k.x)).r;
}

uniform bool submerged = false;   // Kamera unter Wasser: Meeresfläche und ihre Kachelränder ausblenden
#ifdef CUT
varying vec2 road;   // Meter neben und über der Autobahn
#endif

void vertex() {
#ifdef CUT
	road = CUSTOM0.xy;
#endif
	if (submerged && UV2.x < 0.0) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
#ifdef CUT
	if (road.y > -2.3 && length(vec2(road.x, road.y - 6.0)) < 17.0) {
		discard;
	}
#endif
	float dist = length(VERTEX);
	float soft = 0.006 + 0.10 * smoothstep(80.0, 1500.0, dist);
	// An den Kanten der Würfelseiten passen die Raster nicht zusammen, dort zählt nur noch COLOR.a.
	vec2 rim = min(UV, 256.0 - UV);
	float inside = smoothstep(0.02, 0.5, min(rim.x, rim.y));
	// Je weiter weg, desto weniger zählt das Raster, sonst sähe man es von oben.
	float broad = mix(0.5, turned(UV, vec2(0.61, 0.23)) * 0.5 + turned(UV, vec2(-0.17, 0.29)) * 0.5, inside * (1.0 - 0.75 * smoothstep(900.0, 5000.0, dist)));
	float mid = mix(0.5, turned(UV, vec2(5.3, 2.9)) * 0.6 + turned(UV, vec2(-1.7, 3.1)) * 0.4, inside * (1.0 - smoothstep(350.0, 1600.0, dist)));
	float fine = texture(noise_tex, UV * 37.0).r;
	float patch = COLOR.a + (broad - 0.5) * 0.9;
	float b = clamp(COLOR.r + (broad - 0.5) * 0.2, 0.0, 1.0);
	float h = UV2.x;
	vec3 base = pal(b, vec3(0.58, 0.71, 0.33), vec3(0.88, 0.74, 0.40), vec3(0.66, 0.57, 0.62));
	vec3 dark = pal(b, vec3(0.48, 0.64, 0.33), vec3(0.78, 0.59, 0.32), vec3(0.53, 0.47, 0.52));
	vec3 light = pal(b, vec3(0.69, 0.78, 0.38), vec3(0.95, 0.84, 0.52), vec3(0.76, 0.68, 0.68));
	// Flächige Farbinseln statt Rauschen, dazu kurze Pinselstriche in der Nähe
	float wide = 0.05 + 0.10 * smoothstep(100.0, 1500.0, dist);
	vec3 grass = mix(dark, base, cut(0.42, patch + (mid - 0.5) * 0.35, wide));
	grass = mix(grass, light, cut(0.60, patch + (mid - 0.5) * 0.35, wide));
	// Hier und da blanke Erde
	grass = mix(grass, vec3(0.70, 0.50, 0.32), cut(0.70, broad * 0.75 + mid * 0.25, 0.015 + soft * 0.5) * 0.8);
	float near = 1.0 - smoothstep(120.0, 420.0, dist);
	grass = mix(grass, dark, cut(0.66, fine, 0.03) * 0.35 * near);
	grass = mix(grass, light, cut(0.66, 1.0 - fine, 0.03) * 0.35 * near);
	// Feine Tupfen direkt vor der Figur, an ihnen liest das Auge das Tempo ab
	float close = 1.0 - smoothstep(25.0, 90.0, dist);
	float grain = texture(noise_tex, UV * 151.0).r;
	grass = mix(grass, dark, cut(0.63, grain, 0.02) * 0.55 * close);
	// Dunkelgrauer Fels in Schichten
	float layer = cut(0.5, fract(h / 13.0 + (broad - 0.5) * 1.5), 0.08) * (1.0 - smoothstep(1500.0, 5000.0, dist) * 0.7);
	vec3 rock = mix(vec3(0.40, 0.39, 0.43), vec3(0.55, 0.53, 0.55), clamp(layer * 0.7 + cut(0.5, mid, soft) * 0.4, 0.0, 1.0));
	vec3 sand = mix(vec3(0.96, 0.86, 0.66), vec3(0.90, 0.77, 0.56), cut(0.58, mid, soft));
	vec3 snow = mix(vec3(0.90, 0.93, 0.97), vec3(0.76, 0.83, 0.93), clamp(cut(0.56, mid, soft) * 0.6 + smoothstep(0.02, 0.22, UV2.y) * 0.8, 0.0, 1.0));
	// Wüste: gerippter Sand in warmen Tönen
	vec3 dune = mix(vec3(0.95, 0.78, 0.50), vec3(0.88, 0.66, 0.40), cut(0.52, mid * 0.4 + patch * 0.6, soft + 0.03));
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
		float w1 = turned(UV + TIME * 0.002, vec2(8.3, 3.1));
		float w2 = turned(UV - TIME * 0.002, vec2(-4.7, 12.1));
		float fade = 1.0 - smoothstep(150.0, 900.0, dist);
		vec3 sea = mix(vec3(0.16, 0.42, 0.68), vec3(0.21, 0.54, 0.70), cut(-26.0, h + (mid - 0.5) * 14.0, 1.0));
		sea = mix(sea, vec3(0.33, 0.68, 0.72), cut(-7.0, h + (mid - 0.5) * 5.0, 0.4));
		// Gezeichnete Wellenlinien und Schaumkante am Ufer
		float lines = 1.0 - smoothstep(0.008, 0.016, abs((w1 + w2) * 0.5 - 0.53));
		sea = mix(sea, vec3(0.93, 0.99, 1.0), lines * fade * 0.75);
		float foam = h + (w1 - 0.5) * 3.0 + sin(TIME * 1.3) * 0.25;
		sea = mix(sea, vec3(0.97, 1.0, 1.0), cut(-0.9, foam, 0.08));
		c = mix(c, sea, water);
	}
	big_shade = shade_at((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	ALBEDO = shaded(pow(c, vec3(1.65)), big_shade);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
