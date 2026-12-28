shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Schwebeteilchen rund um die Kamera: Pollen, Glühwürmchen, Schnee, Sand, Funken der Nacht.
// Jedes Teilchen hat einen festen Platz in einem Kasten, der sich endlos wiederholt.
global uniform vec3 sky_mid;
global uniform vec3 sky_glow;
global uniform float sky_night;
uniform vec3 drift;             // wie weit die Kamera durch den Kasten gewandert ist
uniform vec3 streak;            // Bewegung während eines Bildes, zieht die Teilchen lang
uniform float box = 40.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float size = 0.05;
uniform float glow = 0.0;
uniform float sway = 0.6;
uniform float fade = 1.0;

varying float seen;

void vertex() {
	vec3 seed = INSTANCE_CUSTOM.xyz;
	float life = INSTANCE_CUSTOM.w;
	vec3 p = seed * box - drift;
	p += sway * vec3(sin(TIME * (0.5 + life) + life * 40.0), sin(TIME * (0.4 + seed.x) + seed.y * 30.0), cos(TIME * (0.6 + seed.z) + life * 20.0));
	p = mod(p, box) - box * 0.5;
	float away = length(p);
	seen = smoothstep(box * 0.5, box * 0.32, away) * smoothstep(0.8, 2.5, away) * fade;
	// Glühwürmchen und Funken blinken
	seen *= mix(1.0, 0.35 + 0.65 * smoothstep(-0.2, 0.7, sin(TIME * (0.8 + life * 1.6) + life * 60.0)), glow);
	vec3 at = (MODELVIEW_MATRIX * vec4(p, 1.0)).xyz;
	vec3 tail = (MODELVIEW_MATRIX * vec4(streak, 0.0)).xyz;
	vec2 dir = length(tail.xy) > 0.001 ? normalize(tail.xy) : vec2(1.0, 0.0);
	float s = size * (0.6 + 0.8 * life);
	vec2 q = VERTEX.xy * s;
	at.xy += dir * (q.x + sign(VERTEX.x) * min(length(tail.xy), 2.5) * 0.5) + vec2(-dir.y, dir.x) * q.y;
	VERTEX = (inverse(MODELVIEW_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float body = smoothstep(1.0, mix(0.35, 0.0, glow), r);
	vec3 light = sky_mid * 0.8 + sky_glow * 1.4 * (1.0 - sky_night) + 0.04;
	ALBEDO = mix(tint.rgb * light, tint.rgb * 6.0, glow);
	ALPHA = body * seen * tint.a;
}
