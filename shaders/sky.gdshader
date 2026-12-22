shader_type sky;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 up_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 east = vec3(1.0, 0.0, 0.0);
uniform vec3 north = vec3(0.0, 0.0, 1.0);
uniform vec3 sun_dir = vec3(0.0, 0.5, 0.8);
uniform vec3 horizon_color = vec3(0.9, 0.66, 0.55);
uniform vec3 zenith_color = vec3(0.2, 0.38, 0.7);
uniform vec3 glow_color = vec3(1.0, 0.62, 0.3);
uniform float night = 0.0;
uniform vec2 drift;

void sky() {
	float raw = dot(EYEDIR, up_dir);
	float y = max(raw, 0.0);
	vec3 col = mix(horizon_color, mix(horizon_color, zenith_color, 0.55), smoothstep(0.0, 0.22, y));
	col = mix(col, zenith_color, smoothstep(0.12, 0.8, y));
	float s = max(dot(EYEDIR, sun_dir), 0.0);
	col += glow_color * pow(s, 6.0) * 0.18 * (1.0 - night);
	col = mix(col, glow_color * vec3(1.0, 1.02, 1.0) + 0.1, (smoothstep(0.985, 0.9855, s) * 0.3 + smoothstep(0.994, 0.9943, s) * 0.4) * (1.0 - night));
	vec3 g = floor(EYEDIR * 190.0);
	float star = fract(sin(dot(g, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	col += step(0.9965, star) * night * smoothstep(0.02, 0.3, y) * (0.5 + 0.5 * fract(star * 777.0));
	if (raw > -0.02) {
		col = mix(col, vec3(1.0, 0.95, 0.82) * 1.6, smoothstep(0.9982, 0.9989, s));
	}
	if (raw > 0.02) {
		// Anime-Wolken: klare Kante, helle Oberseite, farbiger Schatten
		vec2 p = vec2(dot(EYEDIR, east), dot(EYEDIR, north)) / (raw + 0.18) * 0.13 + drift;
		vec2 to_sun = vec2(dot(sun_dir, east), dot(sun_dir, north)) * 0.012;
		float n = texture(noise_tex, p + TIME * 0.0008).r * 0.7 + texture(noise_tex, p * 4.0 - TIME * 0.0012).r * 0.3;
		float m = texture(noise_tex, p + to_sun + TIME * 0.0008).r * 0.7 + texture(noise_tex, (p + to_sun) * 4.0 - TIME * 0.0012).r * 0.3;
		float far = smoothstep(0.02, 0.16, raw);
		float cl = smoothstep(0.545, 0.60, n) * far;
		float lit = smoothstep(-0.018, 0.016, n - m + 0.010);
		vec3 bright = mix(vec3(1.0, 0.98, 0.95), glow_color + 0.35, 0.18);
		vec3 dim = mix(zenith_color, vec3(0.93, 0.93, 0.96), 0.72);
		vec3 cloud = mix(mix(dim, bright, lit), mix(vec3(0.15, 0.18, 0.34), vec3(0.24, 0.28, 0.46), lit), night);
		col = mix(col, cloud, cl * 0.95);
	}
	COLOR = pow(col, vec3(1.45));
}
