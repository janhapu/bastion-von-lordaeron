shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 biome_tint : source_color = vec4(0.95, 1.0, 0.92, 1.0);
uniform float biome_blend : hint_range(0.0, 1.0) = 0.0;
uniform float uv_scale = 0.16;
uniform float roughness_val = 0.90;

varying vec3 v_world_pos;
varying vec3 v_color;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_color = COLOR.rgb;
}

void fragment() {
	vec2 uv_xz = v_world_pos.xz * uv_scale;
	// Rotated secondary macro UV eliminates visible grid tiling
	vec2 uv_rot = vec2(uv_xz.x * 0.819 - uv_xz.y * 0.574, uv_xz.x * 0.574 + uv_xz.y * 0.819) * 0.37 + vec2(0.31, 0.17);
	vec3 tex_fine = texture(albedo_tex, uv_xz).rgb;
	vec3 tex_macro = texture(albedo_tex, uv_rot).rgb;
	float macro_n = value_noise(v_world_pos.xz * 0.11);
	float fine_n = value_noise(v_world_pos.xz * 0.42 + vec2(17.3, 9.1));

	vec3 tex_col = mix(tex_fine, tex_macro, 0.34 + 0.18 * macro_n);
	float luma = dot(tex_col, vec3(0.299, 0.587, 0.114));
	vec3 recolored = vec3(clamp(luma * 1.32 + 0.10, 0.0, 1.0)) * biome_tint.rgb;
	vec3 multiplied = tex_col * biome_tint.rgb;
	vec3 base_albedo = mix(multiplied, recolored, biome_blend);

	// Warm sunlit meadow vs rich mossy shadow contrast (avoid blowing out highlights)
	vec3 sun_shift = base_albedo * vec3(0.98, 0.98, 0.88);
	vec3 moss_shift = base_albedo * vec3(0.72, 0.82, 0.76);
	ALBEDO = mix(moss_shift, sun_shift, clamp(macro_n * 0.72 + fine_n * 0.28, 0.0, 1.0)) * v_color;
	ROUGHNESS = clamp(roughness_val - luma * 0.10, 0.72, 0.96);
	METALLIC = 0.0;
}
