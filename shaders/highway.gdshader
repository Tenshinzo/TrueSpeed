shader_type spatial;
render_mode unshaded, cull_disabled;
// UV.x = Meter ab der Mitte (99 = Seitenwand), UV.y = Meter entlang der Bahn, bei Rampen UV2.x = halbe Breite
uniform bool ramp = false;

float line(float x, float at, float width, float px) {
	return smoothstep(width * 0.5 + px, width * 0.5, abs(x - at));
}

void fragment() {
	float x = UV.x;
	float px = max(fwidth(UV.x), 0.02);
	float dist = length(VERTEX);
	float dash = step(fract(UV.y / 18.0), 0.4);
	dash = mix(dash, 0.4, smoothstep(250.0, 700.0, dist));
	vec3 road = vec3(0.17, 0.19, 0.27);
	// Feine Querfugen in der Nähe, damit man das Tempo sieht
	float joint = step(fract(UV.y / 10.0), 0.03) * (1.0 - smoothstep(40.0, 160.0, dist));
	road = mix(road, vec3(0.12, 0.13, 0.20), joint);
	float white = 0.0;
	float glow;
	if (ramp) {
		float w = UV2.x;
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
	if (!ramp && abs(x) < 0.45) {
		road = vec3(0.42, 0.44, 0.54);
	}
	vec3 c = mix(road, vec3(0.97, 0.97, 0.94), white * 0.9);
	c = mix(c, vec3(0.30, 0.90, 1.0), glow);
	ALBEDO = pow(x > 50.0 ? vec3(0.42, 0.44, 0.54) : c, vec3(2.2)) * (1.0 + 2.5 * glow);
}
