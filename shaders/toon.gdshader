shader_type spatial;
render_mode cull_disabled;
// Einfache Teile in einer Farbe
#include "res://shaders/look.gdshaderinc"
uniform vec3 color : source_color = vec3(1.0);

void fragment() {
	big_shade = shade_at((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	ALBEDO = shaded(src(color), big_shade);
	ROUGHNESS = 0.45;
	SPECULAR = 0.5;
	SKY_LIGHT
}
