extends RefCounted

const FASE := {
	"id": "regatao", "after": "caipora", "escape": true, "base": "envira", "tracado": "rio", "barco": "ida_volta", "lancha": "voadeira", "acampamento": "deposito", "mata": "varzea", "water": "branca", "name": "O Regatão", "place": "Alto Juruá, Acre", "at": Vector2(-72.64, -7.72),
	"goal": "dados", "convoy": [], "clima": "chuva", "when": "Manhã de chuva", "level": 3, "foes": 18, "seed": 8641,
	"barreira": 0.47,
	"lay": {"flip": 1.0, "start": 5.0, "river": -4.0, "camp": -2.0}, "mix": {"embauba": 1.3},
	"say": {"dados": {"task": "Pegue o caderno do regatão {casa}", "hint": "O caderno está {casa}.", "label": "Pegar o caderno", "done": "O caderno está com vocês! Sigam para a extração.", "won": "com o caderno do regatão."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Rio Juruá", 0.445, 0.811, 19.3], ["Igarapé Coroa", 0.974, 0.786, -83.1]]},
	"task": "Pegar o caderno do regatão e voltar pelo rio",
	"brief": "O regatão vende sal e pilha de porto em porto e, por baixo, leva droga e pele. Tudo está anotado em um caderno, no depósito dele. Subam o Juruá de voadeira, na chuva, passem a barreira, peguem o caderno e voltem ao porto. Na volta as lanchas deles vão estar na água. O helicóptero espera na clareira."
}
