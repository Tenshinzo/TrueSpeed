// Gemeinsames Licht des Spiels: PBR mit einem Himmelslicht aus Formeln. Es kostet keine Himmelsbilder
// und dreht sich mit dem Planeten mit. Dazu die großen Schatten von Bergen, die Shade.gd ausrechnet.
global uniform sampler2D shade_map : filter_linear, repeat_disable;
global uniform vec3 shade_center;
global uniform vec3 shade_u;
global uniform vec3 shade_v;
global uniform float shade_on;
// Licht eines Leuchtturms: Mitte und Radius, haven_on = wie dunkel die Nacht ringsum ist
global uniform vec4 haven;
global uniform float haven_on;
// Himmel, geschrieben von Daylight.gd
global uniform vec3 sky_up;
global uniform vec3 sky_sun;          // Richtung zur Sonne
global uniform vec3 sky_zenith;
global uniform vec3 sky_mid;
global uniform vec3 sky_horizon;
global uniform vec3 sky_floor;
global uniform vec3 sky_glow;         // Farbe rund um die Sonne
global uniform float sky_night;
varying float big_shade;

vec3 lin(vec3 c) { return pow(max(c, vec3(0.0)), vec3(2.2)); }

// 1 = im Schatten eines Berges, unter 0 = im Licht eines Leuchtturms
float shade_at(vec3 world) {
	vec3 d = world - shade_center;
	vec2 uv = vec2(dot(d, shade_u), dot(d, shade_v)) + 0.5;
	vec2 rim = min(uv, 1.0 - uv);
	float k = smoothstep(0.35, 0.65, textureLod(shade_map, uv, 0.0).r) * smoothstep(0.0, 0.06, min(rim.x, rim.y)) * shade_on;
	float gap = haven.w - distance(world, haven.xyz);
	float inside = smoothstep(-3.0, 3.0, gap) * step(1.0, haven.w);
	// Heller Saum: Hier endet das sichere Licht.
	float seam = inside * smoothstep(26.0, 6.0, gap);
	return k * (1.0 - inside) - inside * haven_on * (1.0 + seam * 0.6);
}

// Kaltes, violettes Licht im Schatten, damit man ihn sofort als Gefahr erkennt
vec3 shaded(vec3 c, float k) {
	return mix(c, c * vec3(0.42, 0.36, 0.72), max(k, 0.0));
}

// Warmes Licht eines Leuchtturms, kommt zum Eigenleuchten dazu
vec3 warm(vec3 c, float k) {
	return c * vec3(1.0, 0.66, 0.30) * max(-k, 0.0) * 0.85;
}

// Himmelsfarbe in Richtung d (Welt), je rauer, desto verwaschener
vec3 sky_at(vec3 d, float rough) {
	float y = dot(d, sky_up);
	float soft = 0.04 + rough * 0.75;
	vec3 c = mix(sky_horizon, sky_mid, smoothstep(0.0, 0.28 + soft, y));
	c = mix(c, sky_zenith, smoothstep(0.2, 0.85 + soft, y));
	float s = max(dot(d, sky_sun), 0.0);
	c += sky_glow * (pow(s, 4.0) * 0.22 + pow(s, mix(90.0, 6.0, sqrt(rough))) * mix(0.9, 0.15, rough));
	return mix(sky_floor, c, smoothstep(-soft, soft, y));
}

// Umgebungslicht für eine Fläche: hell von oben, Bodenfarbe von unten, wärmer zur Sonne hin
vec3 sky_fill(vec3 n) {
	float y = dot(n, sky_up) * 0.5 + 0.5;
	vec3 c = mix(sky_floor * 0.85, mix(sky_mid, sky_zenith, 0.35), y);
	// Steht die Sonne tief, füllt das Himmelslicht stärker auf, sonst versinkt der Boden im Schwarz.
	c *= 1.2 + 1.7 * (1.0 - smoothstep(0.02, 0.42, dot(sky_sun, sky_up)));
	return c + sky_glow * 0.10 * (dot(n, sky_sun) * 0.5 + 0.5);
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float lit = ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) {
		lit *= 1.0 - max(big_shade, 0.0);
	}
#ifdef LEAFY
	// Blätter lassen Licht durch.
	float d = max(nl * 0.65 + 0.35, 0.0) + max(-nl, 0.0) * 0.35;
	float back = pow(max(dot(VIEW, -LIGHT), 0.0), 4.0) * 0.8;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * (d + back) * lit;
#else
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * max(nl, 0.0) * lit;
#endif
#ifndef DULL
	if (nl > 0.0) {
		vec3 h = normalize(LIGHT + VIEW);
		float a = max(ROUGHNESS * ROUGHNESS, 0.003);
		float nh = max(dot(NORMAL, h), 0.0);
		float nv = max(dot(NORMAL, VIEW), 0.001);
		float q = nh * nh * (a * a - 1.0) + 1.0;
		float dd = a * a / (PI * q * q);
		float vis = 0.25 / mix(max(nl * nv, 0.02), 0.5 * (nl + nv), a);
		vec3 f0 = mix(vec3(0.04), ALBEDO, METALLIC);
		vec3 f = f0 + (1.0 - f0) * pow(1.0 - max(dot(h, LIGHT), 0.0), 5.0);
		SPECULAR_LIGHT += LIGHT_COLOR / PI * min(dd * vis, mix(24.0, 0.8, sqrt(ROUGHNESS))) * f * nl * lit;
	}
#endif
}

// Kommt ans Ende jedes fragment(): Himmelslicht, Spiegelung des Himmels, Licht der Leuchttürme
// Am Rand vereinfachter Modelle zeigt die Normale manchmal vom Auge weg. Godots Spiegelanteil wird dann
// riesig und es blitzen weiße Punkte auf, deshalb wird sie vorher zurückgedreht.
#define SKY_LIGHT { \
	NORMAL = normalize(NORMAL + VIEW * max(0.06 - dot(NORMAL, VIEW), 0.0)); \
	vec3 n_world = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz; \
	IRRADIANCE = vec4(sky_fill(n_world) * (1.0 - 0.35 * max(big_shade, 0.0)), 1.0); \
	RADIANCE = vec4(sky_at((INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz, ROUGHNESS), 1.0); \
	EMISSION += warm(ALBEDO, big_shade); \
}
