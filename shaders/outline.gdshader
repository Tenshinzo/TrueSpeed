shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// Konturlinie: das Modell noch einmal, etwas aufgeblasen und nur von innen sichtbar.
uniform float width = 1.0;
uniform vec3 ink : source_color = vec3(0.10, 0.08, 0.16);

void vertex() {
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = distance(p, CAMERA_POSITION_WORLD);
	// Etwa gleich dick auf dem Bildschirm, in der Ferne verschwindet sie.
	p += n * clamp(d * 0.0021, 0.004, 0.16) * width * smoothstep(420.0, 160.0, d);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}

void fragment() {
	ALBEDO = ink;
}
