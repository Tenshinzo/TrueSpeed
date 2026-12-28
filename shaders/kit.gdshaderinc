// Ein Material für alle festen Teile der Modelle (tools/models). Farbe und Art stehen in jeder Ecke:
// COLOR = Farbe, CUSTOM0 = Art, 1 = Gehäusefarbe / 2 = Akzentfarbe, Leuchtkraft.
// So braucht ein ganzes Haus oder Fahrzeug nur einen Zeichenaufruf.
#include "res://shaders/look.gdshaderinc"
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 body : source_color = vec3(0.925, 0.894, 0.863);
uniform vec3 accent : source_color = vec3(1.0, 0.384, 0.212);
uniform float power = 1.0;           // Leuchtende Teile: 0 = aus
uniform float wear_down = 1.0;       // Abnutzung, 0 = wie neu
#ifdef REVEAL
uniform vec2 cut = vec2(-9.0, 9.0);  // Verwandlung: Nur dieser Bereich längs der Z-Achse ist da ...
uniform float inner = 0.0;           // ... oder nur, was außerhalb liegt
#endif

varying vec3 pos;
varying vec3 nrm;
varying flat vec4 kind_a;            // Metall, Rauheit, Abnutzung, Schmutz
varying flat vec3 kind_b;            // Unebenheit, Maßstab, Leuchten
varying flat vec3 tone;

// matte shell deck paint edge steel brass rust concrete asphalt plaster corr rubber leather cloth wood rock sand snow grass crystal glow
const vec4 A[22] = {vec4(0.0, 0.96, 0.0, 0.0), vec4(0.05, 0.24, 0.0, 0.10), vec4(0.15, 0.42, 0.25, 0.35), vec4(0.0, 0.40, 0.12, 0.25),
	vec4(0.1, 0.36, 0.7, 0.1), vec4(1.0, 0.36, 0.0, 0.4), vec4(1.0, 0.28, 0.0, 0.45), vec4(0.3, 0.75, 0.6, 0.6), vec4(0.0, 0.82, 0.35, 0.5),
	vec4(0.0, 0.8, 0.3, 0.4), vec4(0.0, 0.9, 0.3, 0.35), vec4(0.65, 0.5, 0.5, 0.5), vec4(0.0, 0.7, 0.0, 0.25), vec4(0.0, 0.42, 0.3, 0.2),
	vec4(0.0, 0.95, 0.0, 0.2), vec4(0.0, 0.6, 0.3, 0.35), vec4(0.0, 0.85, 0.4, 0.35), vec4(0.0, 0.93, 0.5, 0.25), vec4(0.0, 0.7, 0.0, 0.12),
	vec4(0.0, 0.9, 0.5, 0.3), vec4(0.1, 0.12, 0.0, 0.0), vec4(0.0, 0.5, 0.0, 0.0)};
const vec2 B[22] = {vec2(0.0, 0.5), vec2(0.03, 2.0), vec2(0.1, 1.1), vec2(0.05, 2.2), vec2(0.05, 2.5), vec2(0.08, 2.0), vec2(0.08, 2.0), vec2(0.4, 0.9),
	vec2(0.35, 0.45), vec2(0.5, 0.7), vec2(0.12, 0.5), vec2(0.12, 0.6), vec2(0.1, 2.0), vec2(0.2, 3.0), vec2(0.35, 4.0), vec2(0.2, 1.5),
	vec2(0.9, 0.35), vec2(0.35, 0.4), vec2(0.3, 0.4), vec2(0.2, 0.6), vec2(0.1, 2.0), vec2(0.0, 1.0)};

void vertex() {
	pos = VERTEX;
	if (dot(NORMAL, NORMAL) < 0.1) {
		NORMAL = vec3(0.0, 1.0, 0.0);
	}
	nrm = NORMAL;
	int k = clamp(int(CUSTOM0.x * 255.0 + 0.5), 0, 21);
	kind_a = A[k];
	kind_b = vec3(B[k], CUSTOM0.z * 255.0 / 12.0 * (k == 20 ? 0.25 : 1.0));
	int who = int(CUSTOM0.y * 255.0 + 0.5);
	tone = who == 1 ? body : (who == 2 ? accent : lin(COLOR.rgb));
}

void fragment() {
	float seam = 0.0;
#ifdef REVEAL
	float inside_cut = min(pos.z - cut.x, cut.y - pos.z) * (inner > 0.5 ? -1.0 : 1.0);
	if (inside_cut < 0.0) {
		discard;
	}
	seam = smoothstep(0.14, 0.0, inside_cut);
#endif
	float dist = length(VERTEX);
	vec3 a = abs(nrm);
	vec2 uv = (a.y > max(a.x, a.z) ? pos.xz : (a.x > a.z ? pos.zy : pos.xy)) * kind_b.y * 0.12;
	float n1 = texture(noise_tex, uv).r;
	float n2 = texture(noise_tex, uv * 3.7 + 0.37).r;
	vec3 c = tone * (0.88 + 0.24 * n2);
	float metal = kind_a.x;
	float rough = kind_a.y;
	float w = smoothstep(0.62, 0.72, n1 * 0.55 + n2 * 0.45) * kind_a.z * wear_down;
	c = mix(c, c * 0.62, w);
	rough = mix(rough, 0.6, w);
	float d = kind_a.w * wear_down * smoothstep(0.40, 0.75, n1 * 0.6 + n2 * 0.25 + (0.5 - 0.5 * nrm.y) * 0.18);
	c = mix(c, vec3(0.035, 0.026, 0.03), d * 0.55);
	metal *= 1.0 - d * 0.8;
	rough = mix(rough, 0.9, d);
	float near = 1.0 - smoothstep(12.0, 60.0, dist);
	// Feine Unebenheit aus der Änderung des Rauschens am Bildschirm. Ableitungen nie in ein if, siehe ground.gdshaderinc
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	float n2x = dFdx(n2);
	float n2y = dFdy(n2);
	vec3 r1 = cross(py, NORMAL);
	vec3 r2 = cross(NORMAL, px);
	float det = dot(px, r1);
	vec3 rough_n = abs(det) * NORMAL - clamp(sign(det) * (n2x * r1 + n2y * r2) * kind_b.x * 0.10, -abs(det), abs(det)) * near;
	float rough_l = dot(rough_n, rough_n);
	if (near > 0.0 && kind_b.x > 0.02 && rough_l > 1e-14 && rough_l < 1e12) {
		NORMAL = rough_n / sqrt(rough_l);
	}
	big_shade = shade_at((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	ALBEDO = shaded(c, big_shade);
	METALLIC = metal;
	ROUGHNESS = rough;
	EMISSION = tone * kind_b.z * power + accent * seam * 14.0;
	SKY_LIGHT
}
