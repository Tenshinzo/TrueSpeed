shader_type spatial;
render_mode cull_disabled;
// Landstraße: heller, ausgefahrener Erdweg mit Grasnarbe und Steinen am Rand.
#include "res://shaders/toon.gdshaderinc"
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;

void vertex() {
	// Zur Kamera hin geschoben: bleibt an derselben Stelle im Bild, taucht aber nie ins gröbere Gelände ab.
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = length(v);
	v *= 1.0 - clamp(0.004 + d * 0.000012, 0.004, 0.03);
	VERTEX = (inverse(MODELVIEW_MATRIX) * vec4(v, 1.0)).xyz;
}

void fragment() {
	float n = texture(noise_tex, UV * 0.05).r;
	float m = texture(noise_tex, UV * 0.23).r;
	float dist = length(VERTEX);
	float x = abs(UV.x) + (n - 0.5) * 1.6 + (m - 0.5) * 1.6;
	float soft = 0.05 + dist * 0.004;
	if (x > 2.7 + soft) {
		discard;
	}
	vec3 earth = mix(vec3(0.72, 0.60, 0.44), vec3(0.82, 0.71, 0.54), smoothstep(0.42, 0.56, n * 0.5 + m * 0.5));
	earth = mix(earth, vec3(0.60, 0.48, 0.35), smoothstep(0.5, 0.2, abs(abs(UV.x) - 1.05)) * 0.55);
	earth = mix(earth, vec3(0.62, 0.70, 0.32), smoothstep(0.55, 0.62, m) * smoothstep(0.55, 0.2, abs(UV.x)) * 0.8);
	vec2 cell = floor(UV * 1.6);
	float peb = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	float pr = length(fract(UV * 1.6) - 0.5);
	earth = mix(earth, vec3(0.74, 0.71, 0.66), step(0.93, peb) * smoothstep(0.3, 0.24, pr) * (1.0 - smoothstep(40.0, 90.0, dist)));
	earth = mix(earth, vec3(0.55, 0.47, 0.28), smoothstep(2.1, 2.6, x) * 0.55);
	big_shade = shade_at((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	ALBEDO = shaded(pow(earth, vec3(1.65)), big_shade);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
