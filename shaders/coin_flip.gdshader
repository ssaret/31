shader_type canvas_item;

uniform float angle = 0.0;
uniform float face = 0.0;
uniform float gold_skin = 0.0;
uniform float persp = 0.25;
uniform vec4 gold1 : source_color = vec4(1.0, 0.82, 0.25, 1.0);
uniform vec4 gold2 : source_color = vec4(0.62, 0.38, 0.06, 1.0);

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float ca = cos(angle);
	float sa = sin(angle);
	float cs = ca;
	if (abs(cs) < 0.03) { cs = 0.03 * (ca < 0.0 ? -1.0 : 1.0); }
	vec2 q = vec2(p.x * (1.0 - persp * p.y * sa), p.y / cs);
	if (ca < 0.0) { q.x = -q.x; }
	float r = length(q);
	float alpha = 1.0 - smoothstep(0.95, 1.0, r);
	float vis = ca >= 0.0 ? face : 1.0 - face;
	vec3 col = mix(gold1.rgb, gold2.rgb, clamp(r * r * 0.8 + q.y * 0.25, 0.0, 1.0));
	float rim = smoothstep(0.74, 0.80, r) * (1.0 - smoothstep(0.90, 0.96, r));
	float edge = smoothstep(0.88, 0.96, r);
	col = mix(col, gold1.rgb * 1.25, rim);
	col = mix(col, gold2.rgb * 0.72, edge * 0.58);
	float bevel = smoothstep(0.58, 0.92, r) * (1.0 - smoothstep(0.92, 0.99, r));
	col += gold1.rgb * bevel * 0.10;
	float mark = 0.0;
	if (vis < 0.5) {
		float a = atan(q.y, q.x);
		float rr = 0.55 * (0.55 + 0.45 * cos(5.0 * (a + 1.5708)));
		mark = 1.0 - smoothstep(rr - 0.03, rr, r);
	} else {
		mark = 1.0 - smoothstep(0.46, 0.5, abs(q.x) + abs(q.y));
	}
	col = mix(col, gold2.rgb * 0.85, mark * 0.85);
	float specular = pow(max(0.0, 1.0 - length(q - vec2(-0.34, -0.42))), 9.0);
	col += vec3(0.36, 0.29, 0.12) * specular;
	col += vec3(0.25) * smoothstep(0.7, 1.0, sin(angle * 2.0 + q.x * 2.0));
	col = mix(col, vec3(1.0, 0.95, 0.6), gold_skin * 0.15);
	COLOR = vec4(col, alpha);
}
