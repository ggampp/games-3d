extends RefCounted

const FASE := {
	"id": "serra_geada", "name": "Geada no Pelotas", "place": "São Joaquim, Santa Catarina", "at": Vector2(-49.75, -28.42),
	"tents": ["barraca", "barraca_domo", "barraca", "barraca_remendada"], "gear": [["toldo", -13.5, 13.0, 0.3], ["suprimentos", -13.4, 12.8, 0.35], ["cama_velha", 16.2, -4.4, 1.3], ["kit_trilha", 1.9, 3.8, 0.4]],
	"goal": "dados", "clima": "geada", "when": "Amanhecer com geada", "level": 1, "foes": 16, "seed": 611,
	"lay": {"flip": -1.0, "start": 6.0, "river": 4.0, "camp": -6.0}, "mix": {},
	"task": "Copiar os registros da tenda de comando",
	"brief": "Uma quadrilha corta araucárias protegidas e guarda os registros de venda no acampamento. Copiem tudo e saiam antes que o sol derreta a geada. O chão branco range: eles ouvem mais longe.",
	"say": {"dados": {"task": "Copie os registros na tenda de comando", "hint": "Os registros estão na tenda de comando.", "label": "Copiar os registros de venda", "done": "Registros copiados! Sigam para a extração.", "won": "com os registros."}},
}
