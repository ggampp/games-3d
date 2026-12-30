extends RefCounted

const FASE := {
	"id": "rede_camuflada", "after": "furo_ro", "escape": true, "base": "mutum", "acampamento": "laboratorio", "mata": "galeria", "name": "Debaixo da Rede", "place": "Oeste de Rondônia", "at": Vector2(-63.60, -12.00),
	"goal": ["dados", "laboratorio"], "convoy": ["moto_velha", "moto_carga"], "clima": "noite", "when": "Noite sem lua", "level": 4, "foes": 26, "seed": 7019,
	"lay": {"flip": -1.0, "start": 10.0, "river": -6.0, "camp": -3.0}, "mix": {"antigo": 1.3},
	"say": {"dados": {"label": "Copiar a lista de compradores", "done": "Lista copiada! Falta o laboratório.", "won": "com a lista de quem compra."}},
	"region": {"km": 16.0, "x": 0.4, "names": []},
	"task": "Copiar a lista de compradores e destruir o laboratório",
	"brief": "É o maior laboratório da fronteira, e muda de lugar a cada dois meses. Hoje está aqui. No barraco do químico há uma lista de quem compra: copiem primeiro, porque depois da primeira explosão ninguém volta lá dentro. Então destruam as três fornalhas e corram: a extração é do outro lado do rio.",
}
