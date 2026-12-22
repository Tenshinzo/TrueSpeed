shader_type spatial;
render_mode unshaded, cull_disabled;
// Fels rund um die Röhre mit leuchtenden Kristalladern. UV2.x = Tiefe unter dem Gelände
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

void fragment() {
	if (UV2.x < -0.4) {
		discard;
	}
	float dist = length(VERTEX);
	vec2 q = vec2(UV.x * 50.0, UV.y);
	float broad = texture(noise_tex, q * 0.006).r;
	float mid = texture(noise_tex, q * 0.031).r;
	float layer = smoothstep(0.42, 0.58, fract(UV.x * 7.0 + broad * 3.0));
	vec3 rock = mix(vec3(0.09, 0.08, 0.15), vec3(0.17, 0.15, 0.25), layer);
	rock = mix(rock, vec3(0.24, 0.21, 0.32), smoothstep(0.58, 0.62, mid));
	// Adern: schmale Linien auf einer Höhenlinie des Rauschens
	float vein = 1.0 - smoothstep(0.004, 0.014, abs(texture(noise_tex, q * 0.013 + 0.37).r - 0.52));
	vec3 glow = mix(vec3(0.25, 0.95, 1.0), vec3(1.0, 0.42, 0.85), smoothstep(0.4, 0.6, texture(noise_tex, q * 0.0017).r));
	rock = mix(rock, glow, vein * (0.65 + 0.2 * sin(TIME * 1.5 + UV.y * 0.05)));
	// Tageslicht an den Öffnungen
	rock += vec3(0.30, 0.32, 0.30) * smoothstep(9.0, 0.0, UV2.x) * (1.0 - vein);
	ALBEDO = pow(mix(rock, vec3(0.10, 0.10, 0.19), smoothstep(200.0, 1500.0, dist) * 0.6), vec3(1.3));
}
