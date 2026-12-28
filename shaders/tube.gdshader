shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;
// Glas der Highways mit Rippen. UV.x = 0 bis 1 quer über den Bogen, UV.y = Meter entlang, COLOR.a = 0 an Rampen
#include "res://shaders/look.gdshaderinc"

void fragment() {
	float dist = length(VERTEX);
	float py = max(fwidth(UV.y), 0.02);
	float px = max(fwidth(UV.x), 0.0005);
	float along = abs(fract(UV.y / 50.0 + 0.5) - 0.5) * 50.0;
	float rib = smoothstep(0.45 + py, 0.45, along) * min(1.0, 0.9 / py);
	float beam = smoothstep(0.004 + px, 0.004, abs(abs(UV.x - 0.5) - 0.22));
	float frame = max(rib, beam) * (1.0 - smoothstep(900.0, 2500.0, dist) * 0.7);
	big_shade = shade_at((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	float edge = pow(max(1.0 - abs(dot(NORMAL, VIEW)), 0.0), 4.0);
	ALBEDO = shaded(lin(mix(vec3(0.62, 0.82, 0.90), vec3(0.80, 0.77, 0.74), frame)), big_shade);
	ALPHA = clamp(mix(0.05 + edge * 0.22, 0.95, frame), 0.0, 1.0) * COLOR.a;
	ROUGHNESS = mix(0.08, 0.5, frame);
	SPECULAR = 0.4;
	SKY_LIGHT
}
