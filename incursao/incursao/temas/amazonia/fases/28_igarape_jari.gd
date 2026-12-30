extends RefCounted

const FASE := {
	"id": "igarape_jari", "after": "rio_negro", "base": "ararajuba", "acampamento": "garimpo_balsa", "mata": "escudo", "water": "garimpo", "name": "Igarapé do Jari", "place": "Vale do Jari, Amapá", "at": Vector2(-52.48, -0.65),
	"goal": "dados", "barcos": [["draga", -12.0, 9.4, 0.1]], "convoy": [], "clima": "neblina", "when": "Manhã de névoa", "level": 1, "foes": 13, "seed": 4591,
	"lay": {"flip": 1.0, "start": 7.0, "river": 8.0, "camp": -2.0}, "mix": {"antigo": 1.3},
	"say": {"dados": {"task": "Copie o caderno {casa}", "label": "Copiar o caderno", "done": "Caderno copiado! Sigam para a extração.", "hint": "O caderno está {casa}, perto da balsa.", "won": "com o caderno do Jari."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Rio Jari", 0.12, 0.632, -45.7], ["Córrego Igarapé Maica", 0.816, 0.881, 11.4], ["Morros", 0.853, 0.271, 0.0]]},
	"task": "Copiar o caderno da balsa",
	"brief": "Acima das máquinas o igarapé desce claro. Aqui, junto da balsa, a água já é leite com barro, e a pedra da beira some debaixo da lama. O caderno diz quem compra o ouro. Copiem o caderno. A descida é de corda. Não há estrada.",
}
