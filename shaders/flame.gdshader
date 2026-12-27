shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Strahl der Düsen: innen fast weiß, außen orange, mit Stoßwellen bei vollem Schub
uniform float heat = 0.5;

void fragment() {
	float face = abs(dot(NORMAL, VIEW));
	// UV.y läuft auf dem Mantel von der Spitze (0) zur Düse (0.5).
	float tail = clamp(UV.y * 2.0, 0.0, 1.0);
	float diamonds = 0.75 + 0.25 * sin(tail * 26.0 - TIME * 40.0) * heat;
	vec3 c = mix(vec3(1.0, 0.36, 0.08), vec3(1.0, 0.86, 0.62), pow(face, 2.0));
	ALBEDO = c * mix(2.0, 6.0, heat) * diamonds;
	ALPHA = pow(face, 1.5) * tail * 0.85;
}
