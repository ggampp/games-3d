extends RefCounted

const FASE := {
	"id": "barranco", "after": "tapajos", "base": "arara", "mata": "garimpo", "name": "O Barranco", "place": "Rio Jamanxim, sudoeste do Pará", "at": Vector2(-55.55, -7.15), "tag": -1,
	"tents": ["barraca_pau", "barraca_remendada", "barraca_domo", "toldo"],
	"gear": [["barril", -13.5, 13.0, 0.3], ["botijao", 15.6, -4.2, 1.1], ["lampiao", -14.0, 12.6, 0.8], ["cadeira", -17.6, -0.6, 1.5]],
	"tracado": "estrada", "goal": "chefe", "rides": ["quadri_areia", "moto", "jipe_militar"], "clima": "sol", "when": "Meio-dia, sol a pino", "level": 3, "foes": 22, "seed": 1901,
	"lay": {"flip": 1.0, "start": 6.0, "river": -6.0, "camp": 4.0}, "mix": {"embauba": 2.4, "palmeira": 1.7, "antigo": 0.3},
	"boss": {"look": "barbudo", "gun": "fal"},
	"say": {"chefe": {"hint": "O dono do barranco está no acampamento: a Batedora pode marcá-lo com Q.",
		"done": "Dono do barranco neutralizado! Sigam para a extração.", "won": "depois de neutralizar o dono do barranco."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Morros", 0.065, 0.726, 0.0]]},
	"task": "Neutralizar o dono do barranco",
	"brief": "Aqui o garimpo é um corte de terra nua no meio da mata. Uma mangueira de alta pressão derruba o barranco, a lama passa da canela e o motor é tão alto que o acampamento conversa por gesto. De cada grama, oitenta ficam com o dono. Neutralizem-no e saiam. A descida é a 1 km, na estrada de terra que abastece as bombas: o apoio deixou jipe e motos. Parem o motor longe.",
}
