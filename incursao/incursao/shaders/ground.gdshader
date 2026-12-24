shader_type spatial;
// Chão da mata: folhas e musgo, com lama nas trilhas (mapa de máscara).
uniform sampler2D path_mask : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec2 map_size = vec2(180.0, 260.0);
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n1 = texture(noise_tex, wpos.xz * 0.035).r;
	float n2 = texture(noise_tex, wpos.xz * 0.21 + 0.3).r;
	float n3 = texture(noise_tex, wpos.xz * 0.9).r;
	float path = texture(path_mask, wpos.xz / map_size + 0.5).r;
	float mud = smoothstep(0.35, 0.7, path + (n2 - 0.5) * 0.55);
	vec3 moss = mix(vec3(0.075, 0.105, 0.035), vec3(0.16, 0.18, 0.06), n1);
	vec3 litter = mix(vec3(0.13, 0.085, 0.045), vec3(0.24, 0.15, 0.07), n3);
	vec3 soil = mix(moss, litter, 0.55 * smoothstep(0.46, 0.66, n2 * 0.6 + n1 * 0.4)); // o gramado cobre a maior parte
	vec3 wet = mix(vec3(0.10, 0.062, 0.036), vec3(0.19, 0.12, 0.07), n3);
	// poças: manchas baixas da trilha que refletem o céu
	float low = texture(noise_tex, wpos.xz * vec2(0.055, 0.075) + 0.6).r;
	float puddle = smoothstep(0.585, 0.615, low + (n3 - 0.5) * 0.03) * smoothstep(0.75, 0.95, path);
	ALBEDO = mix(mix(soil * (0.65 + 0.7 * n3), wet, mud * 0.9), vec3(0.07, 0.055, 0.035), puddle);
	ROUGHNESS = mix(mix(0.95, 0.55 + n2 * 0.35, mud), 0.05, puddle);
	SPECULAR = mix(mix(0.2, 0.45, mud), 0.9, puddle);
	METALLIC = 0.35 * puddle;
}
