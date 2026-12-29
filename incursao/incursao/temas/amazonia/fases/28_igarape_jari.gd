extends RefCounted

const FASE := {
	"id": "igarape_jari", "after": "rio_negro", "base": "ararajuba", "mata": "escudo", "water": "garimpo", "name": "Igarapé do Jari", "place": "Vale do Jari, Amapá", "at": Vector2(-52.48, -0.65),
	"tents": ["barraca_pau", "toldo", "barraca_remendada", "barraca_pau"],
	"gear": [["caixa_metal", -13.5, 13.0, 0.3], ["barril", 15.8, -4.4, 1.2], ["cama_rede", -17.6, -0.6, 1.5], ["corda_rolo", -14.0, 12.6, 0.8]],
	"goal": "dados", "convoy": [], "clima": "neblina", "when": "Manhã de névoa", "level": 1, "foes": 13, "seed": 4591,
	"lay": {"flip": 1.0, "start": 7.0, "river": 8.0, "camp": -2.0}, "mix": {"antigo": 1.3},
	"say": {"dados": {"task": "Copie o caderno na tenda de comando", "label": "Copiar o caderno", "done": "Caderno copiado! Sigam para a extração.", "hint": "O caderno está na tenda, perto da balsa.", "won": "com o caderno do Jari."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Rio Jari", 0.12, 0.632, -45.7], ["Córrego Igarapé Maica", 0.816, 0.881, 11.4], ["Morros", 0.853, 0.271, 0.0]]},
	"task": "Copiar o caderno da balsa",
	"brief": "Acima das máquinas o igarapé desce claro. Aqui, junto da balsa, a água já é leite com barro, e a pedra da beira some debaixo da lama. O caderno diz quem compra o ouro. Copiem o caderno. A descida é de corda. Não há estrada.",
}
