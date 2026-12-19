// SPDX-License-Identifier: MPL-2.0
shader_type canvas_item;

void fragment() {
	vec2 grain = floor(UV * vec2(1280.0, 720.0));
	float noise = fract(52.982 * fract(dot(grain, vec2(0.06711, 0.00584)))) - 0.5;
	float rim = smoothstep(0.06, 0.76, length(UV - vec2(0.5, 0.42)));
	COLOR.rgb = COLOR.rgb * (1.15 - 0.58 * rim) + noise * 0.026;
}
