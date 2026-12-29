extends RefCounted

const FASE := {
	"id": "ramal_acre", "after": "caipora", "escape": true, "base": "envira", "mata": "terra_firme", "name": "O Ramal", "place": "Leste do Acre", "at": Vector2(-66.95, -9.95),
	"tents": ["barraca", "tenda_lona", "barraca", "alojamento"],
	"gear": [["mesa_radio", -13.5, 13.0, 0.3], ["barril", 15.8, -4.4, 1.2], ["beliche_velho", -17.6, -0.6, 1.5], ["caixa_reforcada", -14.0, 12.6, 0.8]],
	"tracado": "estrada", "goal": "chefe", "rides": ["quadri_areia", "moto", "jipe_militar"], "clima": "fumaca", "when": "Fim de tarde, com fumaça", "level": 3, "foes": 22, "seed": 2909,
	"lay": {"flip": 1.0, "start": 8.0, "river": -6.0, "camp": 4.0}, "mix": {"embauba": 1.6},
	"boss": {"look": "jaqueta", "gun": "sks"},
	"say": {"chefe": {"hint": "O chefe está no acampamento: a Batedora pode marcá-lo com Q.", "done": "Chefe neutralizado! Sigam para a extração.", "won": "depois de neutralizar o chefe do ramal."}},
	"region": {"km": 16.0, "x": 0.4, "names": []},
	"task": "Neutralizar o chefe do ramal",
	"brief": "O ramal sai da estrada e entra numa clareira de quem tira madeira, e o que sobra eles queimam: a fumaça encurta a vista. O caminhão entra vazio e sai carregado de noite. O chefe está no acampamento hoje. Neutralizem-no e saiam. A descida é a 1 km, onde o apoio deixou jipe e motos: parem o motor longe.",
}
