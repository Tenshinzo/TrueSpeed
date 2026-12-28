#[compute]
#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D source;
layout(set = 0, binding = 1) uniform sampler2D depth_tex;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D target;
layout(push_constant, std430) uniform Params {
	vec4 mx;
	vec4 my;
	vec4 mz;
	vec4 mo;       // Blick jetzt -> Blick im letzten Bild. In w: Fahrtrichtung und Höhe des Runners über dem Boden
	vec4 keep;     // der Runner
	vec4 lens;     // tan jetzt, tan vorher, nah, fern
	vec4 set;      // Belichtung, Proben, Breite, Höhe
	vec4 up;       // oben
} p;

float view_depth(vec2 uv) {
	float d = textureLod(depth_tex, uv, 0.0).r;
	return p.lens.z * p.lens.w / (p.lens.z + d * (p.lens.w - p.lens.z));
}

vec3 place(vec2 uv, float z) {
	float a = p.set.z / p.set.w;
	return vec3((uv.x * 2.0 - 1.0) * p.lens.x * a, (1.0 - uv.y * 2.0) * p.lens.x, -1.0) * z;
}

// 0 = gehört zum Runner und bleibt scharf. Der Kasten beginnt knapp über dem Boden, sonst sähe man
// bei hohem Tempo einen Fleck scharfer Wiese mitfahren.
float outside(vec3 v) {
	vec3 d = v - p.keep.xyz;
	vec3 fwd = vec3(p.mx.w, p.my.w, p.mz.w);
	// In der Luft dreht und neigt er sich beliebig, dort ist der Kasten größer.
	float free = smoothstep(0.8, 2.5, p.mo.w);
	float y = dot(d, p.up.xyz);
	vec3 far = vec3(abs(dot(d, cross(fwd, p.up.xyz))) - mix(2.0, 4.2, free),
		max(max(0.14 - p.mo.w, -4.2) - y, y - mix(2.9, 4.2, free)),
		abs(dot(d, fwd)) - mix(2.2, 4.2, free));
	return smoothstep(0.0, 0.16, max(far.x, max(far.y, far.z)));
}

void main() {
	ivec2 at = ivec2(gl_GlobalInvocationID.xy);
	if (at.x >= int(p.set.z) || at.y >= int(p.set.w)) {
		return;
	}
	vec2 uv = (vec2(at) + 0.5) / p.set.zw;
	vec4 c = textureLod(source, uv, 0.0);
	int n = int(p.set.y);
	if (n > 0) {
		float z = view_depth(uv);
		vec3 here = place(uv, z);
		vec3 was = p.mx.xyz * here.x + p.my.xyz * here.y + p.mz.xyz * here.z + p.mo.xyz;
		vec2 v = vec2(0.0);
		if (was.z < -0.05) {
			float a = p.set.z / p.set.w;
			vec2 old = vec2(was.x / (-was.z * p.lens.y * a), -was.y / (-was.z * p.lens.y)) * 0.5 + 0.5;
			v = (uv - old) * p.set.x;
		}
		float len = length(v);
		v *= min(1.0, 0.05 / max(len, 0.00001)) * outside(here);
		if (length(v * p.set.zw) > 1.0) {
			// Leicht versetzt je Bildpunkt, damit aus den Proben kein Muster wird
			float shift = fract(52.9829189 * fract(dot(vec2(at), vec2(0.06711056, 0.00583715)))) - 0.5;
			vec3 sum = c.rgb;
			float weight = 1.0;
			for (int i = 0; i < n; i++) {
				vec2 q = uv + v * ((float(i) + 0.5 + shift) / float(n) - 0.5);
				if (q.x < 0.0 || q.y < 0.0 || q.x > 1.0 || q.y > 1.0) {
					continue;
				}
				// Der scharfe Runner darf nicht in den Hintergrund schmieren.
				float w = outside(place(q, view_depth(q)));
				sum += textureLod(source, q, 0.0).rgb * w;
				weight += w;
			}
			c.rgb = sum / weight;
		}
	}
	imageStore(target, at, c);
}
