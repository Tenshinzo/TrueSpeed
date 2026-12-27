shader_type spatial;
render_mode cull_disabled;
// Figur und Fahrzeug: Farbe, Lichtstufen, Glanzpunkt und heller Rand.
#define TOON_GLOSS 0.7
#include "res://shaders/toon.gdshaderinc"
uniform vec3 color : source_color = vec3(1.0);

void fragment() {
	big_shade = shade_at((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	ALBEDO = shaded(color, big_shade);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float rim = smoothstep(0.70, 0.74, 1.0 - max(dot(NORMAL, VIEW), 0.0));
	EMISSION = (color * 0.5 + 0.12) * rim * 0.45;
}
