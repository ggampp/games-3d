extends RefCounted

const FASE := {
	"id": "serra_fronteira", "name": "Carga na Fronteira", "place": "Alto Uruguai, divisa com a Argentina", "at": Vector2(-53.35, -26.98),
	"tracado": "estrada_encosta",
	"tents": ["barraca_domo", "tenda_lona", "barraca", "barraca_pau"], "gear": [["toldo", -13.5, 13.0, 0.3], ["carga", 15.8, -4.4, 1.2], ["caixa_reforcada", -14.0, 12.6, 0.9], ["cama_rustica", -18.2, -0.4, 1.5]],
	"goal": "cargas", "rides": ["quadri_areia", "moto", "jipe_militar"], "clima": "neblina", "when": "Manhã de neblina", "level": 2, "foes": 20, "seed": 733,
	"lay": {"flip": 1.0, "start": 0.0, "river": 0.0, "camp": 0.0}, "mix": {"carvalho": 1.6, "bambu": 2.0},
	"task": "Marcar três cargas para apreensão",
	"brief": "O contrabando atravessa o Uruguai à noite e dorme na mata. Há três cargas: duas perto da trilha do leste e uma no acampamento. Coloquem um rastreador em cada uma e saiam sem deixar rastro. Vocês descem a 1 km, na estrada dos contrabandistas, onde o apoio deixou jipe e motos.",
}
