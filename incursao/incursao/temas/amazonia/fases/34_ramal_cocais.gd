extends RefCounted

const FASE := {
	"id": "ramal_cocais", "after": "noite_cocais", "base": "babacu", "acampamento": "carvoaria", "mata": "cocais", "name": "O Ramal dos Cocais", "place": "Oeste do Maranhão", "at": Vector2(-47.10, -4.35),
	"tracado": "estrada", "goal": "chefe", "rides": ["quadri_areia", "moto", "jipe_militar"], "clima": "tarde", "when": "Fim de tarde", "level": 3, "foes": 22, "seed": 5623,
	"lay": {"flip": 1.0, "start": -10.0, "river": 4.0, "camp": 5.0}, "mix": {"embauba": 1.4},
	"boss": {"look": "jaqueta", "gun": "fal"},
	"say": {"chefe": {"hint": "O chefe está no acampamento: a Batedora pode marcá-lo com Q.", "done": "Chefe neutralizado! Sigam para a extração.", "won": "depois de neutralizar o chefe dos cocais."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Morros", 0.177, 0.082, 0.0]]},
	"task": "Neutralizar o chefe do ramal",
	"brief": "O ramal entra no palmeiral e acaba num alojamento de quem derruba a mata para grilar a terra. O chefe está lá. Neutralizem-no e saiam. A descida é a 1 km, onde o apoio deixou jipe e motos: parem o motor longe.",
}
