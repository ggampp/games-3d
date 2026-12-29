extends RefCounted

const FASE := {
	"id": "foz_amapa", "after": "araguari", "escape": true, "base": "ararajuba", "mata": "varzea", "flood": 0.38, "name": "Cheia da Foz", "place": "Canal do Amazonas, Amapá", "at": Vector2(-51.25, -0.60),
	"tents": ["toldo", "barraca_pau", "barraca_remendada", "toldo"],
	"gear": [["caixa_metal", -13.5, 13.0, 0.3], ["lampiao", 15.8, -4.4, 1.2], ["cama_rede", -17.6, -0.6, 1.5], ["corda_rolo", -14.0, 12.6, 0.8]],
	"goal": "refem", "convoy": [], "clima": "tempestade", "when": "Inverno, noite de temporal", "level": 4, "foes": 25, "seed": 4933,
	"lay": {"flip": 1.0, "start": -6.0, "river": 9.0, "camp": 3.0}, "mix": {"palmeira": 1.4},
	"hostage": {"name": "Caetano", "look": "sobrevivente"},
	"say": {"refem": {"task": "Solte {nome} na tenda de comando", "hint": "{nome} está na tenda, em cima do estrado.", "label": "Cortar as cordas", "done": "{nome} está com vocês. Levem até a clareira.", "won": "com {nome} a salvo.", "wait": "O helicóptero só vem com {nome} na clareira.", "lost": "{nome} morreu."}},
	"region": {"km": 16.0, "x": 0.4, "names": []},
	"task": "Tirar Caetano do estrado",
	"brief": "Na cheia a mata da foz vira canal. Caetano pilotava o barco da carga, quis parar e está preso na tenda do estrado. Tirem-no de lá. O temporal cobre a chegada. A descida é de corda, na restinga. Fora do rastro é água: segura o passo e faz barulho.",
}
