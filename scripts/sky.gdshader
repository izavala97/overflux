shader_type sky;

void sky() {
	float h = max(EYEDIR.y, 0.0);
	vec3 dusk = mix(vec3(1.0, 0.82, 0.54), vec3(1.0, 0.48, 0.46), smoothstep(0.0, 0.26, h));
	dusk = mix(dusk, vec3(0.25, 0.32, 0.69), smoothstep(0.16, 0.61, h));
	float sun = distance(EYEDIR, normalize(vec3(0.12, 0.256, -1.0)));
	dusk += vec3(0.4, 0.28, 0.0) * (1.0 - smoothstep(0.11, 0.45, sun));
	float wisps = sin(19.0 * EYEDIR.x + h * 9.0) + cos(24.0 * EYEDIR.z - h * 16.0);
	dusk = mix(dusk, vec3(1.0, 0.82, 0.67), 0.44 * smoothstep(1.1, 1.7, sin(h * 86.0) + wisps * 0.56));
	float bands = smoothstep(0.04, 0.08, fract(h * 24.0)) + step(0.22, h);
	COLOR = mix(dusk, vec3(1.0, 0.98, 0.79), min(bands, 1.0) * (1.0 - smoothstep(0.113, 0.115, sun)));
}
