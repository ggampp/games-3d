extends RefCounted

const FASE := {
	"id": "caipora", "after": "tabocal", "base": "envira", "mata": "tabocal", "name": "O Canal Seco", "place": "Igarapé Caipora, Acre", "at": Vector2(-72.70, -9.18),
	"tents": ["barraca_pau", "toldo", "barraca_remendada", "barraca_pau"],
	"gear": [["carga", -13.5, 13.0, 0.3], ["caixa_reforcada", 15.8, -4.4, 1.2], ["cama_rede", -17.6, -0.6, 1.5], ["corda_rolo", -14.0, 12.6, 0.8]],
	"goal": "cargas", "convoy": [], "clima": "friagem", "when": "Verão, dia de friagem", "level": 2, "foes": 17, "seed": 2113,
	"lay": {"flip": -1.0, "start": 8.0, "river": 4.0, "camp": -2.0}, "mix": {"bambu": 1.6, "palmeira": 1.5, "antigo": 1.2, "embauba": 0.8},
	"say": {"cargas": {"task": "Marque os fardos no canal: %s", "hint": "Os fardos estão no canal seco, entre os troncos.",
		"done": "Fardos marcados! Sigam para a extração.", "won": "com os fardos do canal marcados."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Rio Juruá", 0.377, 0.357, 7.8], ["Igarapé São João", 0.655, 0.549, 0.1]]},
	"task": "Marcar os fardos no igarapé seco",
	"brief": "Entrou uma friagem do sul: céu baixo, vento, e a mata calada. No verão o Caipora seca. O igarapé vira um corredor de lama, tronco caído e ostra na margem, e a carga passa a pé. Há três fardos no canal. Marquem cada um. A descida é de corda, no meio da mata. Não há estrada.",
}
