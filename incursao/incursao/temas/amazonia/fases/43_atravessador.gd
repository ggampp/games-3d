extends RefCounted

const FASE := {
	"id": "atravessador", "after": "tapajos", "base": "arara", "acampamento": "cacadores", "mata": "escudo", "name": "O Atravessador", "place": "Médio Xingu, Pará", "at": Vector2(-53.20, -3.40),
	"goal": ["animais", "chefe"], "convoy": [], "clima": "tarde", "when": "Fim de tarde", "level": 3, "foes": 21, "seed": 7177,
	"lay": {"flip": -1.0, "start": -6.0, "river": 7.0, "camp": 2.0}, "mix": {"antigo": 1.3, "palmeira": 1.2},
	"boss": {"look": "jaqueta", "gun": "sig550"},
	"say": {"chefe": {"hint": "O atravessador está no acampamento: a Batedora pode marcá-lo com Q.", "done": "Atravessador neutralizado! Sigam para a extração.", "won": "depois de neutralizar o atravessador."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Morros", 0.2, 0.753, 0.0]]},
	"task": "Soltar os animais e neutralizar o atravessador",
	"brief": "Quem caça ganha pouco. Quem ganha é o homem que compra na beira do rio e vende para fora do país: ave, macaco, pele de onça. Hoje ele veio buscar a encomenda. Abram as três gaiolas antes que o barco saia e neutralizem o atravessador. A descida é de corda. Não há estrada.",
}
