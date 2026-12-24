shader_type spatial;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = texture(noise_tex, wpos.xz * 0.05 + vec2(TIME * 0.02, 0.0)).r;
	float b = texture(noise_tex, wpos.xz * 0.11 - vec2(TIME * 0.035, TIME * 0.01)).r;
	ALBEDO = mix(vec3(0.10, 0.075, 0.035), vec3(0.20, 0.16, 0.08), a * b * 1.8);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((a - 0.5) * 0.7, 0.0, (b - 0.5) * 0.7, 0.0)).xyz);
	ROUGHNESS = 0.12;
	SPECULAR = 0.7;
}
