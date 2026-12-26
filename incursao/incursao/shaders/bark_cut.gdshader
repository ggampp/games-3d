shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
// Casca com corte: separada porque descartar pontos deixa todas as árvores mais caras.
#define CORTE
#include "res://shaders/bark.gdshaderinc"
