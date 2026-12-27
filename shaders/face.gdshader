shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;
// Aufgemaltes Gesicht. CUSTOM0.x = Nummer im Bild, who überstimmt sie
#include "res://shaders/look.gdshaderinc"
uniform sampler2D faces : source_color, filter_linear_mipmap, repeat_disable;
uniform int who = -1;
varying flat float id;

void vertex() { id = CUSTOM0.x * 255.0; }

void fragment() {
	int i = who >= 0 ? who : int(id + 0.5);
	vec4 c = texture(faces, (clamp(UV, vec2(0.01), vec2(0.99)) + vec2(float(i % 3), float(i / 3))) / vec2(3.0, 2.0));
	c.rgb = src(c.rgb);
	big_shade = shade_at((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	ALBEDO = shaded(c.rgb, big_shade);
	ALPHA = c.a;
	ROUGHNESS = 0.45;
	// Farbe auf dem dunklen Schild leuchtet ganz leicht nach.
	EMISSION = c.rgb * 0.12;
	SKY_LIGHT
}
