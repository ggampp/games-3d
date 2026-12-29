extends RefCounted
## Luz e tempo, para qualquer tema. Um tema muda ou acrescenta climas na chave "climas" dele.
## `sun` é a inclinação do sol; `tom`, a cor da claridade que entra na mata (shaders/ambiente.gdshaderinc);
## `sight` e `hearing`, o quanto os inimigos enxergam e ouvem; `wet`, as poças; `falls`, o que cai do céu
## ("chuva", "neve" ou "cinza"); `calm`, o quanto os bichos se calam, de 0 a 1; `snow`, o quanto há de neve no chão e nas folhas; `lamps`, faróis acesos.
## Céu (shaders/ceu.gdshader): `top` e `horizon`, o fundo; `clouds`, quanto as nuvens tapam, de 0 a 1; `cloud` e
## `belly`, a cor delas do lado do sol e por baixo; `wind`, a pressa delas; `veil`, a névoa no alto; `stars`, estrelas.
## Névoa (mata_nevoa): `fog` e `fog_energy`, a cor; `density`, a geral; `mist`, a rente ao chão, com `mist_high` metros
## de altura; `glare`, o clarão do lado do sol, que põe as árvores em silhueta.
## Cor de filme: `shadows` soma um tom às sombras, `lights` multiplica as luzes; `saturation` e `contrast`.

const CLIMAS := {
	"neblina": {"sun": Vector3(-38, 152, 0), "color": Color(1.0, 0.90, 0.74), "energy": 3.4, "top": Color(0.40, 0.54, 0.66), "horizon": Color(0.88, 0.87, 0.80),
		"ambient": 1.5, "exposure": 1.15, "fog": Color(0.65, 0.67, 0.58), "fog_energy": 0.75, "density": 0.006, "tom": Vector3(1, 1, 1), "shafts": 1.0, "wet": 1.0, "sight": 1.0, "hearing": 1.0,
		"clouds": 0.55, "cloud": Color(1.0, 0.95, 0.84), "belly": Color(0.62, 0.64, 0.62), "veil": 0.12, "mist": 0.022, "mist_high": 1.6, "glare": 1.5, "wind": 0.001,
		"shadows": Color(0.0, 0.008, 0.012), "lights": Color(1.0, 0.985, 0.94), "saturation": 1.08, "contrast": 1.1},
	"sol": {"sun": Vector3(-64, 118, 0), "color": Color(1.0, 0.96, 0.86), "energy": 4.3, "top": Color(0.22, 0.46, 0.78), "horizon": Color(0.78, 0.86, 0.90),
		"ambient": 1.5, "exposure": 1.08, "fog": Color(0.70, 0.78, 0.76), "fog_energy": 0.8, "density": 0.0035, "tom": Vector3(1.10, 1.10, 1.04), "shafts": 0.5, "wet": 0.15, "sight": 1.1, "hearing": 1.0,
		"clouds": 0.42, "cloud": Color(1.0, 1.0, 0.98), "belly": Color(0.62, 0.70, 0.78), "veil": 0.04, "mist": 0.006, "mist_high": 2.0, "glare": 0.7, "wind": 0.0016,
		"shadows": Color(0.0, 0.004, 0.010), "lights": Color(1.0, 0.99, 0.95), "saturation": 1.14, "contrast": 1.1},
	"noite": {"lamps": true, "sun": Vector3(-46, 205, 0), "color": Color(0.56, 0.70, 1.0), "energy": 0.95, "top": Color(0.015, 0.025, 0.055), "horizon": Color(0.07, 0.10, 0.15),
		"ambient": 1.1, "exposure": 1.85, "fog": Color(0.10, 0.15, 0.22), "fog_energy": 0.6, "density": 0.006, "tom": Vector3(0.23, 0.30, 0.42), "shafts": 0.0, "wet": 0.8, "sight": 0.62, "hearing": 1.1,
		"clouds": 0.4, "cloud": Color(0.24, 0.31, 0.45), "belly": Color(0.05, 0.07, 0.115), "veil": 0.05, "mist": 0.022, "mist_high": 1.5, "glare": 0.18, "wind": 0.001,
		"shadows": Color(0.0, 0.004, 0.016), "lights": Color(0.95, 0.98, 1.0), "saturation": 1.05, "contrast": 1.08, "stars": 1.0},
	"chuva": {"falls": "chuva", "sun": Vector3(-58, 160, 0), "color": Color(0.80, 0.86, 0.90), "energy": 0.9, "top": Color(0.30, 0.34, 0.37), "horizon": Color(0.50, 0.54, 0.55),
		"ambient": 1.2, "exposure": 1.28, "fog": Color(0.46, 0.52, 0.52), "fog_energy": 0.7, "density": 0.009, "tom": Vector3(0.66, 0.73, 0.76), "shafts": 0.0, "wet": 2.2, "sight": 0.82, "hearing": 0.6,
		"clouds": 0.88, "cloud": Color(0.64, 0.68, 0.70), "belly": Color(0.27, 0.30, 0.33), "veil": 0.1, "mist": 0.03, "mist_high": 1.8, "glare": 1.1, "wind": 0.004,
		"shadows": Color(0.0, 0.008, 0.014), "lights": Color(0.98, 1.0, 0.97), "saturation": 0.92, "contrast": 1.14},
	"tempestade": {"lamps": true, "falls": "chuva", "sun": Vector3(-46, 205, 0), "color": Color(0.52, 0.64, 0.92), "energy": 0.7, "top": Color(0.012, 0.02, 0.04), "horizon": Color(0.06, 0.08, 0.12),
		"ambient": 1.1, "exposure": 1.75, "fog": Color(0.08, 0.11, 0.16), "fog_energy": 0.5, "density": 0.008, "tom": Vector3(0.24, 0.30, 0.41), "shafts": 0.0, "wet": 2.2, "sight": 0.55, "hearing": 0.6,
		"clouds": 0.86, "cloud": Color(0.17, 0.21, 0.30), "belly": Color(0.020, 0.028, 0.045), "veil": 0.05, "mist": 0.028, "mist_high": 1.7, "glare": 0.14, "wind": 0.006,
		"shadows": Color(0.0, 0.006, 0.016), "lights": Color(0.94, 0.98, 1.0), "saturation": 0.95, "contrast": 1.12},
	"tarde": {"sun": Vector3(-24, 122, 0), "color": Color(1.0, 0.80, 0.55), "energy": 3.8, "top": Color(0.34, 0.48, 0.66), "horizon": Color(0.95, 0.82, 0.64),
		"ambient": 1.4, "exposure": 1.12, "fog": Color(0.78, 0.70, 0.55), "fog_energy": 0.7, "density": 0.004, "tom": Vector3(1.04, 0.98, 0.88), "shafts": 0.6, "wet": 0.3, "sight": 1.0, "hearing": 1.0,
		"clouds": 0.5, "cloud": Color(1.0, 0.86, 0.66), "belly": Color(0.56, 0.50, 0.52), "veil": 0.06, "mist": 0.014, "mist_high": 1.8, "glare": 1.3, "wind": 0.0012,
		"shadows": Color(0.006, 0.002, 0.012), "lights": Color(1.0, 0.965, 0.89), "saturation": 1.12, "contrast": 1.1},
	# seca, com queimada por perto: sol vermelho e baixo atrás de um véu pardo, cinza caindo, vista curta para os dois lados
	"fumaca": {"falls": "cinza", "calm": 0.5, "sun": Vector3(-34, 128, 0), "color": Color(1.0, 0.58, 0.30), "energy": 2.3, "top": Color(0.46, 0.41, 0.36), "horizon": Color(0.74, 0.58, 0.42),
		"ambient": 1.4, "exposure": 1.18, "fog": Color(0.62, 0.50, 0.38), "fog_energy": 0.72, "density": 0.013, "tom": Vector3(0.98, 0.83, 0.66), "shafts": 0.35, "wet": 0.1, "sight": 0.75, "hearing": 1.0,
		"clouds": 0.25, "cloud": Color(0.86, 0.68, 0.50), "belly": Color(0.52, 0.42, 0.34), "veil": 0.34, "mist": 0.014, "mist_high": 5.0, "glare": 1.5, "wind": 0.0012,
		"shadows": Color(0.012, 0.006, 0.0), "lights": Color(1.0, 0.93, 0.82), "saturation": 0.94, "contrast": 1.08},
	# frente fria que sobe do sul e derruba a temperatura na Amazônia: céu fechado e baixo, vento, luz fria e mata quieta
	"friagem": {"calm": 1.0, "sun": Vector3(-52, 150, 0), "color": Color(0.80, 0.87, 0.95), "energy": 1.1, "top": Color(0.42, 0.47, 0.52), "horizon": Color(0.62, 0.66, 0.68),
		"ambient": 1.3, "exposure": 1.24, "fog": Color(0.55, 0.61, 0.65), "fog_energy": 0.72, "density": 0.007, "tom": Vector3(0.74, 0.82, 0.90), "shafts": 0.0, "wet": 0.7, "sight": 0.92, "hearing": 0.8,
		"clouds": 0.92, "cloud": Color(0.74, 0.78, 0.81), "belly": Color(0.44, 0.48, 0.52), "veil": 0.12, "mist": 0.018, "mist_high": 1.7, "glare": 0.6, "wind": 0.0036,
		"shadows": Color(0.0, 0.006, 0.018), "lights": Color(0.96, 0.99, 1.0), "saturation": 0.86, "contrast": 1.08},
}
