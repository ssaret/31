shader_type canvas_item;

uniform float strength : hint_range(0.0, 1.0) = 0.6;
uniform float speed = 1.5;
uniform vec4 shine_color : source_color = vec4(1.0, 0.95, 0.7, 1.0);

void fragment() {
	float band = sin((FRAGCOORD.x + FRAGCOORD.y) * 0.04 - TIME * speed * 3.0);
	float s = smoothstep(0.85, 1.0, band);
	COLOR.rgb = mix(COLOR.rgb, shine_color.rgb, s * strength);
	COLOR.rgb += vec3(0.06, 0.045, 0.0) * (0.5 + 0.5 * sin(TIME * 2.0));
}
