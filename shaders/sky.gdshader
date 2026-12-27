shader_type sky;
// Himmel des Planeten: Streuung der Luft (Rayleigh und Mie, einfach gestreut), darüber die Farben
// des Moodboards für Dämmerung und Nacht, Wolken in zwei Lagen und Sterne.
global uniform vec3 sky_up;
global uniform vec3 sky_sun;
global uniform vec3 sky_zenith;
global uniform vec3 sky_mid;
global uniform vec3 sky_horizon;
global uniform vec3 sky_floor;
global uniform vec3 sky_glow;
global uniform float sky_night;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 east = vec3(1.0, 0.0, 0.0);
uniform vec3 north = vec3(0.0, 0.0, 1.0);
uniform vec3 cloud_lit;
uniform vec3 cloud_dim;
uniform float air = 0.5;          // Anteil der gerechneten Streuung
uniform vec2 drift;

const vec3 RAY = vec3(5.8e-3, 13.5e-3, 33.1e-3);   // je Kilometer
const float MIE = 4.0e-3;

// Luftmasse in Richtung mit Höhenwinkel mu, ohne Schrittfolge (Kasten und Young)
float mass(float mu) {
	float m = max(mu, 0.0);
	return 1.0 / (m + 0.50572 * pow(96.07995 - degrees(acos(m)), -1.6364));
}

vec3 scatter(float mu, float sun_mu, float c) {
	float reach = min(mass(mu) * 8.0, 260.0);
	float phase_r = 0.0597 * (1.0 + c * c);
	float g = 0.76;
	float phase_m = 0.0796 * (1.0 - g * g) / pow(1.0 + g * g - 2.0 * g * c, 1.5);
	vec3 sum = vec3(0.0);
	float before = 0.0;
	for (int i = 0; i < 6; i++) {
		float t = (float(i) + 0.5) / 6.0;
		t *= t;
		float h = t * reach * max(mu, 0.02);
		float dr = exp(-h / 8.0);
		float dm = exp(-h / 1.2);
		float step_len = reach * (2.0 * float(i) + 1.0) / 36.0;
		float sun_mass = mass(sun_mu + 0.05);
		vec3 lost = exp(-(RAY * (t * reach * mix(1.0, dr, 0.5) + sun_mass * 8.0 * dr) + MIE * (t * reach * dm + sun_mass * 1.2 * dm)));
		sum += lost * step_len * (RAY * dr * phase_r + MIE * dm * phase_m);
	}
	return sum * smoothstep(-0.12, 0.10, sun_mu) * 20.0;
}

float cloud(vec2 u) {
	return texture(noise_tex, u).r * 0.6 + texture(noise_tex, u * 2.7 + 0.3).r * 0.26 + texture(noise_tex, u * 7.1 + 0.7).r * 0.14;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float raw = dot(d, sky_up);
	float y = max(raw, 0.0);
	float s = max(dot(d, sky_sun), 0.0);
	float sun_mu = dot(sky_sun, sky_up);
	vec3 c = mix(sky_horizon, sky_mid, smoothstep(0.0, 0.28, y));
	c = mix(c, sky_zenith, smoothstep(0.2, 0.85, y));
	// Gegenüber der Sonne wird die Dämmerung kühler.
	vec3 flat_d = d - sky_up * raw;
	vec3 flat_s = sky_sun - sky_up * sun_mu;
	float side = dot(normalize(flat_d + 0.0001), normalize(flat_s + 0.0001));
	c = mix(mix(c, mix(sky_mid, sky_zenith, 0.4), 0.55 * (1.0 - smoothstep(0.0, 0.45, y)) * (1.0 - air)), c, smoothstep(-0.5, 0.7, side));
	c = mix(c, scatter(y, sun_mu, dot(d, sky_sun)), air);
	c += sky_glow * (pow(s, 6.0) * 0.25 + pow(s, 40.0) * 0.5) * (1.0 - sky_night);
	if (raw > -0.02) {
		c += sky_glow * smoothstep(0.9990, 0.9995, s) * 18.0;
	}
	if (sky_night > 0.0 && raw > 0.0) {
		vec3 g = floor(d * 190.0);
		float star = fract(sin(dot(g, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
		c += vec3(0.8, 0.85, 1.0) * step(0.9968, star) * sky_night * smoothstep(0.02, 0.3, y) * (0.3 + 0.9 * fract(star * 777.0));
	}
	if (raw > 0.0) {
		vec2 u = vec2(dot(d, east), dot(d, north)) / (raw + 0.16) * 0.11 + drift + TIME * 0.0006;
		vec2 o = vec2(dot(sky_sun, east), dot(sky_sun, north)) * 0.012;
		float n = cloud(u);
		float k = smoothstep(0.50, 0.62, n);
		float lit = clamp(0.5 + (n - cloud(u + o)) * 9.0, 0.0, 1.0);
		lit = mix(lit, 1.0, pow(s, 3.0) * 0.6);
		float dens = smoothstep(0.0, 0.25, n - 0.50);
		vec3 cc = mix(cloud_dim, cloud_lit, lit * (1.0 - dens * 0.55));
		cc += sky_glow * pow(s, 8.0) * 0.5 * (1.0 - dens) * (1.0 - sky_night);
		c = mix(c, cc, k * smoothstep(0.01, 0.16, raw) * 0.92);
	}
	COLOR = mix(sky_horizon * 0.9, c, smoothstep(-0.10, 0.0, raw));
}
