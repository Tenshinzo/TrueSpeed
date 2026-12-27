shader_type canvas_item;
// Unschärfe am Bildrand (ohne die volle Bewegungsunschärfe) und die Druckwelle beim Schallknall.
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float amount = 0.0;
uniform float shock = 1.0;      // 0 = Knall, 1 = vorbei
uniform float aspect = 1.78;

void fragment() {
	vec2 d = SCREEN_UV - vec2(0.5, 0.52);
	vec2 q = vec2(d.x * aspect, d.y);
	float r = length(q);
	// Glasartiger Ring, der nach außen läuft
	float ring = shock * 1.5;
	float w = 0.10 + shock * 0.12;
	float wave = (1.0 - smoothstep(0.0, w, abs(r - ring))) * (1.0 - shock);
	vec2 bend = normalize(d + 0.0001) * wave * 0.055;
	float edge = smoothstep(0.18, 0.72, length(d)) * amount;
	vec3 c = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		c += texture(screen_tex, SCREEN_UV - bend - d * edge * 0.045 * float(i) / 7.0).rgb;
	}
	c /= 8.0;
	c = mix(c, vec3(1.0), smoothstep(0.55, 0.6, wave) * 0.8);
	COLOR = vec4(c, 1.0);
}
