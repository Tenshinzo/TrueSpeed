shader_type spatial;
render_mode cull_disabled;
#define LEAFY
#define DULL
#include "res://shaders/look.gdshaderinc"
uniform vec3 pusher;            // Position der Figur
uniform float push = 0.0;       // wie stark das Gras ausweicht
uniform float reach = 118.0;
uniform vec3 up_dir = vec3(0.0, 1.0, 0.0);

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	VERTEX *= 1.0 - smoothstep(reach * 0.62, reach, distance(root, CAMERA_POSITION_WORLD));
	float t = TIME * 3.0 + float(INSTANCE_ID) * 0.7;
	VERTEX.xz += vec2(sin(t), cos(t * 0.8)) * 0.12 * VERTEX.y;
	vec3 away = root - pusher;
	float k = push * smoothstep(9.0, 1.0, length(away)) * VERTEX.y;
	// Direkt unter dem Fahrzeug liegt das Gras flach.
	VERTEX *= 1.0 - min(push, 1.0) * 0.75 * smoothstep(2.4, 1.1, length(away));
	VERTEX += transpose(mat3(MODEL_MATRIX)) * normalize(away + 0.001) * k;
}

void fragment() {
	big_shade = shade_at((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	ALBEDO = shaded(lin(COLOR.rgb) * mix(0.55, 1.25, COLOR.a), big_shade);
	NORMAL = normalize((VIEW_MATRIX * vec4(up_dir, 0.0)).xyz);
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
	SKY_LIGHT
}
