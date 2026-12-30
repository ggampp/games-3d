extends RefCounted

const FASE := {
	"id": "jamari", "after": "machado", "escape": true, "base": "mutum", "acampamento": "garimpo_balsa", "mata": "praia", "name": "Verão no Jamari", "place": "Rio Jamari, Rondônia", "at": Vector2(-63.15, -9.15),
	"goal": "combustivel", "tanks": "conteiner", "convoy": [], "clima": "sol", "when": "Verão, rio no osso", "level": 2, "foes": 17, "seed": 2309,
	"lay": {"flip": 1.0, "start": -6.0, "river": 10.0, "camp": 0.0}, "mix": {"embauba": 1.8, "palmeira": 1.5, "antigo": 0.6, "bambu": 0.5},
	"say": {"combustivel": {"task": "Destrua o diesel da praia: %s", "hint": "O diesel está em três depósitos na areia.",
		"done": "Os três depósitos queimaram! Sigam para a extração.", "won": "depois de queimar o diesel da praia."}},
	"region": {"km": 16.0, "x": 0.4, "names": []},
	"task": "Queimar o diesel deixado na areia",
	"brief": "No verão o Jamari desce até a areia. Os barcos não sobem, e o diesel da próxima cheia fica em três depósitos na praia, no meio da mata. Queimem os três. A descida é de corda. Não há estrada.",
}
