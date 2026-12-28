shader_type spatial;
render_mode cull_disabled;
// Felsgewölbe über dunklen Abschnitten. UV.x = quer von Rand zu Rand, UV.y = Meter, UV2.x = 0 innen, 1 außen, UV2.y = 1 im beleuchteten Bunker
#include "res://shaders/look.gdshaderinc"

// Bunker: Betonplatten, Rippen, Warnstreifen am Boden und warme Lichtbänder. Ohne Ableitungen, siehe ground.gdshaderinc.
void bunker(vec2 uv, out vec3 c, out vec3 glow) {
	vec2 cell = vec2(uv.x * 14.0, uv.y / 8.0);
	vec2 f = fract(cell);
	float tone = fract(sin(dot(floor(cell), vec2(12.99, 78.23))) * 43758.5);
	float seam = smoothstep(0.0, 0.03, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y) * 4.0));
	c = vec3(0.50, 0.50, 0.53) * (0.86 + 0.16 * tone) * mix(0.6, 1.0, seam);
	float rib = smoothstep(0.055, 0.045, abs(fract(uv.y / 32.0) - 0.5));
	c = mix(c, vec3(0.27, 0.28, 0.33), rib);
	float low = min(uv.x, 1.0 - uv.x);
	float band = step(0.185, low) * step(low, 0.215);
	c = mix(c, mix(vec3(0.95, 0.45, 0.12), vec3(0.13, 0.12, 0.16), step(0.5, fract(uv.y / 3.0 + low * 14.0))), band);
	float lamp = smoothstep(0.014, 0.008, abs(low - 0.36)) * step(0.12, f.y) * (1.0 - rib);
	// Hier drinnen scheint keine Sonne, das Licht kommt allein von den Bändern.
	glow = lin(c) * vec3(1.0, 0.91, 0.80) * (1.05 + 0.8 * smoothstep(0.26, 0.0, abs(low - 0.36))) + lamp * vec3(3.4, 2.1, 1.0);
}

void fragment() {
	float layer = step(0.5, fract(UV.x * 7.0 + sin(UV.y * 0.05) * 0.4));
	vec3 c = mix(vec3(0.24, 0.22, 0.27), vec3(0.33, 0.30, 0.34), layer);
	float inside = step(UV2.x, 0.5);
	float lit = inside * step(0.5, UV2.y);
	vec3 c2;
	vec3 glow;
	bunker(UV, c2, glow);
	big_shade = inside > 0.5 ? shade_on * (1.0 - lit) : shade_at((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	ALBEDO = shaded(lin(c), big_shade) * (1.0 - lit);
	float strip = smoothstep(0.012, 0.006, min(abs(UV.x - 0.27), abs(UV.x - 0.73))) * step(0.35, fract(UV.y / 16.0));
	EMISSION = inside * mix(strip * vec3(0.5, 0.35, 2.6), glow, lit);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = 0.92;
	SPECULAR = 0.25 * (1.0 - lit);
	SKY_LIGHT
}
