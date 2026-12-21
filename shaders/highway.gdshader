shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_opaque;

void fragment() {
	float x = abs(UV.x);
	float dist = length(VERTEX);
	float rail = smoothstep(0.86, 0.92, x);
	// Laufende Pfeile, in der Ferne ausgeblendet, damit nichts flimmert
	float arrows = smoothstep(0.42, 0.5, abs(fract(UV.y * 2.0 + x * 0.35) - 0.5)) * (1.0 - rail) * (1.0 - smoothstep(300.0, 1600.0, dist));
	float mid = smoothstep(0.05, 0.02, x);
	vec3 glow = vec3(0.30, 0.90, 1.0);
	ALBEDO = mix(vec3(0.07, 0.12, 0.22), glow, clamp(rail + arrows * 0.4 + mid * 0.7, 0.0, 1.0));
	ALPHA = clamp(0.62 + rail, 0.0, 1.0) * smoothstep(24000.0, 14000.0, dist);
}
