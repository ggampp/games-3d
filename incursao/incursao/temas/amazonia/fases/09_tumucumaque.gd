extends RefCounted

const FASE := {
	"id": "tumucumaque", "after": "barranco", "escape": true, "base": "arara", "mata": "escudo", "name": "Pista Fantasma", "place": "Tumucumaque, norte do Pará", "at": Vector2(-54.6, 1.35),
	"tracado": "estrada_encosta",
	"tents": ["tenda_lona", "barraca_domo", "barraca_pau", "barraca"], "gear": [["toldo", -13.5, 13.0, 0.3], ["carga", 15.8, -4.4, 1.2], ["caixa_metal", -14.0, 12.8, 0.9], ["beliche_velho", -17.6, -0.6, 1.5]],
	"goal": ["combustivel", "dados"], "clima": "tarde", "when": "Fim de tarde", "level": 4, "foes": 25, "seed": 1013,
	"lay": {"flip": 1.0, "start": 0.0, "river": 0.0, "camp": 0.0}, "mix": {"sentinela": 1.5, "palmeira": 1.4},
	"region": {"km": 16.0, "x": 0.4, "names": [["Morros", 0.45, 0.945, 0.0]]},
	"task": "Queimar o combustível dos aviões e copiar o plano de voo",
	"brief": "Aviões sem registro pousam em uma pista que não está em mapa nenhum. Queimem o combustível deles e copiem o plano de voo: é a prova de quem ainda paga a conta. A chegada é a 1 km, pela estrada que abastece a pista: o apoio deixou jipe e motos na clareira.",
	"say": {"dados": {"task": "Copie o plano de voo na tenda de comando", "hint": "O plano de voo está na tenda de comando.", "label": "Copiar o plano de voo", "done": "Plano de voo copiado! Sigam para a extração.", "won": "com o plano de voo."}},
}
