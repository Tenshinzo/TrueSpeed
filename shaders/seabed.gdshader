shader_type spatial;
render_mode unshaded, cull_disabled;
// Meeresgrund an der Autobahn und die Wasserfläche darüber, von unten gesehen. UV2.x = Höhe, UV2.y = 1: Oberfläche
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

varying vec3 face;

void vertex() {
	face = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	if (UV2.y > 0.5) {
		if (dot(face, VIEW) < 0.0) {
			discard;
		}
		float a = texture(noise_tex, UV * 0.010 + TIME * 0.011).r;
		float b = texture(noise_tex, UV.yx * 0.013 - TIME * 0.013).r;
		float line = 1.0 - smoothstep(0.012, 0.05, abs(a - b));
		ALBEDO = pow(mix(vec3(0.10, 0.45, 0.62), vec3(0.55, 0.92, 0.95), line * 0.8), vec3(2.0));
	} else {
		float broad = texture(noise_tex, UV * 0.004).r;
		float mid = texture(noise_tex, UV * 0.027).r;
		vec3 sand = mix(vec3(0.52, 0.62, 0.52), vec3(0.68, 0.72, 0.56), smoothstep(0.46, 0.5, mid));
		sand = mix(sand, vec3(0.16, 0.36, 0.38), smoothstep(0.56, 0.60, broad + (mid - 0.5) * 0.3));
		// Lichtnetz vom bewegten Wasser
		float net = 1.0 - smoothstep(0.0, 0.05, abs(texture(noise_tex, UV * 0.021 + TIME * 0.012).r - texture(noise_tex, UV.yx * 0.019 - TIME * 0.012).r));
		sand += vec3(0.20, 0.26, 0.20) * net * smoothstep(-90.0, -10.0, UV2.x);
		ALBEDO = pow(sand * vec3(0.55, 0.85, 1.0), vec3(2.0));
	}
}
