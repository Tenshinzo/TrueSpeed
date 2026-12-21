shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/toon.gdshaderinc"
// UV.x: -1 bis 1 Fahrbahn, 2 = Kante, 3 = Unterseite. UV.y = Meter

void fragment() {
	float x = abs(UV.x);
	float dist = length(VERTEX);
	float far = smoothstep(400.0, 2000.0, dist);
	vec3 c = mix(vec3(0.27, 0.24, 0.46), vec3(0.34, 0.31, 0.55), step(0.5, fract(UV.y / 48.0)));
	vec3 yellow = vec3(1.0, 0.82, 0.25);
	float arrow = step(0.62, fract(UV.y / 24.0 + x * 0.6)) * step(x, 0.42) * (1.0 - far);
	c = mix(c, yellow, arrow);
	float edge = step(0.86, x) * step(x, 1.01);
	if (x > 1.05) {
		c = x > 2.5 ? vec3(0.55, 0.52, 0.74) : vec3(1.0, 0.42, 0.62);
	}
	vec3 pink = vec3(1.0, 0.35, 0.62);
	c = mix(c, pink, edge);
	ALBEDO = pow(c, vec3(1.7));
	EMISSION = pow(pink, vec3(1.7)) * edge * 0.6;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
