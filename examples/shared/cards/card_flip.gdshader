// SPDX-License-Identifier: MPL-2.0
// Turns a flat card around its upright middle line, seen from in front:
// the side that swings toward the eye grows, the other one shrinks.
shader_type canvas_item;
render_mode skip_vertex_transform;

uniform vec2 center;
uniform vec2 axis = vec2(1.0, 0.0);
uniform float turned = 0.0;
uniform float eye = 620.0;

void vertex() {
	vec2 at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy - center;
	float along = dot(at, axis);
	vec2 across = at - axis * along;
	float depth = along * sin(turned);
	VERTEX = center + (axis * along * cos(turned) + across) * eye / (eye + depth);
}
