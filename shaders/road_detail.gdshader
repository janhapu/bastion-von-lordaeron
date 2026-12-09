shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 road_tint : source_color = vec4(0.96, 0.92, 0.86, 1.0);
uniform vec4 moss_tint : source_color = vec4(0.24, 0.28, 0.18, 1.0);
uniform float uv_scale = 0.36;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(234.56, 789.12));
	p += dot(p, p + 34.56);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv_xz = v_world_pos.xz * uv_scale;
	vec3 stone = texture(albedo_tex, uv_xz).rgb * road_tint.rgb;
	float luma = dot(stone, vec3(0.299, 0.587, 0.114));
	float wear = value_noise(v_world_pos.xz * 0.45);
	float crevice = smoothstep(0.42, 0.16, luma) * clamp(wear * 1.15, 0.0, 1.0);
	vec3 weathered = mix(stone, moss_tint.rgb, crevice * 0.45);
	ALBEDO = weathered * (0.84 + wear * 0.14);
	ROUGHNESS = clamp(0.88 - luma * 0.22, 0.62, 0.94);
	SPECULAR = 0.36;
	METALLIC = 0.03;
}
