shader_type canvas_item;

// Два независимых параметра: уровень локации и категория игры.
uniform int style = 0;
uniform int variant = 0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 accent_color() {
	if (variant == 1) return vec3(0.12, 0.86, 1.0);
	if (variant == 2) return vec3(1.0, 0.19, 0.43);
	if (variant == 3) return vec3(0.60, 0.40, 1.0);
	if (variant == 4) return vec3(1.0, 0.78, 0.32);
	return vec3(1.0, 0.70, 0.22);
}

void fragment() {
	vec2 uv = UV;
	vec2 centered = (uv - vec2(0.5)) * 2.0;
	float radius = length(centered);
	float vignette = 1.0 - smoothstep(0.48, 1.05, radius);
	float pulse = 0.72 + 0.28 * sin(TIME * 1.7);
	vec3 accent = accent_color();
	vec3 secondary = vec3(0.10, 0.85, 0.62);
	if (style == 1) secondary = vec3(1.0, 0.12, 0.64);
	if (style == 2) secondary = vec3(1.0, 0.40, 0.20);
	if (style == 3) secondary = vec3(0.10, 0.62, 1.0);
	vec3 col;

	if (style == 0) {
		// Тёмно-зелёный сукно стола с едва заметной фактурой.
		float grain = hash(floor(uv * vec2(150.0, 190.0)));
		float weave = sin(uv.x * 520.0) * sin(uv.y * 470.0) * 0.5 + 0.5;
		col = mix(vec3(0.012, 0.075, 0.045), vec3(0.035, 0.19, 0.105), grain * 0.62 + weave * 0.10);
		float table_glow = 1.0 - smoothstep(0.05, 0.9, length(centered - vec2(0.0, 0.55)));
		col += accent * table_glow * 0.055;
	} else if (style == 1) {
		// Неоновый зал: горизонт, редкая сетка и цветные контуры.
		float horizon = 0.58;
		float gy = uv.y - horizon;
		col = mix(vec3(0.012, 0.006, 0.045), vec3(0.075, 0.012, 0.105), uv.y);
		float grid_x = abs(fract(uv.x * 18.0) - 0.5);
		float grid_y = abs(fract((uv.y - horizon) * 13.0 - TIME * 0.18) - 0.5);
		float grid = 1.0 - smoothstep(0.0, 0.025, min(grid_x, grid_y));
		col += mix(accent, secondary, uv.x) * grid * max(gy, 0.0) * 0.12;
		float skyline = smoothstep(0.0, 0.08, gy) * (1.0 - smoothstep(0.42, 0.62, gy));
		col += vec3(0.025, 0.02, 0.07) * skyline;
	} else if (style == 2) {
		// Бордовый бархат и движущийся золотой блик.
		float fabric = hash(floor(uv * vec2(80.0, 130.0)));
		float diagonal = fract(uv.x * 0.72 - uv.y * 0.48 - TIME * 0.045);
		float shine = smoothstep(0.0, 0.055, diagonal) * (1.0 - smoothstep(0.07, 0.21, diagonal));
		col = mix(vec3(0.055, 0.008, 0.025), vec3(0.20, 0.018, 0.065), fabric * 0.55);
		col += accent * shine * 0.11;
		col += vec3(0.16, 0.012, 0.035) * (1.0 - smoothstep(0.0, 0.9, abs(centered.x)));
	} else {
		// Ночной Вегас: небоскрёбы, окна и дальние прожекторы.
		col = mix(vec3(0.004, 0.008, 0.035), vec3(0.035, 0.025, 0.12), uv.y);
		float building_x = floor(uv.x * 17.0);
		float building_height = 0.18 + 0.30 * hash(vec2(building_x, 4.0));
		float building_mask = step(1.0 - building_height, uv.y);
		float window_cell = hash(floor(uv * vec2(62.0, 48.0)));
		float window_light = step(0.87, window_cell) * building_mask;
		col = mix(col, vec3(0.012, 0.015, 0.055), building_mask * 0.92);
		col += mix(accent, secondary, uv.x) * window_light * 0.72;
		float beam_angle = atan((uv.x - 0.5) * 1.5, max(0.08, 1.0 - uv.y));
		float sweep = sin(TIME * 0.27) * 0.42;
		float beam = 1.0 - smoothstep(0.008, 0.055, abs(beam_angle - sweep));
		col += accent * beam * (1.0 - uv.y) * 0.075;
	}

	// Общий атмосферный туман и приглушённые блики по периферии.
	float haze_wave = sin(uv.x * 9.0 + TIME * 0.13 + sin(uv.y * 7.0 - TIME * 0.09));
	float haze = smoothstep(0.1, 0.95, haze_wave) * (0.035 + 0.025 * pulse);
	float side_glow = 1.0 - smoothstep(0.0, 0.75, abs(uv.x - (0.5 + 0.35 * sin(TIME * 0.22))));
	col += secondary * haze * 0.34;
	col += accent * side_glow * (1.0 - uv.y) * 0.025;
	col *= 0.48 + 0.52 * vignette;
	COLOR = vec4(col, 1.0);
}
