shader_type spatial;
render_mode cull_disabled;
// Fahrbahn einer Strecke. UV = Meter rechts der Mitte und Meter ab Start, UV2.x = halbe Breite,
// UV2.y = 1 an Wänden und Kanten. COLOR.r = Nähe zur Absprungkante, COLOR.g = Schräglage und Halfpipe,
// COLOR.b = Schattenabschnitt, COLOR.a = 0 im beleuchteten Bunker.
#include "res://shaders/look.gdshaderinc"

float line(float x, float at, float width, float px) {
	return smoothstep(width * 0.5 + px, width * 0.5, abs(x - at));
}

void fragment() {
	float x = UV.x;
	float a = abs(x);
	float w = UV2.x;
	float px = max(fwidth(UV.x), 0.02);
	float py = max(fwidth(UV.y), 0.02);
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(60.0, 260.0, dist);
	// Platten aus hellem Stein, in Kurven und Röhren wärmer
	vec3 c = mix(vec3(0.50, 0.50, 0.53), vec3(0.74, 0.58, 0.44), COLOR.g);
	vec2 cell = floor(vec2(x / 4.0, UV.y / 8.0));
	float tone = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	c *= 1.0 + (tone - 0.5) * 0.10 * near;
	float joint = max(1.0 - smoothstep(0.05, 0.05 + py, min(fract(UV.y / 8.0), 1.0 - fract(UV.y / 8.0)) * 8.0),
		1.0 - smoothstep(0.04, 0.04 + px, min(fract(x / 4.0), 1.0 - fract(x / 4.0)) * 4.0));
	c = mix(c, c * 0.78, joint * near);
	// Pfeile zeigen in Fahrtrichtung, vor der Kante dicht und kräftig
	float gap = 48.0;
	float arrow = smoothstep(1.4 + py, 1.4, abs(fract((UV.y + a * 0.9) / gap) - 0.5) * gap) * step(a, w * 0.34);
	c = mix(c, vec3(0.96, 0.95, 0.90), arrow * 0.45 * (1.0 - smoothstep(400.0, 900.0, dist)) * (1.0 - COLOR.r));
	float hot = smoothstep(2.0 + py, 2.0, abs(fract((UV.y + a * 0.9) / 12.0) - 0.5) * 12.0);
	c = mix(c, mix(vec3(1.0, 0.72, 0.16), vec3(0.98, 0.36, 0.14), smoothstep(0.5, 1.0, COLOR.r)), hot * smoothstep(0.05, 0.3, COLOR.r));
	// Rand: orange-weiß gestreift, bleibt auch von weitem lesbar
	float stripe = mix(step(0.5, fract(UV.y / 10.0)), 0.35, smoothstep(250.0, 700.0, dist));
	c = mix(c, mix(vec3(1.0, 0.42, 0.14), vec3(0.98, 0.96, 0.92), stripe), smoothstep(w - 1.3 - px, w - 1.3, a));
	c = mix(c, vec3(0.45, 0.40, 0.38), UV2.y);
	big_shade = mix(shade_at((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz), shade_on, COLOR.b);
	// Im Bunker kommt das Licht von den Lampen, nicht von Sonne und Himmel.
	float lamps = 1.0 - COLOR.a;
	big_shade *= COLOR.a;
	ALBEDO = shaded(lin(c), big_shade) * (1.0 - 0.75 * lamps);
	EMISSION = lin(c) * vec3(1.0, 0.90, 0.78) * 0.62 * lamps;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = 0.6;
	SPECULAR = 0.4;
	SKY_LIGHT
}
