shader_type spatial;
render_mode cull_disabled;
// Felsgewölbe über dunklen Abschnitten. UV.x = quer von Rand zu Rand, UV.y = Meter, UV2.x = 0 innen, 1 außen
#include "res://shaders/look.gdshaderinc"

void fragment() {
	float layer = step(0.5, fract(UV.x * 7.0 + sin(UV.y * 0.05) * 0.4));
	vec3 c = mix(vec3(0.24, 0.22, 0.27), vec3(0.33, 0.30, 0.34), layer);
	big_shade = UV2.x < 0.5 ? shade_on : shade_at((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	ALBEDO = shaded(lin(c), big_shade);
	float strip = smoothstep(0.012, 0.006, min(abs(UV.x - 0.27), abs(UV.x - 0.73))) * step(0.35, fract(UV.y / 16.0));
	EMISSION = UV2.x < 0.5 ? strip * vec3(0.5, 0.35, 2.6) : vec3(0.0);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
	SKY_LIGHT
}
