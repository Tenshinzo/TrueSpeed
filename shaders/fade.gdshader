shader_type canvas_item;
// Rand im Dunkeln und das Verblassen: Das Bild wird kalt und löst sich von außen in Schwarz auf.
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform float danger = 0.0;      // 0 bis 1: wie knapp die Energie im Dunkeln ist
uniform float amount = 0.0;      // 0 bis 1: verblasst
uniform float aspect = 1.78;

void fragment() {
	vec2 q = (UV - 0.5) * vec2(aspect, 1.0) / (0.5 * aspect);
	float r = length(q);
	float n = texture(noise_tex, UV * vec2(aspect, 1.0) * 0.6 + TIME * vec2(0.013, -0.021)).r * 0.6
		+ texture(noise_tex, UV * vec2(aspect, 1.0) * 1.7 - TIME * vec2(0.03, 0.017)).r * 0.4;
	vec3 c = texture(screen, SCREEN_UV).rgb;
	float grey = dot(c, vec3(0.3, 0.55, 0.15));
	c = mix(c, vec3(grey) * vec3(0.62, 0.62, 0.95), clamp(danger * 0.45 + amount * 0.9, 0.0, 1.0));
	float beat = 0.5 + 0.5 * sin(TIME * mix(3.0, 9.0, danger));
	float reach = mix(1.45, 0.72, danger) - 0.05 * beat * danger - amount * 1.35;
	float dark = smoothstep(reach - 0.22, reach + 0.30, r + (n - 0.5) * 0.7);
	c = mix(c, vec3(0.035, 0.025, 0.09), dark * clamp(danger * 0.85 + amount * 2.0, 0.0, 1.0));
	COLOR = vec4(mix(c, vec3(0.02, 0.015, 0.05), smoothstep(0.85, 1.0, amount)), 1.0);
}
