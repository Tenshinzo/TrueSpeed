// UV2.x = Höhe über dem Meer, UV2.y = Steilheit, COLOR.r = Landschaft, COLOR.g = Breitengrad,
// COLOR.b = Wüste, COLOR.a = große Farbflächen ohne Wiederholung.
// UV läuft über eine ganze Würfelseite von 0 bis 256, ein Feld ist rund 195 m groß.
#include "res://shaders/look.gdshaderinc"
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;

vec3 pal(float b, vec3 green, vec3 gold, vec3 heath) {
	return mix(mix(green, gold, smoothstep(0.35, 0.55, b)), heath, smoothstep(0.6, 0.78, b));
}

// Harte Kante, die in der Ferne weich genug bleibt, um nicht zu flimmern
float cut(float edge, float x, float soft) {
	return smoothstep(edge - soft, edge + soft, x);
}

// Rauschen mit gedrehtem Raster. Mehrere Lagen mit krummen Maßstäben decken sich erst nach vielen Kilometern.
float turned(vec2 uv, vec2 k) {
	return texture(noise_tex, vec2(uv.x * k.x - uv.y * k.y, uv.x * k.y + uv.y * k.x)).r;
}

// Seegang: Weltzeit in Sekunden, Länge des Tages, Reichweite der echten Wellen in Metern
global uniform vec3 sea_state;
const vec4 WAVE[4] = vec4[](vec4(0.83, 0.55, 88.0, 0.42), vec4(-0.38, 0.92, 53.0, 0.27), vec4(0.97, -0.26, 31.0, 0.15), vec4(-0.72, -0.69, 19.0, 0.07));

// Richtungen, in die UV auf der Würfelseite der Kamera wächst
uniform vec3 sea_u = vec3(1.0, 0.0, 0.0);
uniform vec3 sea_v = vec3(0.0, 0.0, 1.0);

// Große Wellen: Höhe und Steigung in beide Richtungen. Alle Spieler sehen dieselben, denn sie hängen nur an Ort und Weltzeit.
vec3 swell(vec2 uv) {
	vec2 p = uv * 195.3;
	vec3 y = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		float k = 6.28318 / WAVE[i].z;
		// Ganze Zahl von Schwingungen pro Tag, damit am Tageswechsel nichts springt
		float beat = floor(sqrt(9.8 * k) * sea_state.y / 6.28318 + 0.5) * 6.28318 / sea_state.y;
		float a = dot(p, WAVE[i].xy) * k + sea_state.x * beat;
		y += vec3(sin(a), cos(a) * k * WAVE[i].xy) * WAVE[i].w;
	}
	return y;
}

// Wie viel davon hier ankommt: nichts am Ufer, an den Rändern der Würfelseiten und in der Ferne
float swell_share(vec2 uv, float h, float dist) {
	vec2 rim = min(uv, 256.0 - uv);
	return smoothstep(-1.0, -11.0, h) * smoothstep(0.05, 0.6, min(rim.x, rim.y)) * (1.0 - smoothstep(sea_state.z * 0.45, sea_state.z + 0.01, dist));
}

uniform bool submerged = false;   // Kamera unter Wasser: Meeresfläche und ihre Kachelränder ausblenden
#ifdef CUT
varying vec2 road;   // Meter neben und über der Autobahn
#endif

void vertex() {
#ifdef CUT
	road = CUSTOM0.xy;
#endif
	if (submerged && UV2.x < 0.0) {
		VERTEX = vec3(0.0);
	} else if (UV2.x < -1.0 && sea_state.z > 1.0) {
		// Auch im Schattendurchgang zählt der Abstand zur Kamera, nicht zur Sonne.
		float away = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
		// Unter dem Board bleibt das Wasser flacher, denn gefahren wird auf der glatten Fläche.
		VERTEX += NORMAL * swell(UV).x * swell_share(UV, UV2.x, away) * mix(0.12, 1.0, smoothstep(9.0, 34.0, away));
	}
}

void fragment() {
#ifdef CUT
	if (road.y > -2.3 && length(vec2(road.x, road.y - 6.0)) < 17.0) {
		discard;
	}
#endif
	float dist = length(VERTEX);
	float soft = 0.006 + 0.10 * smoothstep(80.0, 1500.0, dist);
	// An den Kanten der Würfelseiten passen die Raster nicht zusammen, dort zählt nur noch COLOR.a.
	vec2 rim = min(UV, 256.0 - UV);
	float inside = smoothstep(0.02, 0.5, min(rim.x, rim.y));
	// Je weiter weg, desto weniger zählt das Raster, sonst sähe man es von oben.
	float broad = mix(0.5, turned(UV, vec2(0.61, 0.23)) * 0.5 + turned(UV, vec2(-0.17, 0.29)) * 0.5, inside * (1.0 - 0.75 * smoothstep(900.0, 5000.0, dist)));
	float mid = mix(0.5, turned(UV, vec2(5.3, 2.9)) * 0.6 + turned(UV, vec2(-1.7, 3.1)) * 0.4, inside * (1.0 - smoothstep(350.0, 1600.0, dist)));
	float fine = texture(noise_tex, UV * 37.0).r;
	float patch = COLOR.a + (broad - 0.5) * 0.9;
	float b = clamp(COLOR.r + (broad - 0.5) * 0.2, 0.0, 1.0);
	float h = UV2.x;
	float near = 1.0 - smoothstep(120.0, 420.0, dist);
	float close = 1.0 - smoothstep(25.0, 90.0, dist);
	float grain = texture(noise_tex, UV * 151.0).r;
	// Wiese, Steppe, Heide: weiche Flächen, nah dazu Halme und Krume
	vec3 dark = pal(b, vec3(0.24, 0.33, 0.15), vec3(0.48, 0.38, 0.20), vec3(0.34, 0.28, 0.34));
	vec3 base = pal(b, vec3(0.38, 0.46, 0.20), vec3(0.66, 0.54, 0.29), vec3(0.47, 0.38, 0.45));
	vec3 light = pal(b, vec3(0.55, 0.59, 0.28), vec3(0.80, 0.69, 0.42), vec3(0.61, 0.50, 0.55));
	float tone = patch + (mid - 0.5) * 0.7;
	vec3 grass = mix(dark, base, smoothstep(0.25, 0.52, tone));
	grass = mix(grass, light, smoothstep(0.50, 0.85, tone));
	vec3 soil = vec3(0.42, 0.31, 0.22);
	grass = mix(grass, soil * (0.8 + 0.4 * fine), smoothstep(0.64, 0.72, broad * 0.7 + mid * 0.3 + (fine - 0.5) * 0.12) * 0.85);
	grass *= 1.0 + (fine - 0.5) * 0.7 * near;
	grass *= 1.0 + (grain - 0.5) * 0.9 * close;
	// Fels in Schichten, von Wind und Wasser gezeichnet
	float layer = smoothstep(0.35, 0.65, fract(h / 13.0 + (broad - 0.5) * 1.5 + (fine - 0.5) * 0.3));
	layer = mix(layer, 0.5, smoothstep(1500.0, 5000.0, dist) * 0.7);
	vec3 rock = mix(vec3(0.33, 0.30, 0.34), vec3(0.52, 0.47, 0.47), clamp(layer * 0.6 + (mid - 0.4) * 0.9, 0.0, 1.0));
	rock *= (1.0 + (fine - 0.5) * 1.1 * near) * (1.0 + (grain - 0.5) * 0.8 * close);
	vec3 sand = mix(vec3(0.76, 0.66, 0.50), vec3(0.65, 0.54, 0.39), smoothstep(0.4, 0.7, mid)) * (1.0 + (grain - 0.5) * 0.35 * close);
	vec3 snow = mix(vec3(0.86, 0.89, 0.95), vec3(0.68, 0.74, 0.88), clamp(smoothstep(0.4, 0.7, mid) * 0.5 + smoothstep(0.02, 0.22, UV2.y) * 0.7, 0.0, 1.0));
	// Wüste: vom Wind geriffelt
	vec3 dune = mix(vec3(0.80, 0.60, 0.38), vec3(0.68, 0.46, 0.28), smoothstep(0.3, 0.7, mid * 0.4 + patch * 0.6));
	float ripple = sin((UV.x * 0.8 + UV.y) * 1400.0 + mid * 30.0 + fine * 9.0);
	dune *= 1.0 + ripple * 0.05 * close + (fine - 0.5) * 0.14 * near + (grain - 0.5) * 0.10 * close;
	float dry = smoothstep(0.42, 0.58, COLOR.b + (broad - 0.5) * 0.35 + (mid - 0.5) * 0.1);
	grass = mix(grass, dune, dry);
	rock = mix(rock, vec3(0.62, 0.38, 0.27) * (0.75 + 0.35 * smoothstep(0.3, 0.7, fract(h / 9.0 + (mid - 0.5) * 0.4))) * (1.0 + (fine - 0.5) * 0.8 * near), dry);
	float steep = smoothstep(0.085, 0.13 + soft * 0.1, UV2.y + (mid - 0.5) * 0.06 + (fine - 0.5) * 0.04 * near);
	vec3 c = mix(grass, rock, steep);
	c = mix(c, rock, cut(285.0, h + (mid - 0.5) * 90.0, 14.0 + soft * 100.0));
	float white = cut(415.0, h + (mid - 0.5) * 110.0 + (fine - 0.5) * 20.0 * near + smoothstep(0.82, 0.97, COLOR.g) * 420.0, 6.0 + soft * 100.0);
	c = mix(c, snow, white);
	float shore = cut(3.2, h + (mid - 0.5) * 4.0, 0.5 + soft * 4.0);
	c = mix(sand * mix(0.62, 1.0, smoothstep(0.2, 1.4, h)), c, shore);
	float rough = mix(0.95, 0.62, white);

	float water = smoothstep(0.08, -0.08, h);
	// Die Ableitungen stehen mit Absicht außerhalb jeder Verzweigung: Am Rand eines if sind sie auf echten
	// Grafikkarten Zufallswerte, das ergab eine schwarz-weiße Linie in 420 m Abstand rund um den Spieler.
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	float bump = fine * 0.5 * near + grain * 0.10 * close;
	float bump_x = dFdx(bump);
	float bump_y = dFdy(bump);
	// Unebenheit aus dem Rauschen, damit das Licht auch in der Fläche spielt
	vec3 r1 = cross(py, NORMAL);
	vec3 r2 = cross(NORMAL, px);
	float det = dot(px, r1);
	float deep = mix(mix(mix(0.5, 0.16, dry), 1.5, steep), 0.18, white) * (1.0 - water);
	vec3 tilted = sign(det) * (bump_x * r1 + bump_y * r2) * deep;
	vec3 rough_n = abs(det) * NORMAL - clamp(tilted, -abs(det) * 0.9, abs(det) * 0.9);
	float rough_l = dot(rough_n, rough_n);
	if (near > 0.0 && rough_l > 1e-12 && rough_l < 1e12) {
		NORMAL = rough_n / sqrt(rough_l);
	}
	if (water > 0.0) {
		float fade = 1.0 - smoothstep(150.0, 1400.0, dist);
		float w1 = turned(UV + TIME * 0.0020, vec2(8.3, 3.1));
		float w2 = turned(UV - TIME * 0.0016, vec2(-4.7, 12.1));
		float w3 = turned(UV + vec2(-TIME, TIME) * 0.0034, vec2(31.0, 17.0));
		// Tiefe: am Ufer türkis und durchsichtig, draußen dunkelblau
		vec3 sea = mix(vec3(0.03, 0.26, 0.46), vec3(0.10, 0.38, 0.52), smoothstep(-60.0, -14.0, h));
		sea = mix(sea, vec3(0.20, 0.56, 0.57), smoothstep(-16.0, -2.0, h));
		sea = mix(sea, sand * vec3(0.65, 0.85, 0.85), smoothstep(-2.6, -0.1, h) * 0.75);
		float wave = (w1 + w2) * 0.5;
		// Kleine Schaumkämme draußen, eine laufende Brandung am Ufer
		float share = swell_share(UV, h, dist);
		vec3 roll = swell(UV) * share;
		float big = roll.x;
		float caps = smoothstep(0.66, 0.74, wave * 0.75 + w3 * 0.25) * fade * 0.5;
		// Auf den Kämmen der großen Wellen bricht das Wasser, und Licht scheint türkis hindurch.
		caps = max(caps, smoothstep(0.62, 0.86, big + (w3 - 0.5) * 1.1 + (w2 - 0.5) * 0.6) * 0.8);
		sea = mix(sea, vec3(0.16, 0.56, 0.60), clamp(big * 0.6, 0.0, 0.5));
		float surge = sin(TIME * 0.9 + h * 2.4 + w1 * 5.0) * 0.5 + 0.5;
		float foam = smoothstep(-2.4, -0.1, h) * smoothstep(0.45, 0.75, surge * 0.6 + w3 * 0.55);
		foam = max(foam, smoothstep(-0.5, 0.0, h + (w3 - 0.5) * 0.7));
		sea = mix(sea, vec3(0.90, 0.95, 0.97), max(foam * fade, caps));
		c = mix(c, sea, water);
		rough = mix(rough, mix(0.10, 0.75, max(foam, caps)), water);
		vec3 up = NORMAL;
		vec3 side = normalize(cross(up, vec3(0.0, 0.0, 1.0) + up * 0.01));
		vec3 fore = cross(side, up);
		vec2 tilt = (vec2(w1 - w2, w3 - w1) * 0.16 + vec2(w3 - 0.5, w2 - w3) * 0.10) * mix(0.25, 1.0, fade);
		vec3 calm = up + side * tilt.x + fore * tilt.y;
		vec3 slope = sea_u * roll.y + sea_v * roll.z;
		calm -= (VIEW_MATRIX * vec4(slope, 0.0)).xyz * 1.6;
		NORMAL = normalize(mix(NORMAL, calm, water));
	}
	big_shade = shade_at((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	ALBEDO = shaded(lin(c), big_shade);
	SPECULAR = mix(0.25, 0.5, water);
	SKY_LIGHT
	if (water > 0.5) {
		// Wasser spiegelt nie den Boden: Was unter den Horizont zeigt, trifft die nächste Welle und dann den Himmel.
		vec3 back = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
		back += sky_up * (abs(dot(back, sky_up)) + 0.22 - dot(back, sky_up));
		RADIANCE = vec4(sky_at(normalize(back), ROUGHNESS), 1.0);
	}
}
