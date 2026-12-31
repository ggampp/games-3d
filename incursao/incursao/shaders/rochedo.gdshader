shader_type spatial;
render_mode ambient_light_disabled;
#include "res://shaders/ambiente.gdshaderinc"
// Rochedo da encosta visto do meio do rio: com a luz, a névoa e o molhado da mata, como o chão em volta.
// Com material comum ele não clareia junto com o chão molhado e, ao longe, parece solto no ar.
uniform sampler2D skin : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D musgo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rocha : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tone = vec3(1.0);
varying vec3 wpos;
varying float high; // altura acima do pé da pedra
varying vec4 nevoa_aqui;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	high = wpos.y - MODEL_MATRIX[3].y;
	nevoa_aqui = mata_nevoa(wpos - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD);
}

void fragment() {
	float cima = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float spot = texture(noise_tex, wpos.xz * 0.21 + wpos.y * 0.13).r;
	vec3 c = texture(skin, UV).rgb;
	// o grão da rocha do chão, do lado que a face olha, quebra a textura lisa do modelo
	vec3 lado = abs((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 at = lado.y > 0.6 ? wpos.xz : (lado.x > lado.z ? wpos.zy : wpos.xy);
	c = mix(c, texture(rocha, at * 0.42).rgb * 2.2, 0.55) * tone;
	vec3 limo = texture(musgo, wpos.xz * 0.55 + wpos.y * 0.2).rgb;
	c = mix(c, limo * 0.75, 0.85 * smoothstep(0.50, 0.72, spot + 0.34 * cima - 0.14 + 0.5 * (limo.g - 0.12))); // limo no que olha para cima
	c *= mix(vec3(0.42, 0.36, 0.29), vec3(1.0), smoothstep(0.35, 1.3, high + 0.6 * spot)); // terra e sombra no pé
	c = mata_neve(c, cima, spot);
	c *= MOLHA;
	ALBEDO = c;
	ROUGHNESS = 0.92;
	EMISSION = mata_ambiente(c, cima) + mata_brilho(cima, dot(NORMAL, VIEW), 0.75);
	FOG = nevoa_aqui;
}
