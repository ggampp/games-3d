extends RefCounted
## Espécies de árvore que o jogo sabe desenhar. O tema diz quais usa e em que proporção, na chave
## "trees", e pode mudar ali qualquer valor daqui, como a cor.
## `h` é a altura. As com `model` vêm de models/fontes/arvores/ e tudo nelas é em fração da altura;
## `r` é o raio do tronco. As outras são montadas em código: `r` e `crown` vão do menor ao maior.
## `profile` é [altura, raio] ao longo do tronco; `flute` são os gomos da raiz: [quantos, força].
## `clump`: touceira sem tronco próprio; `pole`: fino demais para servir de abrigo.
## `viva`: folhas de art/mata/viva.png (Folhagem), em vez de uma foto própria.
## `roots`: tem raiz à mostra; `thick`: tronco largo demais para a beira do rastro.

const TREES := {
	"realista": {"model": true, "h": [13.0, 19.0], "r": 0.0165, "leaf": Color(0.16, 0.22, 0.07), "tone": Color(0.62, 0.72, 0.66),
		"profile": [[0.0, 0.029], [0.022, 0.022], [0.087, 0.0177], [0.283, 0.0155], [0.75, 0.01], [1.0, 0.003]]},
	"canforeira": {"roots": true, "model": true, "h": [14.0, 19.0], "r": 0.034, "leaf": Color(0.14, 0.23, 0.07), "tone": Color(0.62, 0.72, 0.68), "bark": Color(0.62, 0.58, 0.52),
		"profile": [[0.0, 0.10], [0.022, 0.075], [0.045, 0.045], [0.18, 0.032], [0.29, 0.032], [0.75, 0.015], [1.0, 0.004]]},
	"frondosa": {"roots": true, "model": true, "h": [14.0, 19.0], "r": 0.048, "leaf": Color(0.15, 0.23, 0.08), "tone": Color(0.60, 0.72, 0.66),
		"profile": [[0.0, 0.08], [0.018, 0.069], [0.071, 0.050], [0.23, 0.044], [0.75, 0.02], [1.0, 0.004]]},
	"carvalho": {"model": true, "h": [13.0, 17.0], "r": 0.040, "leaf": Color(0.17, 0.23, 0.06), "tone": Color(0.58, 0.68, 0.66),
		"profile": [[0.0, 0.0785], [0.018, 0.0535], [0.071, 0.041], [0.23, 0.030], [0.75, 0.015], [1.0, 0.004]]},
	"sentinela": {"model": true, "h": [13.0, 18.0], "r": 0.034, "leaf": Color(0.20, 0.32, 0.06), "tone": Color(0.46, 0.55, 0.62), "bark": Color(0.72, 0.66, 0.60),
		"profile": [[0.0, 0.065], [0.019, 0.052], [0.075, 0.034], [0.245, 0.028], [0.75, 0.014], [1.0, 0.004]]},
	"antigo": {"thick": true, "roots": true, "model": true, "h": [16.0, 20.0], "r": 0.080, "leaf": Color(0.14, 0.17, 0.08), "tone": Color(0.66, 0.80, 0.72),
		"profile": [[0.0, 0.153], [0.017, 0.127], [0.034, 0.10], [0.069, 0.08], [0.22, 0.065], [0.75, 0.02], [1.0, 0.004]]},
	"palmeira": {"r": [0.13, 0.19], "h": [6.5, 13.0], "crown": [0.85, 1.2], "leaf": Color(0.15, 0.26, 0.08), "photo": "palma", "tone": Color(0.68, 0.80, 0.70), "skin": "casca_palmeira", "bark": Color(0.90, 0.88, 0.82), "sway": 0.2,
		"profile": [[0.0, 1.8], [0.03, 1.2], [0.5, 0.95], [0.9, 0.85], [0.93, 1.1], [1.0, 0.7]], "sides": 7, "flute": [5, 0.1]},
	"embauba": {"r": [0.12, 0.2], "h": [7.0, 11.0], "crown": [0.9, 1.25], "leaf": Color(0.21, 0.30, 0.13), "photo": "embauba", "tone": Color(0.60, 0.70, 0.70), "skin": "casca_clara", "bark": Color(0.48, 0.45, 0.39), "sway": 0.12,
		"profile": [[0.0, 1.5], [0.05, 1.0], [0.6, 0.85], [1.0, 0.65]], "sides": 7, "flute": [4, 0.1]},
	## Tronco fino e reto, com um punhado de folha no alto: o que mais há na mata fechada.
	"linheira": {"pole": true, "r": [0.055, 0.125], "h": [8.0, 16.0], "crown": [0.8, 1.45], "leaf": Color(0.13, 0.22, 0.07), "viva": true, "tone": Color(0.72, 0.90, 0.62), "skin": "casca_liquen", "bark": Color(0.44, 0.41, 0.34), "moss": 0.45, "sway": 0.10,
		"profile": [[0.0, 1.45], [0.03, 1.05], [0.5, 0.85], [1.0, 0.45]], "sides": 6, "flute": [3, 0.12]},
	## Sumaúma: o emergente, de raiz em tábua (Flora._buttresses). A copa passa por cima das outras.
	"sumauma": {"thick": true, "r": [0.72, 1.0], "h": [20.0, 25.0], "crown": [0.95, 1.25], "leaf": Color(0.13, 0.20, 0.07), "viva": true, "tone": Color(0.62, 0.80, 0.56), "skin": "casca_liquen", "bark": Color(0.50, 0.47, 0.41), "moss": 0.5, "sway": 0.04,
		"profile": [[0.0, 1.30], [0.04, 1.08], [0.12, 0.92], [0.6, 0.72], [1.0, 0.42]], "sides": 14, "flute": [6, 0.12]},
	## Touceira de açaí: vários estipes finos, que se curvam para fora.
	"acai": {"clump": true, "r": [1.0, 1.0], "h": [1.0, 1.0], "crown": [0.85, 1.25], "leaf": Color(0.15, 0.26, 0.08), "photo": "palma", "tone": Color(0.70, 0.88, 0.62), "sway": 0.2},
	## Babaçu: folhas compridas, quase de pé, que saem de um tronco baixo.
	"babacu": {"r": [0.17, 0.24], "h": [2.5, 8.0], "crown": [0.85, 1.2], "leaf": Color(0.17, 0.26, 0.08), "photo": "palma", "tone": Color(0.74, 0.84, 0.62), "skin": "casca_palmeira", "bark": Color(0.72, 0.66, 0.56), "sway": 0.14,
		"profile": [[0.0, 1.5], [0.05, 1.1], [0.8, 1.0], [0.92, 1.35], [1.0, 1.0]], "sides": 8, "flute": [5, 0.1]},
	## Do dossel: tronco claro e reto, manchado de líquen, que só se abre em galhos lá no alto. É a silhueta da mata de terra firme.
	"angelim": {"r": [0.24, 0.42], "h": [16.0, 23.0], "crown": [0.95, 1.35], "leaf": Color(0.15, 0.23, 0.07), "viva": true, "tone": Color(0.52, 0.75, 0.52), "skin": "casca_liquen", "bark": Color(0.52, 0.50, 0.44), "moss": 0.35, "sway": 0.05,
		"profile": [[0.0, 1.85], [0.012, 1.42], [0.045, 1.08], [0.5, 0.84], [1.0, 0.48]], "sides": 9, "flute": [4, 0.30]},
	"macaranduba": {"r": [0.20, 0.36], "h": [14.0, 20.0], "crown": [0.9, 1.25], "leaf": Color(0.12, 0.20, 0.06), "viva": true, "tone": Color(0.62, 0.80, 0.56), "skin": "casca_escura", "bark": Color(0.92, 0.84, 0.74), "sway": 0.05,
		"profile": [[0.0, 1.55], [0.012, 1.25], [0.045, 1.05], [0.5, 0.85], [1.0, 0.50]], "sides": 9, "flute": [5, 0.16]},
	## De beira d'água: baixa, com a copa caída para o lado do rio (Beira.arvores).
	"inga": {"r": [0.13, 0.20], "h": [5.6, 8.4], "crown": [0.85, 1.2], "leaf": Color(0.19, 0.28, 0.09), "viva": true, "tone": Color(0.46, 0.72, 0.50), "skin": "casca_liquen", "bark": Color(0.44, 0.42, 0.36), "moss": 0.7, "sway": 0.08,
		"profile": [[0.0, 1.7], [0.04, 1.15], [0.5, 0.9], [1.0, 0.6]], "sides": 7, "flute": [3, 0.15]},
	## Paxiúba: a palmeira que anda sobre raízes de escora.
	"paxiuba": {"clump": true, "r": [1.0, 1.0], "h": [1.0, 1.0], "crown": [0.8, 1.2], "leaf": Color(0.15, 0.26, 0.08), "viva": true, "tone": Color(0.72, 0.90, 0.60), "sway": 0.12},
	"bambu": {"clump": true, "r": [1.0, 1.0], "h": [1.0, 1.0], "crown": [0.85, 1.25], "leaf": Color(0.30, 0.35, 0.10), "photo": "bambu", "tone": Color(0.62, 0.78, 0.52), "sway": 0.3},
}
