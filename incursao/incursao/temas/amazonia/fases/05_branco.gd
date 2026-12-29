extends RefCounted

const FASE := {
	"id": "branco", "after": "anaua", "base": "jacamim", "mata": "galeria", "water": "branca", "name": "Rota do Contrabando", "place": "Vale do Rio Branco, Roraima", "at": Vector2(-60.9, 1.35),
	"tracado": "estrada", "goal": "cargas", "rides": ["quadri_areia", "moto", "jipe_militar"], "clima": "sol", "when": "Manhã de sol", "level": 2, "foes": 17, "seed": 211,
	"lay": {"flip": 1.0, "start": 8.0, "river": -4.0, "camp": -5.0}, "mix": {"palmeira": 1.6, "bambu": 1.8, "antigo": 0.6},
	"tents": ["barraca_pau", "barraca_remendada", "barraca_domo", "barraca_remendada"], "gear": [["toldo", -13.5, 13.0, 0.3], ["carga", 15.8, -4.4, 1.2], ["caixa_reforcada", -14.0, 12.6, 0.9], ["cama_rustica", -18.2, -0.4, 1.5]],
	"posts": [[Vector2(-23, 46), Vector2(-30, 50)], [Vector2(-43, -5), Vector2(-38, -11)], [Vector2(-28, 40)], [Vector2(-44, -12)]],
	"region": {"km": 16.0, "x": 0.4, "names": [["Rio Barauana", 0.804, 0.392, -17.0]]},
	"task": "Marcar três cargas para apreensão",
	"brief": "Contrabandistas usam a mata como depósito. Há três cargas: duas escondidas perto da trilha do oeste e uma no acampamento. Coloquem um rastreador em cada uma e saiam. A descida é a 1 km, onde o apoio deixou jipe e motos. De motor se chega antes, mas eles ouvem.",
}
