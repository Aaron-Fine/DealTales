// SPDX-License-Identifier: MPL-2.0
// A round card table seen from a seat at it: felt under a lamp, a brass
// line and a wooden rail. Nothing is drawn beyond the rail, so whoever sits
// behind the table is seen above it.
shader_type canvas_item;

uniform vec2 extent = vec2(1280.0, 720.0);
uniform vec2 middle = vec2(640.0, 551.0);
uniform vec2 reach = vec2(760.0, 341.0);
uniform vec2 lamp = vec2(640.0, 400.0);
uniform float rail = 25.0;
uniform vec3 wood : source_color = vec3(0.31, 0.19, 0.12);
uniform vec3 wood_light : source_color = vec3(0.46, 0.3, 0.18);
uniform vec3 brass : source_color = vec3(0.85, 0.71, 0.4);

void fragment() {
	vec2 at = UV * extent;
	float noise = fract(52.982 * fract(dot(floor(at), vec2(0.06711, 0.00584)))) - 0.5;
	vec2 p = at - middle;
	float k0 = length(p / reach);
	float k1 = length(p / (reach * reach));
	// How far inside the outer edge, in pixels.
	float inside = k0 * (1.0 - k0) / max(k1, 0.000001);
	vec2 glow = (at - lamp) / vec2(700.0, 330.0);
	vec3 cloth = COLOR.rgb * (1.2 - 0.55 * smoothstep(0.0, 1.15, length(glow))) + noise * 0.024;
	float felt_in = inside - rail;
	cloth *= mix(0.66, 1.0, smoothstep(0.0, 18.0, felt_in));
	float grain = 0.5 + 0.5 * sin(inside * 1.5 + 1.3 * sin(at.x * 0.013));
	vec3 timber = mix(wood, wood_light, grain * 0.45 + 0.4 * smoothstep(rail, 2.0, inside));
	timber += noise * 0.03;
	vec3 color = mix(timber, cloth, smoothstep(-0.8, 0.8, felt_in));
	color = mix(color, brass, 0.9 * (1.0 - smoothstep(0.7, 1.7, abs(felt_in))));
	COLOR = vec4(color, smoothstep(-0.8, 0.8, inside));
}
