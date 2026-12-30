extends RefCounted
## O que cada objetivo diz. Um tema troca estes textos na chave "goals"; uma fase, na chave "say".
## `task` é a linha de cima da tela, com %s para o que falta; `left`, como dizer que falta um ou vários;
## `hint` aparece ao achar o acampamento; `label`, ao chegar perto; `step`, a cada parte feita;
## `done`, no fim; `won` completa "3 de 3 operadores extraídos ...". {nome} é o nome do refém e {casa}, onde ele ou os dados estão, na planta do acampamento.
## A regra de cada objetivo está em game.gd, e o que ele põe no mapa, em World._goal.

const OBJETIVOS := {
	"dados": {"task": "Recupere os dados {casa}", "hint": "Os dados estão {casa}.", "label": "Copiar dados inimigos",
		"done": "Dados recuperados! Sigam para a extração.", "won": "com os dados."},
	"combustivel": {"task": "Destrua os depósitos de combustível: %s", "left": ["falta 1", "faltam %d"], "hint": "São três depósitos de tambores.", "label": "Armar carga explosiva",
		"step": "Depósito destruído", "done": "Os três depósitos queimaram! Sigam para a extração.", "won": "depois de queimar o combustível."},
	"refem": {"task": "Liberte o pesquisador {casa}", "hint": "O pesquisador está amarrado {casa}.", "label": "Cortar as cordas do pesquisador",
		"done": "{nome} está com vocês. Levem-no vivo até a clareira.", "won": "com o pesquisador vivo.", "wait": "O helicóptero só vem com o pesquisador na clareira.", "lost": "O pesquisador morreu."},
	"chefe": {"task": "Neutralize o chefe", "hint": "O chefe está no acampamento: a Batedora pode marcá-lo com Q.",
		"done": "Chefe neutralizado! Sigam para a extração.", "won": "depois de neutralizar o chefe."},
	"cargas": {"task": "Marque as cargas de contrabando: %s", "left": ["falta 1", "faltam %d"], "hint": "Uma das cargas está aqui.", "label": "Prender o rastreador na carga",
		"step": "Carga marcada", "done": "Cargas marcadas! Sigam para a extração.", "won": "com as três cargas marcadas."},
	"amostras": {"task": "Recupere as amostras: %s", "left": ["falta 1 lote", "faltam %d lotes"], "hint": "As amostras estão em três pontos do acampamento.", "label": "Pegar o lote de amostras",
		"step": "Lote recolhido", "done": "Amostras recuperadas! Sigam para a extração.", "won": "com as amostras recuperadas."},
	"escavadeira": {"task": "Siga a marca da esteira e ache a escavadeira", "hint": "A marca da esteira sai do acampamento e entra na mata.", "found": "Há uma máquina debaixo dessa palha!", "label": "Tirar a palha",
		"bare": "É a escavadeira. Arme a carga no motor.", "arm": "Armar a carga no motor", "uncover": "Tire a palha de cima da máquina", "charge": "Arme a carga no motor da escavadeira", "away": "Afastem-se da escavadeira!",
		"done": "Escavadeira destruída! Sigam para a extração.", "won": "depois de destruir a escavadeira."},
	"animais": {"task": "Solte os animais: %s", "left": ["falta 1 gaiola", "faltam %d gaiolas"], "hint": "As gaiolas estão espalhadas pelo acampamento.", "label": "Abrir a gaiola",
		"step": "Bichos soltos", "done": "Todos os animais estão livres! Sigam para a extração.", "won": "com todos os animais soltos."},
	"maquinas": {"task": "Destrua as motobombas: %s", "left": ["falta 1", "faltam %d"], "hint": "São três motobombas: sigam o barulho do motor.", "label": "Armar carga explosiva",
		"step": "Motobomba destruída", "done": "Sem as bombas, o garimpo parou! Sigam para a extração.", "won": "depois de parar o garimpo."},
	"laboratorio": {"task": "Destrua o laboratório: %s", "left": ["falta 1 ponto", "faltam %d pontos"], "hint": "São três pontos de refino. Atirem de longe: ali tudo pega fogo.", "label": "Armar carga explosiva",
		"step": "Ponto de refino destruído", "done": "O laboratório virou cinza! Sigam para a extração.", "won": "depois de queimar o laboratório da droga."},
	"defesa": {"task": "Recupere os dados {casa}", "locate": "Socorram o posto amigo", "hint": "Sigam para o norte, na direção dos tiros.", "taken": "“Que bom ver vocês! Escolham uma barricada e peguem munição: eles estão voltando!”",
		"ready": "Preparem-se: ataque %d de %d em %d s", "hold": "Defendam o posto: ataque %d de %d, %s", "left": ["falta 1", "faltam %d"],
		"done": "O posto resistiu! Sigam para a extração.", "won": "depois de salvar o posto.", "lost": "O posto caiu: nenhum soldado sobreviveu."},
}
