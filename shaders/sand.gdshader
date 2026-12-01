shader_type canvas_item;

uniform float progress = 0.0;
uniform vec4 sand : source_color = vec4(0.93, 0.78, 0.45, 1.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 uv = UV;
	float n = hash(floor(vec2(uv.x * 40.0, (uv.y + TIME * 1.5) * 60.0)));
	float swirl = sin(uv.y * 18.0 + TIME * 6.0 + uv.x * 6.0) * 0.5 + 0.5;
	float cover = 1.0 - smoothstep(progress - 0.2, progress, uv.y);
	float fade = 1.0 - smoothstep(1.0, 1.4, progress);
	float a = cover * fade * (0.45 + 0.55 * n) * (0.6 + 0.4 * swirl);
	COLOR = vec4(sand.rgb * (0.8 + 0.2 * n), a);
}
