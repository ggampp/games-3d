extends RefCounted

const FASE := {
	"id": "ramal_mutum", "after": "furo_ro", "escape": true, "base": "mutum", "mata": "galeria", "water": "branca", "name": "O Ramal do Mutum", "place": "Sul de Rondônia", "at": Vector2(-61.80, -11.40), "tag": -1,
	"tents": ["barraca", "alojamento", "tenda_lona", "barraca"],
	"gear": [["mesa_radio", -13.5, 13.0, 0.3], ["barril", 15.8, -4.4, 1.2], ["beliche_velho", -17.6, -0.6, 1.5], ["caixa_reforcada", -14.0, 12.6, 0.8]],
	"tracado": "estrada", "goal": "chefe", "rides": ["quadri_areia", "moto", "jipe_militar"], "clima": "chuva", "when": "Tarde de chuva", "level": 4, "foes": 25, "seed": 3433,
	"lay": {"flip": -1.0, "start": -8.0, "river": 5.0, "camp": 5.0}, "mix": {"embauba": 1.5},
	"boss": {"look": "veterano", "gun": "fal"},
	"say": {"chefe": {"hint": "O chefe está no acampamento: a Batedora pode marcá-lo com Q.", "done": "Chefe neutralizado! Sigam para a extração.", "won": "depois de neutralizar o chefe do ramal."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Rio Palha", 0.073, 0.377, 10.9], ["Rio Machado", 0.735, 0.605, 1.6], ["Igarapé Grande", 0.566, 0.322, -34.8]]},
	"task": "Neutralizar o chefe da serraria clandestina",
	"brief": "O ramal acaba numa clareira de madeira, debaixo de chuva. O chefe dorme no alojamento e não sai sem escolta. Neutralizem-no e saiam. A descida é a 1 km, onde o apoio deixou jipe e motos. A chuva cobre o motor só de longe.",
}
