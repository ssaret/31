shader_type canvas_item;

uniform vec4 glow_color : source_color = vec4(0.2, 0.95, 1.0, 1.0);
uniform float pulse_speed = 4.0;

void fragment() {
	float p = 0.5 + 0.5 * sin(TIME * pulse_speed);
	COLOR.rgb = mix(COLOR.rgb, glow_color.rgb, 0.25 * p);
	COLOR.rgb *= 1.0 + 0.3 * p;
}
