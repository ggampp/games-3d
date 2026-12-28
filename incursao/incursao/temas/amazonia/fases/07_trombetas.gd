extends RefCounted

const FASE := {
	"id": "trombetas", "after": "tapajos", "base": "arara", "mata": "escudo", "name": "Cerco no Trombetas", "place": "Rio Trombetas, Pará", "at": Vector2(-56.9, 0.35),
	"goal": "defesa", "clima": "chuva", "when": "Fim de tarde, chuva", "level": 3, "foes": 9, "waves": [6, 8, 10], "seed": 419,
	"lay": {"flip": 1.0, "start": -8.0, "river": 7.0, "camp": 0.0}, "mix": {"carvalho": 1.5, "sentinela": 1.4},
	"tents": ["alojamento", "barraca", "barraca", "tenda_lona"], "gear": [["toldo", -13.5, 13.0, 0.3], ["suprimentos", -13.4, 12.8, 0.35], ["estante", 16.4, -4.3, -1.4], ["bau_municao", 1.9, -3.6, 0.2], ["bau_municao", 8.4, 8.4, 0.3]],
	"task": "Chegar ao posto e resistir a três ondas",
	"brief": "O posto de vigilância foi evacuado, mas o rádio ainda transmite as provas contra os madeireiros, que vêm calá-lo. Cheguem lá, ocupem as barricadas e segurem três ondas de ataque.",
}
