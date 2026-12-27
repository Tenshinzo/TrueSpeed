// Gemeinsames Anime-Licht: klare Stufen statt weicher Verläufe.
// Dazu die großen Schatten von Bergen, die Shade.gd rund um den Spieler ausrechnet.
global uniform sampler2D shade_map : filter_linear, repeat_disable;
global uniform vec3 shade_center;
global uniform vec3 shade_u;
global uniform vec3 shade_v;
global uniform float shade_on;
// Licht eines Leuchtturms: Mitte und Radius, haven_on = wie dunkel die Nacht ringsum ist
global uniform vec4 haven;
global uniform float haven_on;
varying float big_shade;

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
	return k * (1.0 - inside) - inside * haven_on * (1.0 + seam * 0.45);
}

// Kaltes, stumpfes Licht im Schatten, damit man ihn sofort als Gefahr erkennt
vec3 shaded(vec3 c, float k) {
	vec3 dim = mix(c, c * vec3(0.52, 0.52, 0.74), max(k, 0.0));
	return dim * mix(vec3(1.0), vec3(3.3, 2.55, 1.2), max(-k, 0.0));
}

void light() {
	float d = dot(NORMAL, LIGHT);
	float lit = smoothstep(0.35, 0.5, ATTENUATION) * (1.0 - max(big_shade, 0.0));
	float k = smoothstep(0.0, 0.03, d) * 0.62 + smoothstep(0.26, 0.29, d) * 0.38;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * k * lit;
#ifdef TOON_GLOSS
	float s = max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0);
	SPECULAR_LIGHT += LIGHT_COLOR / PI * smoothstep(0.965, 0.972, s) * TOON_GLOSS * lit;
#endif
}
