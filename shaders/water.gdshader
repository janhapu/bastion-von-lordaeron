shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.10, 0.44, 0.54, 0.86);
uniform vec4 deep_color : source_color = vec4(0.04, 0.19, 0.35, 0.95);
uniform vec4 foam_color : source_color = vec4(0.84, 0.94, 0.98, 0.88);
uniform float wave_speed = 0.72;
uniform float uv_scale = 3.2;

float wave_height(vec2 uv, float t) {
	vec2 flow = uv + vec2(0.0, -t * 0.65);
	float w1 = sin(flow.x * 5.6 + t * 2.0 + sin(flow.y * 4.2 - t * 1.5));
	float w2 = cos(flow.y * 7.4 - t * 1.8 + cos(flow.x * 4.7 + t * 1.2));
	float w3 = sin((flow.x - flow.y) * 11.0 + t * 2.6) * 0.45;
	return (w1 + w2 + w3) * 0.42;
}

void vertex() {
	float h = wave_height(UV * uv_scale, TIME * wave_speed);
	VERTEX.y += h * 0.048;
}

void fragment() {
	vec2 p = UV * uv_scale;
	float t = TIME * wave_speed;
	float h0 = wave_height(p, t);
	float hx = wave_height(p + vec2(0.08, 0.0), t);
	float hy = wave_height(p + vec2(0.0, 0.08), t);
	vec3 n = normalize(vec3((h0 - hx) * 2.3, 1.0, (h0 - hy) * 2.3));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	float edge_dist = min(UV.x, 1.0 - UV.x);
	float edge_wobble = 0.030 * sin(p.y * 5.2 - t * 2.1);
	float bank_mask = 1.0 - smoothstep(0.025, 0.20 + edge_wobble, edge_dist);
	float caustic = pow(clamp(0.5 + 0.5 * sin(p.x * 9.5 + sin(p.y * 8.0 - t * 2.4)), 0.0, 1.0), 3.0);
	float crest = smoothstep(0.54, 0.90, h0);
	float foam = clamp(bank_mask * (0.50 + 0.42 * sin(p.y * 10.5 - t * 2.8)) + crest * 0.24, 0.0, 1.0);

	vec3 water_col = mix(deep_color.rgb, shallow_color.rgb, clamp(0.40 + h0 * 0.25 + bank_mask * 0.44, 0.0, 1.0));
	water_col += shallow_color.rgb * caustic * (0.18 + bank_mask * 0.22);

	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	water_col = mix(water_col, mix(shallow_color.rgb, foam_color.rgb, 0.55), fresnel * 0.36);

	ALBEDO = mix(water_col, foam_color.rgb, foam * 0.68);
	ROUGHNESS = mix(0.14, 0.44, foam);
	METALLIC = 0.08;
	SPECULAR = 0.68;
	ALPHA = mix(shallow_color.a, 0.96, foam * 0.5 + bank_mask * 0.22);
}
