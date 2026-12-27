shader_type spatial;
render_mode cull_disabled;
// Häuser und Ruinen: Farbe je Ecke, das Muster entsteht aus der Lage auf der Fläche.
// COLOR.a: 0.25 = Bruchstein mit Moos, 0.5 = Holz und Bretter, 0.75 = Dachziegel, 1 = glatt verputzt
#include "res://shaders/look.gdshaderinc"
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float night = 0.0;
varying vec3 pos;
varying vec3 nrm;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void vertex() {
	pos = VERTEX;
	nrm = NORMAL;
}

void fragment() {
	vec3 a = abs(nrm);
	vec2 uv = a.y > max(a.x, a.z) ? pos.xz : (a.x > a.z ? pos.zy : pos.xy);
	float dist = length(VERTEX);
	float fine = 1.0 - smoothstep(35.0, 130.0, dist);
	float blot = texture(noise_tex, uv * 0.045).r;
	float grain = texture(noise_tex, uv * 0.21).r;
	vec3 c = COLOR.rgb;
	int kind = int(COLOR.a * 4.0 + 0.5);
	c *= (kind == 4 ? 0.95 : 0.86) + (kind == 4 ? 0.07 : 0.28) * smoothstep(0.42, 0.6, blot);
	if (kind == 1) {
		vec2 g = uv / vec2(1.5, 0.75);
		g += (vec2(blot, grain) - 0.5) * 0.22;
		g.x += 0.5 * mod(floor(g.y), 2.0);
		vec2 f = fract(g);
		float joint = min(min(f.x, 1.0 - f.x) * 2.0, min(f.y, 1.0 - f.y));
		c *= mix(1.0, 0.8 + 0.34 * hash(floor(g)), fine);
		c *= mix(1.0, 0.62 + 0.38 * smoothstep(0.03, 0.09, joint), fine);
		c *= 0.9 + 0.2 * smoothstep(0.45, 0.6, grain);
		float moss = smoothstep(0.35, 0.8, nrm.y) * smoothstep(0.42, 0.50, blot) + smoothstep(0.60, 0.66, blot) * 0.75;
		c = mix(c, vec3(0.42, 0.56, 0.24) * (0.8 + 0.4 * grain), clamp(moss, 0.0, 1.0));
	} else if (kind == 2) {
		float plank = floor(uv.x / 0.32);
		c *= mix(1.0, 0.86 + 0.24 * hash(vec2(plank, 3.0)), fine);
		c *= mix(1.0, 0.7 + 0.3 * smoothstep(0.0, 0.1, fract(uv.x / 0.32)), fine);
	} else if (kind == 3) {
		vec2 t = vec2(a.x > a.z ? pos.z : pos.x, length(vec2(pos.y, a.x > a.z ? pos.x : pos.z)) ) / vec2(0.42, 0.5);
		t.x += 0.5 * mod(floor(t.y), 2.0);
		vec2 f = fract(t);
		float round_edge = f.y - 0.35 * pow(abs(f.x - 0.5) * 2.0, 2.0);
		c *= mix(1.0, 0.84 + 0.26 * hash(floor(t)), fine);
		c *= mix(1.0, 0.68 + 0.32 * smoothstep(-0.05, 0.12, round_edge), fine);
	}
	// Fenster sind reines Gelb und leuchten nachts.
	float window = step(0.99, COLOR.r) * step(COLOR.b, 0.31);
	big_shade = shade_at((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	ALBEDO = shaded(lin(c), big_shade);
	EMISSION = window * vec3(1.0, 0.62, 0.25) * (0.12 + 0.9 * night);
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
	SKY_LIGHT
}
