shader_type spatial;
render_mode cull_disabled;
// Blätter und Halme der Modelle. COLOR = dunkle Farbe und Anteil der hellen, CUSTOM0 = helle Farbe
#define LEAFY
#define DULL
#include "res://shaders/look.gdshaderinc"
uniform float wind = 1.0;
uniform float tint = 0.0;            // Abweichung je Baum
varying float spread;
varying vec3 tip;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float t = TIME * 1.6 + root.x * 0.3 + VERTEX.x + VERTEX.z * 1.7;
	VERTEX += vec3(sin(t), sin(t * 1.3) * 0.5, cos(t * 0.9)) * 0.05 * wind * smoothstep(0.0, 3.0, VERTEX.y);
	tip = lin(CUSTOM0.rgb);
	spread = float(INSTANCE_ID % 7) / 7.0 - 0.5;
}

void fragment() {
	vec3 c = mix(lin(COLOR.rgb), tip, COLOR.a * 0.8) * (0.75 + 0.45 * COLOR.a);
	c *= 1.0 + spread * vec3(0.35, 0.16, 0.10);
	big_shade = shade_at((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	ALBEDO = shaded(c, big_shade);
	if (!FRONT_FACING) {
		// Beide Seiten zeigen nach außen, wie die ganze Krone
		NORMAL = -NORMAL;
	}
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	SKY_LIGHT
}
