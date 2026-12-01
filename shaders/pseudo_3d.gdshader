shader_type canvas_item;
render_mode blend_mix;

// Перспективная деформация CanvasItem. Размер и центр задаются из скрипта.
uniform vec2 item_size = vec2(64.0, 92.0);
uniform vec2 pivot = vec2(0.5, 0.5);
uniform float tilt_x : hint_range(-1.2, 1.2) = 0.0;
uniform float tilt_y : hint_range(-1.2, 1.2) = 0.0;
uniform float camera_distance : hint_range(120.0, 1200.0) = 420.0;
uniform float gold_shine : hint_range(0.0, 1.0) = 0.0;
uniform vec4 edge_tint : source_color = vec4(0.12, 0.08, 0.025, 0.20);

void vertex() {
	vec2 origin = item_size * pivot;
	vec2 local = VERTEX - origin;
	float cx = cos(tilt_x);
	float sx = sin(tilt_x);
	float cy = cos(tilt_y);
	float sy = sin(tilt_y);
	vec3 point = vec3(local.x, local.y * cx, local.y * sx);
	float rotated_x = point.x * cy + point.z * sy;
	float rotated_z = -point.x * sy + point.z * cy;
	float perspective = camera_distance / max(80.0, camera_distance - rotated_z);
	VERTEX = origin + vec2(rotated_x, point.y) * perspective;
}

void fragment() {
	vec4 result = COLOR;
	vec2 edge = min(UV, vec2(1.0) - UV);
	float bevel = 1.0 - smoothstep(0.0, 0.055, min(edge.x, edge.y));
	float top_light = 1.0 - smoothstep(0.0, 0.68, UV.y);
	float side_shade = smoothstep(0.70, 1.0, UV.x) * 0.13;
	result.rgb *= 0.91 + top_light * 0.10 - side_shade;
	result.rgb = mix(result.rgb, edge_tint.rgb, bevel * edge_tint.a);
	float sweep = sin((UV.x + UV.y * 0.45) * 10.0 - TIME * 1.8);
	float glint = smoothstep(0.82, 1.0, sweep) * gold_shine;
	result.rgb = mix(result.rgb, vec3(1.0, 0.91, 0.61), glint * 0.30);
	COLOR = result;
}
