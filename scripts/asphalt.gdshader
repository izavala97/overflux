shader_type spatial;
render_mode unshaded, cull_disabled;

// The road uses meters across and along the centerline. Props have UV.x = 10.
void fragment() {
	float x = abs(UV.x);
	float d = UV.y;
	vec3 paint = COLOR.rgb;
	if (x <= 8.01) {
		float fade = 1.0 - smoothstep(0.25, 1.8, fwidth(d));
		float edge = smoothstep(5.0, 7.0, x);
		paint = mix(vec3(0.234, 0.262, 0.365), vec3(0.161, 0.191, 0.285), edge);
		float wear = abs(x - 2.05);
		paint -= vec3(0.024) * (1.0 - smoothstep(0.08, 0.46, abs(wear - 0.95)));
		paint += vec3(0.012) * step(0.5, fract(d * 0.09));
		if (x < 0.085 && d > 3.0 && fract(d / 6.0) < 0.45) {
			paint = mix(paint, vec3(0.74, 0.79, 0.86), fade);
		}
		if (x > 6.08 && x < 6.17 && fract(d / 4.0) < 0.8) {
			paint = mix(paint, vec3(0.45, 0.57, 0.70), fade);
		}
		if (x > 6.55) {
			paint = x < 6.73 ? vec3(1.0, 0.97, 0.86) : vec3(0.09, 0.12, 0.21);
		}
		if (x > 6.85 && x < 7.77) {
			paint = fract((d + 0.52 * x) / 4.0) < 0.5 ? vec3(1.0, 0.29, 0.22) : vec3(1.0, 0.94, 0.8);
			paint *= 1.0 - 0.47 * smoothstep(7.08, 7.79, x);
		}
		if (d < 2.0) {
			paint = mod(floor(UV.x) + floor(d), 2.0) == 0.0 ? vec3(1.0, 0.96, 0.85) : vec3(0.084, 0.109, 0.193);
		}
	}
	ALBEDO = paint;
}
