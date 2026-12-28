shader_type spatial;
render_mode cull_disabled;
// UV.x = Meter ab der Mitte (99 = Seitenwand), UV.y = Meter entlang der Bahn, bei Rampen UV2.x = halbe Breite
#include "res://shaders/look.gdshaderinc"
uniform bool ramp = false;

float line(float x, float at, float width, float px) {
	return smoothstep(width * 0.5 + px, width * 0.5, abs(x - at));
}

void fragment() {
	float x = UV.x;
	float px = max(fwidth(UV.x), 0.02);
	float dist = length(VERTEX);
	float dash = mix(step(fract(UV.y / 18.0), 0.4), 0.4, smoothstep(250.0, 700.0, dist));
	vec3 road = vec3(0.40, 0.40, 0.46);
	// Feine Querfugen in der Nähe, damit man das Tempo sieht
	float joint = step(fract(UV.y / 10.0), 0.03) * (1.0 - smoothstep(40.0, 160.0, dist));
	road *= 1.0 - 0.25 * joint;
	float white = 0.0;
	float glow = 0.0;
	if (ramp) {
		float w = max(UV2.x, 1.0);
		white = line(abs(x), w - 0.7, 0.3, px);
		glow = smoothstep(w - 0.15, w, abs(x));
		// Große Pfeile zeigen in Fahrtrichtung, im Trichter besonders breit
		float arrow = step(abs(fract(UV.y / 60.0 + abs(x) / w * 0.12) - 0.5), 0.045) * step(abs(x), w * 0.55);
		white = max(white, arrow * (1.0 - smoothstep(350.0, 800.0, dist)) * 0.8);
	} else {
		float a = abs(x);
		white = max(line(a, 1.6, 0.3, px), line(a, 12.6, 0.3, px));
		white = max(white, line(a, 7.1, 0.25, px) * dash);
		glow = max(smoothstep(13.9, 14.0, a), 1.0 - smoothstep(0.29, 0.31, a));
	}
	if (x > 50.0) {
		road = vec3(0.62, 0.60, 0.62);
		white = 0.0;
		glow = 0.0;
	}
	vec3 c = mix(road, vec3(0.96, 0.94, 0.90), white * 0.9);
	c = mix(c, vec3(0.30, 0.86, 0.96), glow);
	big_shade = shade_at((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	ALBEDO = shaded(lin(c), big_shade);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = 0.55;
	SPECULAR = 0.4;
	SKY_LIGHT
	// In den Tunneln leuchten Rand und Linien selbst
	EMISSION += lin(c) * (glow * 1.6 + white * 0.25 + 0.05);
}
