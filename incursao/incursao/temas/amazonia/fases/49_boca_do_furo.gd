extends RefCounted

const FASE := {
	"id": "boca_do_furo", "after": "galeria_to", "base": "curio", "tracado": "rio", "barco": "ida", "lancha": "voadeira", "acampamento": "cacadores", "mata": "praia", "water": "clara", "name": "A Boca do Furo", "place": "Rio Tocantins, acima de Palmas", "at": Vector2(-48.42, -10.75),
	"goal": ["animais", "chefe"], "convoy": [], "clima": "neblina", "when": "Amanhecer", "level": 2, "foes": 16, "seed": 8537,
	"barreira": 0.52, "patrulhas": [[0.60, 0.76]],
	"lay": {"flip": -1.0, "start": -4.0, "river": 6.0, "camp": 0.0}, "mix": {"palmeira": 1.3},
	"boss": {"look": "pistoleiro", "gun": "sks"},
	"say": {"chefe": {"hint": "O dono da caçada está no acampamento: a Batedora pode marcá-lo com Q.", "done": "Dono da caçada neutralizado! Sigam para a extração.", "won": "depois de acabar com a caçada."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Rio Tocantins", 0.538, 0.562, 62.9]]},
	"task": "Passar a barreira do rio e acabar com a caçada",
	"brief": "Os caçadores fecharam a boca do furo com uma balsa e uma linha de tambores. Vocês vão de voadeira, baixa e leve, sem metralhadora: quem não pilota atira ajoelhado. Passem pela abertura ou calem a balsa. No acampamento, soltem os animais e peguem o dono da caçada. O helicóptero busca vocês lá."
}
