extends RefCounted

const FASE := {
	"id": "tapajos", "after": "rio_negro", "base": "arara", "acampamento": "garimpo_cava", "mata": "garimpo", "name": "Garimpo em Chamas", "place": "Médio Tapajós, Pará", "at": Vector2(-57.4, -6.0),
	"tracado": "estrada", "goal": "combustivel", "rides": ["quadri_areia", "moto", "jipe_militar"], "clima": "sol", "when": "Meio-dia, sol forte", "level": 2, "foes": 16, "seed": 41,
	"lay": {"flip": -1.0, "start": 14.0, "river": 6.0, "camp": -4.0}, "mix": {"palmeira": 2.0, "embauba": 1.8, "antigo": 0.4},
	"region": {"km": 16.0, "x": 0.4, "names": [["Morros", 0.818, 0.723, 0.0]]},
	"task": "Destruir os três depósitos de combustível",
	"brief": "Um garimpo ilegal envenena o rio com mercúrio e se mantém com combustível escondido na mata. Destruam os três depósitos: com carga explosiva ou a tiros, mas de longe. A descida é a 1 km dali, onde um grupo de apoio deixou jipe e motos: parem antes do fim da estrada.",
}
