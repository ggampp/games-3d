# Temas e fases

Tudo que muda de um tema para outro, ou de uma fase para outra, está nesta pasta, em arquivos de dados. O código (`scripts/`) só os lê.

```
temas/
  amazonia/          um tema: a pasta é o nome dele no código
    tema.gd          nomes, árvores, bichos, cores, inimigos
    mapa.gd          rios, fronteiras e cidades da tela de missões
    fases/           um arquivo por fase, na ordem do nome
  serra/             outro tema, feito só com dados
  comum/             o que todos podem usar
    padrao.gd        o que um tema tem quando não diz outra coisa
    objetivos.gd     textos de cada objetivo
    climas.gd        luz, neblina, chuva e neve
    arvores.gd       espécies que o jogo sabe desenhar
    tracados/        desenho do mapa: rastros, ponte, rondas, extração
    acampamentos/    o que há dentro do acampamento e onde
```

Depois de mexer em qualquer coisa, rode a conferência. Ela diz o que falta e em que fase:

```
godot --headless --path . res://tests/temas.tscn
godot --headless --fixed-fps 60 --path . res://tests/missoes.tscn -- 2 tema=serra
godot --headless --fixed-fps 60 --path . res://tests/playtest.tscn -- bot 1 tema=serra missao=2
```

A primeira confere os arquivos, a segunda anda pelo mapa e a terceira joga a fase até o fim. Sem `--headless`, `temas.tscn` também fotografa título, mapa, base e fase em `shots/tema_<nome>.png`.

## Criar uma fase

Copie um arquivo de `fases/`, dê o próximo número e mude os valores. Ela aparece no mapa sozinha.

| Chave | O que é |
|---|---|
| `id` | nome interno, sem repetir em tema nenhum: é como o tempo fica guardado |
| `name`, `place`, `when`, `task`, `brief` | textos da ficha |
| `at` | longitude e latitude no mapa; `"tag": -1` põe o nome acima do alfinete |
| `goal` | `dados`, `combustivel`, `refem`, `chefe`, `cargas`, `amostras` ou `defesa`; uma lista é cumprida em ordem |
| `waves` | só na defesa: inimigos de cada onda, no Normal |
| `level`, `foes` | perigo de 1 a 4 (do 3 em diante há tropa de elite) e inimigos no Normal |
| `clima` | um de `climas.gd` ou do tema |
| `seed` | outro número muda morros, árvores e mato |
| `tracado` | um de `tracados/`; sem isto, `ribeira` |
| `lay` | ajuste do traçado: `flip` -1 espelha; `start`, `river` e `camp` deslocam partida, pontes e acampamento, em metros |
| `mix` | multiplica a quantidade de cada árvore do tema |
| `tents`, `gear` | quatro barracas, e objetos como `[modelo, x, z, giro]`, a partir do centro do acampamento |
| `rides` | quadriciclo que espera na clareira da chegada, ao lado da moto e do jipe, que estão em todas |
| `posts` | rondas a mais, só desta fase |
| `say` | troca textos do objetivo: `{"refem": {"task": "..."}}`; as chaves estão em `objetivos.gd` |
| `hostage`, `boss` | nome e corpo do refém; corpo e arma do chefe |

## Criar um tema

1. Crie `temas/<nome>/` com `tema.gd`, `mapa.gd` e `fases/`. O mais fácil é copiar `serra/`.
2. Em `tema.gd` só são obrigatórios `name`, `tagline`, `base`, `trees`, `camp_trees` e `trail_tree`. O resto vem de `comum/padrao.gd`, onde cada chave está explicada.
3. No título, A e D passam a mostrar o tema novo.

O que o tema pode trocar: nome do jogo, capa, bandeira, cores da tela e do mapa, textos, nome e corpo da equipe, inimigos, chefe, refém, gente da base, árvores, chão, capim, mato, morros, bichos, climas e som de fundo (`mata` ou `vento`).

Para refazer a capa com uma foto da equipe em uma fase do próprio tema: `godot --path . res://tests/temas.tscn -- capa serra 3`. Salva em `art/capas/` a imagem do título e a do arsenal.

**Clima próprio.** Copie um de `comum/climas.gd` para a chave `climas` do tema e mude os valores; o começo daquele arquivo explica cada um. Além da luz, um clima define as nuvens (`clouds`, `cloud`, `belly`), a névoa rente ao chão (`mist`, `mist_high`), o clarão que põe as árvores em silhueta (`glare`) e a cor de filme (`shadows`, `lights`, `saturation`, `contrast`). Com `"falls": "chuva"`, mata, roupa e objetos ficam molhados, a trilha enche e os pingos estouram no chão. Para ver e medir: `godot --path . res://tests/clima.tscn -- nome tema=serra 3`, que salva `shots/clima_nome_serra_3.jpg`.

**Traçado ou acampamento próprio.** Crie `tracados/` ou `acampamentos/` dentro do tema, com as mesmas chaves dos comuns. O tema procura primeiro na pasta dele. `encosta.gd` é um exemplo de traçado bem diferente do original.

**Árvore, bicho, arma ou corpo novo.** Isso pede modelo 3D e passa por `models/fontes/`. Depois, a espécie entra em `comum/arvores.gd`, o bicho em `scripts/bicho.gd`, a arma em `scripts/arsenal.gd` e o corpo em `scripts/rig.gd`.

## O que ainda é fixo

O rio corta todo mapa em z = 10 e o jogo vai do sul ao norte. A base é a mesma em todos os temas, com nome, hora, árvores e gente do tema. As três habilidades da equipe também não mudam. Um objetivo com regra nova precisa de código em `scripts/game.gd` e `World._goal`.
