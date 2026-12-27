shader_type spatial;
render_mode cull_disabled;
// Bäume und Felsen. UV.x < 0 = glatte Fläche, sonst Blattbüschel mit ausgeschnittenem Rand.
#include "res://shaders/toon.gdshaderinc"
uniform sampler2D leaves : filter_linear_mipmap, repeat_disable;

void vertex() {
	if (UV.x >= 0.0) {
		float t = TIME * 1.6 + MODEL_MATRIX[3].x * 0.3 + VERTEX.x + VERTEX.z * 1.7;
		VERTEX += vec3(sin(t), sin(t * 1.3) * 0.5, cos(t * 0.9)) * 0.06;
	}
}

void fragment() {
	vec3 c = COLOR.rgb;
	if (UV.x >= 0.0) {
		vec4 l = texture(leaves, UV);
		if (l.a < 0.42) {
			discard;
		}
		c *= l.r * 1.12;
	}
	big_shade = shade_at((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	ALBEDO = shaded(pow(c, vec3(1.5)), big_shade);
	// Karten zeigen auf beiden Seiten nach außen, sonst wäre jede zweite dunkel.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
