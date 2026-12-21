shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
// Dampfkegel und Bodenring beim Schallknall. UV.y läuft von innen nach außen.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float fade = 0.0;
uniform float strength = 0.9;

void fragment() {
	float n = texture(noise_tex, vec2(UV.x * 3.0, UV.y * 0.4 - TIME * 0.8)).r;
	float body = smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.7, UV.y);
	ALBEDO = vec3(0.95, 0.98, 1.0);
	// Feste Kante, die beim Verblassen ausfranst
	ALPHA = smoothstep(0.0, 0.04, body * (0.4 + n) - (1.0 - fade)) * strength;
}
