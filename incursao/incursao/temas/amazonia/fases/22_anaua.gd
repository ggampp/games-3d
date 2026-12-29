extends RefCounted

const FASE := {
	"id": "anaua", "after": "rio_negro", "base": "jacamim", "mata": "igapo", "name": "Igapó do Anauá", "place": "Baixo Anauá, Roraima", "at": Vector2(-60.90, 0.00),
	"tents": ["barraca_pau", "toldo", "barraca_remendada", "barraca_pau"],
	"gear": [["caixa_metal", -13.5, 13.0, 0.3], ["mesa_radio", 15.8, -4.4, 1.2], ["cama_rede", -17.6, -0.6, 1.5], ["corda_rolo", -14.0, 12.6, 0.8]],
	"goal": "dados", "convoy": [], "clima": "neblina", "when": "Manhã de névoa", "level": 1, "foes": 12, "seed": 3613,
	"lay": {"flip": 1.0, "start": -12.0, "river": -6.0, "camp": 4.0}, "mix": {},
	"say": {"dados": {"task": "Copie o caderno na tenda de comando", "label": "Copiar o caderno", "done": "Caderno copiado! Sigam para a extração.", "hint": "O caderno está na tenda, junto do rádio.", "won": "com o caderno do igapó."}},
	"region": {"km": 16.0, "x": 0.4, "names": []},
	"task": "Copiar o caderno do igapó",
	"brief": "No igapó a névoa cola na água preta, e a raiz fica no ar quando o rio desce. Um posto de rádio avisa os barcos do contrabando, e quem passa fica anotado. Copiem o caderno. A descida é de corda. Não há estrada.",
}
