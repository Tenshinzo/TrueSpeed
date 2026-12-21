shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/toon.gdshaderinc"
// UV.x = Winkel von Rand zu Rand (-1 bis 1), UV.y = Meter entlang der Röhre

void fragment() {
	float x = abs(UV.x);
	float dist = length(VERTEX);
	float far = smoothstep(500.0, 2500.0, dist);
	vec3 shell = vec3(0.90, 0.90, 0.93);
	vec3 orange = vec3(1.0, 0.45, 0.18);
	// Breite Segmente im Wechsel, damit das Tempo sichtbar wird
	float seg = step(0.5, fract(UV.y / 160.0));
	vec3 c = mix(shell, vec3(0.74, 0.78, 0.88), seg);
	float seam = step(0.96, fract(UV.y / 80.0)) * (1.0 - far);
	c = mix(c, vec3(0.16, 0.16, 0.26), seam);
	// Fahrspur in der Mitte mit Pfeilen nach vorn
	float lane = step(x, 0.30);
	float arrow = step(0.55, fract(UV.y / 40.0 + x * 1.2)) * lane;
	c = mix(c, mix(vec3(0.24, 0.27, 0.42), orange, arrow * (1.0 - far * 0.6)), lane);
	float edge = step(0.95, x);
	c = mix(c, vec3(0.35, 0.95, 1.0), edge);
	if (!FRONT_FACING) {
		c = mix(vec3(0.62, 0.64, 0.76), orange, step(0.90, x));
	}
	ALBEDO = pow(c, vec3(1.7));
	EMISSION = vec3(0.10, 0.75, 0.85) * edge * 0.7 + orange * arrow * 0.12;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
