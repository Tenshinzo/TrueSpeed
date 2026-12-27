shader_type canvas_item;
// Zeichnet Planet und Umgebung direkt aus der Weltkarte. Minimap und Globus teilen sich den Shader.
uniform sampler2D world : filter_linear, repeat_enable, source_color;
uniform bool globe = false;
uniform vec3 up_dir = vec3(0.0, 1.0, 0.0);     // Kartenmitte
uniform vec3 fwd_dir = vec3(0.0, 0.0, -1.0);   // oben auf der Karte
uniform float sun_lon = 0.0;                   // Nacht wie in Shade.gd
uniform float reach = 0.1;                     // Minimap: Radius als Winkel
uniform float zoom = 1.0;                      // Globus
uniform vec3 road_a;
uniform vec3 road_b;
uniform vec3 road_n;
uniform vec4 road_wave;   // Stärke, Bögen, Stärke, Bögen
uniform vec2 road_shift;
uniform vec3 road2_a;
uniform vec3 road2_b;
uniform vec3 road2_n;
uniform vec4 road2_wave;
uniform vec2 road2_shift;

float road(vec3 d, vec3 a, vec3 b, vec3 n, vec4 w, vec2 s) {
	float phi = atan(dot(d, b), dot(d, a));
	float sway = w.x * sin(phi * w.y + s.x) + w.z * sin(phi * w.w + s.y);
	return abs(asin(clamp(dot(d, n), -1.0, 1.0)) - atan(sway));
}

// Sinus der Sonnenhöhe an einem Ort, unter null ist Nacht
float sun_height(vec3 d) {
	float share = d.y >= 0.0 ? (1.0 - smoothstep(0.0, 0.92, d.y)) / 3.0 : 1.0 / 3.0 + pow(min(-d.y / 0.92, 1.0), 2.0) * 2.0 / 3.0;
	float day = PI * (1.0 - share);
	float h = abs(mod(atan(-d.z, d.x) - sun_lon + PI, TAU) - PI);
	if (h < day) {
		return mix(0.22 * smoothstep(0.7, 0.92, d.y), 0.8, cos(h / day * PI * 0.5));
	}
	return -0.6 * sqrt(share) * sin((h - day) / max(PI - day, 0.0001) * PI * 0.5);
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	q.y = -q.y;
	float r = length(q);
	float px = fwidth(r);
	vec3 right = cross(fwd_dir, up_dir);
	vec3 d;
	float shade = 1.0;
	float scale;
	if (globe) {
		q /= zoom;
		float rr = dot(q, q);
		float z = sqrt(max(0.0, 1.0 - rr));
		d = normalize(right * q.x + fwd_dir * q.y + up_dir * z);
		shade = 0.72 + 0.28 * z;
		scale = 0.0055 / sqrt(zoom);
	} else {
		float a = r * reach;
		d = up_dir * cos(a) + (r > 0.0001 ? (right * q.x + fwd_dir * q.y) / r : vec3(0.0)) * sin(a);
		scale = reach * 0.022;
	}
	vec2 uv = vec2(atan(-d.z, d.x) / TAU + 0.5, 0.5 - asin(clamp(d.y, -1.0, 1.0)) / PI);
	vec3 c = textureLod(world, uv, 0.0).rgb;
	float light = smoothstep(-0.05, 0.05, sun_height(d));
	c *= mix(vec3(0.26, 0.28, 0.50), vec3(1.08, 1.04, 0.98), light) * shade;
	float off = min(road(d, road_a, road_b, road_n, road_wave, road_shift),
		road(d, road2_a, road2_b, road2_n, road2_wave, road2_shift));
	c = mix(c, vec3(0.35, 0.95, 1.0), smoothstep(scale, scale * 0.5, off));
	float edge = globe ? length(q) : r;
	float w = globe ? px / zoom : px;
	COLOR = vec4(c, 1.0);
	if (globe) {
		float halo = smoothstep(1.12, 1.0, edge) * 0.45;
		COLOR = edge < 1.0 ? COLOR : vec4(0.5, 0.8, 1.0, halo * halo * 2.0);
	} else {
		COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.98, 0.93), smoothstep(0.955 - w, 0.955, r));
		COLOR.a = smoothstep(1.0, 1.0 - w * 1.5, r) * 0.95;
	}
}
