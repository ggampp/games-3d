extends RefCounted

const FASE := {
	"id": "serra_serraria", "name": "Última Serraria", "place": "Campos de Lages, Santa Catarina", "at": Vector2(-51.0, -27.3), "tag": -1,
	"tracado": "estrada", "goal": ["combustivel", "chefe"], "clima": "noite_fria", "when": "Noite de neve", "level": 4, "foes": 26, "seed": 941,
	"tents": ["alojamento", "barraca_domo", "tenda_lona", "barraca"], "gear": [["toldo", -13.5, 13.0, 0.3], ["bau_municao", -14.0, 12.8, 0.9], ["carga", 15.8, -4.4, 1.2], ["beliche_velho", -17.6, -0.6, 1.5]],
	"lay": {"flip": 1.0, "start": -10.0, "river": 6.0, "camp": -4.0}, "mix": {"pinheiro": 1.2},
	"task": "Queimar o combustível e neutralizar o dono da serraria",
	"brief": "A serraria que move a quadrilha trabalha à noite, com gerador a diesel e guarda armada. Queimem os três depósitos e neutralizem o dono. Depois disso, a serra volta a ser só vento. O helicóptero deixa vocês a 1 km, na estrada das toras: subam de jipe e parem antes do fim.",
	"say": {"chefe": {"task": "Neutralize o dono da serraria", "hint": "O dono está no acampamento: a Batedora pode marcá-lo com Q.", "done": "Dono da serraria neutralizado! Sigam para a extração.", "won": "depois de fechar a serraria."}},
}
