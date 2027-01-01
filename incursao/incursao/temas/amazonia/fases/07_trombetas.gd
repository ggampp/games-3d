extends RefCounted

const FASE := {
	"id": "trombetas", "after": "tapajos", "base": "arara", "mata": "escudo", "name": "Cerco no Trombetas", "place": "Rio Trombetas, Pará", "at": Vector2(-56.9, 0.35),
	"goal": "defesa", "clima": "chuva", "when": "Fim de tarde, chuva", "level": 3, "foes": 7, "waves": [9, 12, 15], "friends": ["Sargento Brito", "Socorrista", "Soldado Ramiro", "Soldado Teles", "Soldado Pinho", "Soldado Amaro"], "seed": 419,
	"lay": {"flip": 1.0, "start": -8.0, "river": 7.0, "camp": 0.0}, "mix": {"macaranduba": 1.5, "sentinela": 1.4},
	"tents": ["alojamento", "barraca", "barraca", "tenda_lona"], "gear": [["toldo", -13.5, 13.0, 0.3], ["suprimentos", -13.4, 12.8, 0.35], ["estante", 16.4, -4.3, -1.4], ["bau_municao", 1.9, -3.6, 0.2], ["bau_municao", 8.4, 8.4, 0.3]],
	"region": {"km": 16.0, "x": 0.4, "names": [["Rio Trombetas", 0.584, 0.668, -43.7], ["Morros", 0.315, 0.705, 0.0]]},
	"task": "Socorrer o posto e resistir a três ataques",
	"brief": "“Aqui é o Posto Trombetas! Estamos cercados!” Seis soldados guardam as provas contra os madeireiros e não aguentam mais um ataque sozinhos. Cheguem lá, reforcem as barricadas, levantem os feridos e segurem três ataques com eles.",
}
