#include "res://shaders/ambiente.gdshaderinc"
// Casca de árvore, com relevo e limo que sobe da raiz.
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bump : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tone = vec3(1.0);
uniform float moss = 0.6;
uniform vec2 repeat = vec2(1.0);
#ifdef CORTE
uniform vec2 keep = vec2(-1.0, 9.0); // fica só o que está entre estas alturas do modelo
varying vec3 local;
#endif
varying vec3 wpos;
varying float high; // altura acima da raiz

varying vec4 nevoa_aqui;

void vertex() {
#ifdef CORTE
	local = VERTEX;
#endif
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	high = wpos.y - MODEL_MATRIX[3].y;
	TANGENT = normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL));
	BINORMAL = cross(NORMAL, TANGENT);
	nevoa_aqui = mata_nevoa(wpos - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD);
}

void fragment() {
#ifdef CORTE
	float jag = 0.006 * sin(atan(local.x, local.z) * 9.0) + 0.004 * sin(atan(local.x, local.z) * 23.0); // lascas
	if (local.y + jag < keep.x || local.y + jag > keep.y) { discard; }
#endif
	vec2 uv = UV * repeat;
	vec3 n = texture(bump, uv).rgb;
	float spot = texture(noise_tex, vec2(wpos.x + wpos.z, wpos.y * 0.6) * 0.16).r;
	float green = moss * smoothstep(0.42, 0.62, spot + 0.30 * (1.0 - smoothstep(0.0, 3.5, high)) - 0.08 + (0.5 - n.b) * 0.15);
	vec3 c = texture(skin, uv).rgb * tone * COLOR.rgb;
	c = mix(c, vec3(0.085, 0.120, 0.030) * (0.5 + n.b), green * 0.75);
	ALBEDO = c * (0.55 + 0.6 * n.b) * mix(0.55, 1.0, smoothstep(-0.05, 0.7, high)); // escurece rente ao chão
	ALBEDO = mata_neve(ALBEDO, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y, spot);
	ALBEDO *= mix(1.0, MOLHA * 0.85, 0.5 + 0.5 * spot);
	ROUGHNESS = 0.92;
	vec2 t = n.rg * 2.0 - 1.0;
	NORMAL = normalize(NORMAL + TANGENT * t.x * 1.2 - BINORMAL * t.y * 1.2);
	EMISSION = mata_ambiente(ALBEDO, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y) + mata_brilho(0.5, dot(NORMAL, VIEW), n.b * 0.7); // a água desce pelo tronco
	FOG = nevoa_aqui;
}
