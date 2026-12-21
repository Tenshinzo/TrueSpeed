// Gemeinsames Anime-Licht: klare Stufen statt weicher Verläufe.
void light() {
	float d = dot(NORMAL, LIGHT);
	float lit = smoothstep(0.35, 0.5, ATTENUATION);
	float k = smoothstep(0.0, 0.03, d) * 0.62 + smoothstep(0.26, 0.29, d) * 0.38;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * k * lit;
#ifdef TOON_GLOSS
	float s = max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0);
	SPECULAR_LIGHT += LIGHT_COLOR / PI * smoothstep(0.965, 0.972, s) * TOON_GLOSS * lit;
#endif
}
