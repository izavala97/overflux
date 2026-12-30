shader_type spatial;
render_mode unshaded;
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float swell = sin(world.x * 0.6 + world.y * 0.23 + TIME) + sin(world.y * 1.14 - TIME);
	float sparkle = swell + sin(world.y * 2.2 + world.x * 0.13 + TIME * 0.85);
	vec3 sea = mix(vec3(0.02, 0.46, 0.66), vec3(0.04, 0.72, 0.77), 0.5 + swell * 0.2);
	ALBEDO = mix(sea, vec3(0.8, 1.0, 0.94), smoothstep(2.18, 2.32, sparkle));
}
