shader_type spatial;
render_mode unshaded;
varying vec2 window_grid;
varying float side;

void vertex() {
	window_grid = UV * vec2(6.0, max(1.0, floor(length(MODEL_MATRIX[1].xyz) / 3.0)));
	side = dot(normalize(MODEL_NORMAL_MATRIX * NORMAL), vec3(0.5, 0.3, -0.5));
}

void fragment() {
	vec2 cell = floor(window_grid);
	vec2 offset = fract(window_grid);
	vec3 glass = COLOR.rgb * vec3(0.78, 0.84, 1.0) * (0.7 + side * 0.45 + (1.0 - UV.y) * 0.19);
	float office = step(0.32, offset.x) * step(0.64, offset.y) * step(0.71, fract(dot(cell, vec2(0.71, 0.312))));
	ALBEDO = mix(glass, vec3(1.0, 0.82, 0.56), office * 0.63);
}
