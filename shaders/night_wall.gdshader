shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Vorhang der Nacht. UV = Meter entlang der Grenze und über dem Boden
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float far = 1.0;

void fragment() {
	float h = max(UV.y, 0.0);
	float n1 = texture(noise_tex, vec2(UV.x * 0.0011, h * 0.0006 - TIME * 0.012)).r;
	float n2 = texture(noise_tex, vec2(UV.x * 0.0043 + TIME * 0.006, h * 0.0016 - TIME * 0.035)).r;
	// Schleier, die nach oben ausfransen
	float veil = smoothstep(0.30, 0.75, n1 * 0.6 + n2 * 0.4 + 0.12 * exp(-h * 0.02));
	float up = exp(-h * 0.0032) * smoothstep(840.0, 420.0, h);
	float foot = exp(-h * 0.10);
	float dist = length(VERTEX);
	vec3 c = mix(vec3(0.045, 0.012, 0.13), vec3(0.42, 0.12, 1.0), veil * 0.55 + foot * 0.6);
	c += vec3(0.75, 0.40, 1.0) * foot * (0.8 + 0.7 * sin(UV.x * 0.05 + TIME * 2.0 + n2 * 9.0));
	ALBEDO = c;
	// Direkt am Spieler durchsichtig, damit man beim Durchfahren etwas sieht
	ALPHA = clamp(up * (0.5 + 0.7 * veil) + foot * 0.35, 0.0, 0.88) * far * smoothstep(6.0, 60.0, dist);
}
