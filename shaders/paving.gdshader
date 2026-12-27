shader_type spatial;
// Pflaster der Städte: große Platten mit Fugen und Pfützen, UV in Metern von der Mitte aus
#include "res://shaders/look.gdshaderinc"
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;

void vertex() {
	// Zur Kamera hin geschoben wie die Landstraße, sonst taucht es ins Gelände ab.
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v *= 1.0 - clamp(0.003 + length(v) * 0.000012, 0.003, 0.03);
	VERTEX = (inverse(MODELVIEW_MATRIX) * vec4(v, 1.0)).xyz;
}

void fragment() {
	float n = texture(noise_tex, UV * 0.021).r;
	float m = texture(noise_tex, UV * 0.11 + 0.4).r;
	float r = length(UV) + (n - 0.5) * 34.0 + (m - 0.5) * 8.0;
	if (r > 62.0) {
		discard;
	}
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(40.0, 140.0, dist);
	vec2 g = UV / vec2(1.6, 0.8);
	g.x += 0.5 * mod(floor(g.y), 2.0);
	vec2 f = min(fract(g), 1.0 - fract(g)) * vec2(1.6, 0.8);
	float joint = smoothstep(0.035, 0.015, min(f.x, f.y)) * near;
	float tone = fract(sin(dot(floor(g), vec2(12.9898, 78.233))) * 43758.5453);
	vec3 c = mix(vec3(0.34, 0.32, 0.36), vec3(0.50, 0.46, 0.48), smoothstep(0.35, 0.65, m)) * mix(1.0, 0.88 + 0.24 * tone, near);
	c = mix(c, c * 0.5, joint);
	c = mix(c, vec3(0.42, 0.44, 0.26), smoothstep(52.0, 62.0, r) * 0.7);
	float wet = smoothstep(0.56, 0.66, n * 0.65 + m * 0.35) * (1.0 - joint);
	big_shade = shade_at((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	ALBEDO = shaded(lin(c) * (1.0 - 0.45 * wet), big_shade);
	ROUGHNESS = mix(0.72, 0.07, wet);
	SKY_LIGHT
}
