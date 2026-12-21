shader_type spatial;
render_mode cull_disabled;
// Figur und Fahrzeug: Farbe, Lichtstufen, Glanzpunkt und heller Rand.
#define TOON_GLOSS 0.7
#include "res://shaders/toon.gdshaderinc"
uniform vec3 color : source_color = vec3(1.0);

void fragment() {
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float rim = smoothstep(0.70, 0.74, 1.0 - max(dot(NORMAL, VIEW), 0.0));
	EMISSION = (color * 0.5 + 0.12) * rim * 0.45;
}
