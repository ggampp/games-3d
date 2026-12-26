shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Copa que só aparece no mapa de sombra: recorta a foto e mais nada.
uniform sampler2D skin : filter_linear_mipmap, repeat_disable;

void fragment() {
	if (COLOR.a > 0.5 && textureLod(skin, UV2, 2.0).a < 0.42) { discard; }
}
