shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/toon.gdshaderinc"

void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(1.5));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
