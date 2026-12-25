shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Labareda: ruído que sobe e se estreita em pontas. Vira só na horizontal para a câmera.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float offset = 0.0;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 to_eye = CAMERA_POSITION_WORLD - origin;
	vec3 side = normalize(vec3(to_eye.z, 0.0, -to_eye.x));
	vec3 w = origin + side * VERTEX.x + vec3(0.0, VERTEX.y, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y); // y = 0 na base
	float t = TIME + offset * 7.0;
	float n1 = texture(noise_tex, vec2(p.x * 0.16 + offset, p.y * 0.20 - t * 0.42)).r;
	float n2 = texture(noise_tex, vec2(p.x * 0.42 - offset, p.y * 0.42 - t * 0.85)).r;
	float n = n1 * 0.65 + n2 * 0.35;
	p.x += (n1 - 0.5) * 1.1 * p.y + sin(t * 5.0 + p.y * 5.0) * 0.05 * p.y;
	float width = 0.62 * pow(1.0 - p.y, 0.75) * smoothstep(-0.05, 0.16, p.y) + 0.02;
	float body = 1.0 - smoothstep(width * 0.35, width, abs(p.x));
	float heat = body * smoothstep(0.18, 0.72, n + 0.62 - p.y * 0.95);
	heat *= 1.0 - smoothstep(0.75, 1.0, p.y);
	vec3 c = mix(vec3(0.75, 0.10, 0.01), vec3(1.0, 0.42, 0.06), smoothstep(0.1, 0.5, heat));
	c = mix(c, vec3(1.0, 0.82, 0.38), smoothstep(0.55, 1.0, heat));
	ALBEDO = c * 1.5;
	ALPHA = clamp(heat * 1.25, 0.0, 1.0);
}
