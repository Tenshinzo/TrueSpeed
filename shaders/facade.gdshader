shader_type spatial;
// Fassade aus Glas: Hinter jedem Fenster steht ein gerechnetes Zimmer. UV = Meter entlang der Wand und Höhe.
// COLOR.rgb = Tönung, COLOR.a = Anteil beleuchteter Zimmer, CUSTOM0.z = Helligkeit
#include "res://shaders/look.gdshaderinc"
varying vec3 pos;
varying vec3 nrm;
varying flat vec4 look;
varying flat float glow;

float hash(vec3 q) { return fract(sin(dot(q, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }

void vertex() {
	pos = VERTEX;
	nrm = NORMAL;
	look = COLOR;
	glow = CUSTOM0.z * 255.0 / 12.0;
}

void fragment() {
	vec2 g = vec2(UV.x / 3.2, (1.0 - UV.y) / 3.6);
	vec2 c = floor(g);
	vec2 f = fract(g);
	vec2 fw = fwidth(g) + 0.0001;
	float far = smoothstep(0.25, 0.9, max(fw.x, fw.y));
	float id = hash(vec3(c, 3.0));
	float id2 = hash(vec3(c, 9.0));
	float on = step(1.0 - look.a, id);
	vec3 n = normalize(nrm);
	vec3 t = normalize(cross(vec3(0.0, 1.0, 0.0), n));
	vec3 v = normalize((inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - pos) * -1.0;
	vec3 room = vec3(0.9, 0.55, 0.3) * 0.55;
	if (far < 1.0) {
		vec3 d = vec3(dot(v, t), v.y, max(-dot(v, n), 0.02));
		d.xy /= vec2(3.2, 3.6);
		d.z /= 4.5;
		d.x += d.x == 0.0 ? 0.0001 : 0.0;
		d.y += d.y == 0.0 ? 0.0001 : 0.0;
		vec3 o = vec3(f, 0.0);
		vec3 k = (vec3(step(0.0, d.x), step(0.0, d.y), 1.0) - o) / d;
		float q = min(min(k.x, k.y), k.z);
		vec3 h = o + d * q;
		vec3 r = mix(vec3(0.95, 0.58, 0.30), vec3(0.85, 0.50, 0.38), id2);
		if (k.y == q) {
			r = d.y > 0.0 ? vec3(1.0, 0.78, 0.5) + vec3(2.5, 2.0, 1.3) * smoothstep(0.16, 0.12, abs(h.x - 0.5)) * smoothstep(0.4, 0.36, abs(h.z - 0.5)) : vec3(0.32, 0.22, 0.17);
		} else if (k.z == q) {
			float p = step(abs(h.x - 0.3 - 0.4 * id2), 0.14) * step(abs(h.y - 0.55), 0.13);
			r = mix(r, vec3(0.25, 0.35, 0.42) + id2 * 0.3, p) * (1.0 - 0.75 * step(h.y, 0.27) * step(abs(h.x - 0.5), 0.32));
		}
		r *= (0.55 + 0.6 * h.y) * mix(1.0, 0.6, h.z);
		r = pow(r, vec3(1.5)) * vec3(1.15, 0.85, 0.55) * 1.9;
		float curtain = step(0.55, id2) * step(f.x, 0.16 + 0.3 * hash(vec3(c, 5.0)));
		r = mix(r, vec3(0.62, 0.30, 0.12) * (0.75 + 0.25 * sin(f.x * 170.0)) * (0.6 + 0.5 * f.y), curtain);
		room = mix(r, room, far);
	}
	vec2 fr = smoothstep(vec2(0.022) + fw, vec2(0.022), min(f, 1.0 - f));
	float bar = max(fr.x, smoothstep(0.012 + fw.y, 0.012, abs(f.y - 0.78)));
	bar = max(bar, max(smoothstep(0.10 + fw.y, 0.10, f.y), smoothstep(0.012 + fw.x, 0.012, abs(f.x - 0.5))));
	bar = mix(bar, 0.2, far);
	on = mix(on, look.a, far * far);
	big_shade = shade_at((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	ALBEDO = shaded(mix(lin(look.rgb), vec3(0.033, 0.03, 0.047), bar), big_shade);
	METALLIC = mix(0.85, 0.4, bar);
	ROUGHNESS = mix(0.05 + 0.03 * id2, 0.38, bar);
	EMISSION = room * mix(0.035, 1.0, on) * glow * mix(0.6, 1.1, id2) * (1.0 - bar) * mix(0.16, 0.62, sky_night);
	SKY_LIGHT
}
