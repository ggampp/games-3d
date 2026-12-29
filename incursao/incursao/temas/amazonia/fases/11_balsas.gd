extends RefCounted

const FASE := {
	"id": "balsas", "after": "jurua", "base": "harpia", "mata": "varzea", "water": "garimpo", "name": "Arroto no Madeira", "place": "Médio Madeira, Amazonas", "at": Vector2(-60.8, -5.5),
	"tents": ["barraca_pau", "toldo", "barraca_remendada", "barraca"],
	"gear": [["barril", -13.5, 13.0, 0.3], ["botijao", -13.2, 12.5, 0.6], ["corda_rolo", 15.8, -4.4, 1.2], ["cama_velha", -17.6, -0.6, 1.5]],
	"goal": "combustivel", "tanks": "conteiner", "convoy": [], "clima": "chuva", "when": "Tarde de chuva", "level": 2, "foes": 18, "seed": 1747,
	"lay": {"flip": -1.0, "start": 10.0, "river": 8.0, "camp": -3.0}, "mix": {"palmeira": 1.8, "embauba": 1.5, "bambu": 1.3, "antigo": 0.45},
	"say": {"combustivel": {"task": "Destrua o diesel das dragas: %s", "hint": "O diesel das dragas está em três depósitos na beira.",
		"done": "Os três depósitos queimaram! As bombas param sem diesel. Sigam para a extração.", "won": "depois de queimar o diesel das dragas."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Rio Mataurá", 0.77, 0.199, -31.2], ["Rio Madeira", 0.095, 0.538, -3.9]]},
	"task": "Queimar o diesel que alimenta as dragas",
	"brief": "As dragas ilegais ficam no próprio rio: uma ponta no leito, uma bomba e um motor a diesel que não desliga. O som é o arroto, o dia inteiro. O que as segura na água é o diesel da margem. Destruam os três depósitos. A água é café com leite e a beira é lama. Não há estrada: a descida é na mata, de corda.",
}
