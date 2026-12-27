shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Staub, Gischt und Funken: weiche Wölkchen, die sich beim Verwehen auflösen. COLOR.a = Rest der Lebenszeit
global uniform vec3 sky_up;
global uniform vec3 sky_mid;
global uniform vec3 sky_glow;
global uniform float sky_night;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float glow = 0.0;       // Funken leuchten selbst

varying float seed;

void vertex() {
	seed = fract(float(INSTANCE_ID) * 0.618);
	mat4 m = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float a = seed * 6.28;
	MODELVIEW_MATRIX = VIEW_MATRIX * m * mat4(vec4(cos(a), sin(a), 0.0, 0.0), vec4(-sin(a), cos(a), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0))
		* mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = length(d);
	float n = texture(noise_tex, UV * 0.35 + seed).r;
	float body = smoothstep(1.0, 0.1, r + (n - 0.5) * 0.9);
	float left = COLOR.a;
	vec3 light = sky_mid * 0.9 + sky_glow * 1.1 * (1.0 - sky_night) + 0.05;
	vec3 c = pow(COLOR.rgb, vec3(2.2)) * mix(0.75, 1.1, n);
	ALBEDO = mix(c * light, c * 5.0, glow);
	ALPHA = mix(body * smoothstep(0.0, 0.7, left - (1.0 - n) * 0.35) * 0.55, smoothstep(0.35, 0.0, r) * left, glow);
}
