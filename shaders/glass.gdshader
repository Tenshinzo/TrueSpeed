shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
// Glasröhre. UV.x = Bogen von 0 bis 1, UV.y = Meter entlang der Bahn, COLOR.a = 0: Öffnung an einer Rampe

void fragment() {
	if (COLOR.a < 0.5) {
		discard;
	}
	float dist = length(VERTEX);
	// Rippen alle 25 m, dazwischen dünne Fugen. In der Ferne werden sie zu einem gleichmäßigen Schimmer.
	float far = smoothstep(250.0, 900.0, dist);
	float y = abs(fract(UV.y / 25.0) - 0.5) * 25.0;
	float px = max(fwidth(UV.y) * 0.5, 0.02);
	float rib = smoothstep(0.45 + px, 0.45 - px, 12.5 - y);
	rib = mix(rib, 0.05, far);
	float seam = smoothstep(0.006, 0.003, abs(fract(UV.x * 4.0 + 0.5) - 0.5)) * (1.0 - far);
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 3.0);
	// Schräge Spiegelstreifen wie auf gezeichnetem Glas
	float s = fract(UV.x * 1.6 + UV.y / 120.0);
	float shine = (smoothstep(0.10, 0.11, s) - smoothstep(0.17, 0.18, s) + smoothstep(0.20, 0.21, s) - smoothstep(0.22, 0.23, s)) * (1.0 - far);
	vec3 c = mix(vec3(0.62, 0.90, 1.0), vec3(0.95, 0.98, 1.0), shine);
	float a = 0.07 + 0.30 * edge + 0.10 * shine;
	c = mix(c, vec3(0.80, 0.86, 0.94), rib);
	c = mix(c, vec3(0.45, 0.95, 1.0), seam * (1.0 - rib));
	ALBEDO = c;
	ALPHA = max(a, max(rib * 0.92, seam * 0.5));
}
