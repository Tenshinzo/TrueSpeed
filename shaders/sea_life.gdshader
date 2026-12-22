shader_type spatial;
render_mode unshaded, cull_disabled;
// Korallen, Tang und Fische. COLOR = Farbe, UV.y = wie stark sich das Teil wiegt
uniform bool swims = false;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float phase = dot(floor(at * 0.02), vec3(3.1, 5.7, 7.3)) + float(INSTANCE_ID) * 1.7;
	if (swims) {
		// Der ganze Schwarm zieht hin und her, die Schwänze schlagen.
		VERTEX.x += sin(TIME * 7.0 + phase + VERTEX.z * 2.0) * 0.12 * UV.y;
		VERTEX += vec3(sin(TIME * 0.31 + phase) * 3.0, sin(TIME * 0.43 + phase) * 1.2, -sin(TIME * 0.17 + phase) * 9.0);
	} else {
		VERTEX.x += sin(TIME * 1.1 + phase + VERTEX.y * 0.6) * 0.28 * UV.y;
	}
}

void fragment() {
	ALBEDO = pow(COLOR.rgb * (0.72 + 0.28 * max(dot(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), 0.0)), vec3(1.3));
}
