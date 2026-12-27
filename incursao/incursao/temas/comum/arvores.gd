extends RefCounted
## Espécies de árvore que o jogo sabe desenhar. O tema diz quais usa e em que proporção, na chave
## "trees", e pode mudar ali qualquer valor daqui, como a cor.
## `h` é a altura. As com `model` vêm de models/fontes/arvores/ e tudo nelas é em fração da altura;
## `r` é o raio do tronco. As outras são montadas em código: `r` e `crown` vão do menor ao maior.
## `profile` é [altura, raio] ao longo do tronco; `flute` são os gomos da raiz: [quantos, força].
## `roots`: tem raiz à mostra; `thick`: tronco largo demais para a beira do rastro.

const TREES := {
	"realista": {"model": true, "h": [9.0, 13.5], "r": 0.0185, "leaf": Color(0.16, 0.22, 0.07), "tone": Color(0.62, 0.72, 0.66),
		"profile": [[0.0, 0.029], [0.022, 0.022], [0.087, 0.0177], [0.283, 0.0155], [0.75, 0.01], [1.0, 0.003]]},
	"canforeira": {"roots": true, "model": true, "h": [10.0, 14.0], "r": 0.038, "leaf": Color(0.14, 0.23, 0.07), "tone": Color(0.62, 0.72, 0.68),
		"profile": [[0.0, 0.10], [0.022, 0.075], [0.045, 0.045], [0.18, 0.032], [0.29, 0.032], [0.75, 0.015], [1.0, 0.004]]},
	"frondosa": {"roots": true, "model": true, "h": [11.0, 15.0], "r": 0.052, "leaf": Color(0.15, 0.23, 0.08), "tone": Color(0.60, 0.72, 0.66),
		"profile": [[0.0, 0.08], [0.018, 0.069], [0.071, 0.050], [0.23, 0.044], [0.75, 0.02], [1.0, 0.004]]},
	"carvalho": {"model": true, "h": [10.0, 13.0], "r": 0.042, "leaf": Color(0.17, 0.23, 0.06), "tone": Color(0.58, 0.68, 0.66),
		"profile": [[0.0, 0.0785], [0.018, 0.0535], [0.071, 0.041], [0.23, 0.030], [0.75, 0.015], [1.0, 0.004]]},
	"sentinela": {"model": true, "h": [9.0, 12.5], "r": 0.036, "leaf": Color(0.20, 0.32, 0.06), "tone": Color(0.46, 0.55, 0.62),
		"profile": [[0.0, 0.065], [0.019, 0.052], [0.075, 0.034], [0.245, 0.028], [0.75, 0.014], [1.0, 0.004]]},
	"antigo": {"thick": true, "roots": true, "model": true, "h": [12.5, 15.0], "r": 0.085, "leaf": Color(0.14, 0.17, 0.08), "tone": Color(0.66, 0.80, 0.72),
		"profile": [[0.0, 0.153], [0.017, 0.127], [0.034, 0.10], [0.069, 0.08], [0.22, 0.065], [0.75, 0.02], [1.0, 0.004]]},
	"vermelha": {"model": true, "h": [9.0, 10.5], "r": 0.044, "leaf": Color(0.45, 0.05, 0.04), "tone": Color(0.50, 0.60, 0.60),
		"profile": [[0.0, 0.10], [0.017, 0.072], [0.067, 0.0415], [0.22, 0.034], [0.75, 0.015], [1.0, 0.004]]},
	"pinheiro": {"model": true, "h": [11.0, 15.0], "r": 0.023, "leaf": Color(0.10, 0.16, 0.08), "tone": Color(0.65, 0.75, 0.75),
		"profile": [[0.0, 0.052], [0.017, 0.030], [0.066, 0.0215], [0.215, 0.020], [0.75, 0.01], [1.0, 0.003]]},
	"palmeira": {"r": [0.13, 0.19], "h": [6.5, 13.0], "crown": [0.85, 1.2], "leaf": Color(0.15, 0.26, 0.08), "photo": "palma", "tone": Color(0.68, 0.80, 0.70), "skin": "casca_palmeira", "bark": Color(0.90, 0.88, 0.82), "sway": 0.2,
		"profile": [[0.0, 1.8], [0.03, 1.2], [0.5, 0.95], [0.9, 0.85], [0.93, 1.1], [1.0, 0.7]], "sides": 7, "flute": [5, 0.1]},
	"embauba": {"r": [0.12, 0.2], "h": [7.0, 11.0], "crown": [0.9, 1.25], "leaf": Color(0.21, 0.30, 0.13), "photo": "embauba", "tone": Color(0.60, 0.70, 0.70), "skin": "casca_clara", "bark": Color(0.60, 0.57, 0.50), "sway": 0.12,
		"profile": [[0.0, 1.5], [0.05, 1.0], [0.6, 0.85], [1.0, 0.65]], "sides": 7, "flute": [4, 0.1]},
	"bambu": {"r": [1.0, 1.0], "h": [1.0, 1.0], "crown": [0.85, 1.25], "leaf": Color(0.30, 0.35, 0.10), "photo": "bambu", "tone": Color(1.0, 1.0, 0.90), "sway": 0.3},
}
