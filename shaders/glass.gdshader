shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;
// Glas der Modelle. COLOR = Farbe und Deckkraft, CUSTOM0.z = Leuchtkraft
#include "res://shaders/look.gdshaderinc"
uniform float power = 1.0;
varying flat float glow;

void vertex() { glow = CUSTOM0.z * 255.0 / 12.0; }

void fragment() {
	big_shade = shade_at((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	float edge = pow(max(1.0 - abs(dot(NORMAL, VIEW)), 0.0), 3.0);
	ALBEDO = lin(COLOR.rgb);
	ALPHA = clamp(COLOR.a + edge * 0.5, 0.0, 1.0);
	METALLIC = 0.3;
	ROUGHNESS = 0.06;
	EMISSION = ALBEDO * glow * power;
	SKY_LIGHT
}
