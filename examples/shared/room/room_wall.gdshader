// SPDX-License-Identifier: MPL-2.0
// The wall behind the players: striped paper over a rail, in lamplight.
shader_type canvas_item;

uniform vec2 extent = vec2(1280.0, 720.0);
uniform vec2 lamp = vec2(640.0, 96.0);

void fragment() {
	vec2 at = UV * extent;
	float noise = fract(52.982 * fract(dot(floor(at), vec2(0.06711, 0.00584)))) - 0.5;
	float stripe = smoothstep(0.48, 0.52, abs(fract(at.x / 60.0) - 0.5) * 2.0);
	vec3 paper = COLOR.rgb * (1.0 + 0.16 * stripe);
	paper = mix(paper, paper * 1.5, smoothstep(3.6, 3.0, abs(at.y - 236.0)) * 0.6);
	float light = 1.0 - smoothstep(0.0, 1.0, length((at - lamp) / vec2(720.0, 420.0)));
	COLOR.rgb = paper + vec3(0.42, 0.29, 0.15) * light * light + noise * 0.018;
}
