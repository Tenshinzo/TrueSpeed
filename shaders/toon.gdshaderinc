// Gemeinsames Anime-Licht: klare Stufen statt weicher Verläufe.
// Dazu die großen Schatten von Bergen, die Shade.gd rund um den Spieler ausrechnet.
global uniform sampler2D shade_map : filter_linear, repeat_disable;
global uniform vec3 shade_center;
global uniform vec3 shade_u;
global uniform vec3 shade_v;
global uniform float shade_on;
varying float big_shade;

// 1 = im Schatten eines Berges
float shade_at(vec3 world) {
	vec3 d = world - shade_center;
	vec2 uv = vec2(dot(d, shade_u), dot(d, shade_v)) + 0.5;
	vec2 rim = min(uv, 1.0 - uv);
	return smoothstep(0.35, 0.65, textureLod(shade_map, uv, 0.0).r) * smoothstep(0.0, 0.06, min(rim.x, rim.y)) * shade_on;
}

// Kaltes, stumpfes Licht im Schatten, damit man ihn sofort als Gefahr erkennt
vec3 shaded(vec3 c, float k) {
	return mix(c, c * vec3(0.52, 0.52, 0.74), k);
}

void light() {
	float d = dot(NORMAL, LIGHT);
	float lit = smoothstep(0.35, 0.5, ATTENUATION) * (1.0 - big_shade);
	float k = smoothstep(0.0, 0.03, d) * 0.62 + smoothstep(0.26, 0.29, d) * 0.38;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * k * lit;
#ifdef TOON_GLOSS
	float s = max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0);
	SPECULAR_LIGHT += LIGHT_COLOR / PI * smoothstep(0.965, 0.972, s) * TOON_GLOSS * lit;
#endif
}
