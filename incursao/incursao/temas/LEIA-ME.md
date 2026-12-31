# Temas e fases

Tudo que muda de um tema para outro, ou de uma fase para outra, está nesta pasta, em arquivos de dados. O código (`scripts/`) só os lê.

```
temas/
  amazonia/          um tema: a pasta é o nome dele no código
    tema.gd          nomes, árvores, bichos, cores, inimigos
    mapa.gd          rios, fronteiras e cidades da tela de missões
    fases/           um arquivo por fase, na ordem do nome
  comum/             o que todos podem usar
    padrao.gd        o que um tema tem quando não diz outra coisa
    objetivos.gd     textos de cada objetivo
    climas.gd        luz, neblina, chuva, fumaça, friagem e neve
    arvores.gd       espécies que o jogo sabe desenhar
    matas.gd         tipos de mata e de água: terra firme, várzea, igapó...
    tracados/        desenho do mapa: rastros, ponte, rondas, extração
    acampamentos/    o que há dentro do acampamento e onde
```

Depois de mexer em qualquer coisa, rode a conferência. Ela diz o que falta e em que fase:

```
godot --headless --path . res://tests/temas.tscn
godot --headless --fixed-fps 60 --path . res://tests/missoes.tscn -- 16
godot --headless --fixed-fps 60 --path . res://tests/playtest.tscn -- bot 1 missao=16
```

A primeira confere os arquivos, a segunda anda pelo mapa e a terceira joga a fase até o fim. Sem `--headless`, `temas.tscn` também fotografa título, mapa, base e fase em `shots/tema_<nome>.png`.

## Criar uma fase

Copie um arquivo de `fases/`, dê o próximo número e mude os valores. Ela aparece no mapa sozinha.

| Chave | O que é |
|---|---|
| `id` | nome interno, sem repetir em tema nenhum: é como o tempo fica guardado |
| `name`, `place`, `when`, `task`, `brief` | textos da ficha |
| `base` | de que base parte: o `id` de uma de `bases`, em `tema.gd`; sem isto, a primeira |
| `mata` | tipo de mata, um de `comum/matas.gd`; sem isto, `terra_firme`. `water` troca só a água: `branca`, `preta`, `clara` ou `garimpo` |
| `flood` | cheia: metros de água sobre o chão da mata, de 0,2 a 0,4. Rastro, acampamento e clareiras ficam secos, e as partes altas viram ilhas |
| `tanks` | só com `combustivel`: `conteiner` troca os tambores por contêineres de mil litros |
| `at` | longitude e latitude no mapa; `"tag": -1` põe o nome acima do alfinete |
| `goal` | `dados`, `combustivel`, `refem`, `chefe`, `cargas`, `amostras`, `animais`, `maquinas`, `laboratorio`, `escavadeira` ou `defesa`; uma lista é cumprida em ordem |
| `acampamento` | qual planta de `acampamentos/`, pelo nome do arquivo; sem isto, `comando`. Precisa servir ao objetivo: `animais` pede `gaiolas`; `maquinas` e `laboratorio`, `alvos`; `defesa`, só `comando` |
| `barcos` | o que há no rio ou na beira dele, como `[modelo, x, z, giro]`, no traçado original: `draga` ou `voadeira` |
| `waves` | só na defesa: inimigos de cada ataque, no Normal |
| `friends` | só na defesa: nome de cada soldado do posto amigo; o primeiro é quem comanda, e quem se chama "Socorrista" levanta os feridos |
| `level`, `foes` | perigo de 1 a 4 (do 3 em diante há tropa de elite) e inimigos no Normal. O perigo também diz a experiência que a fase pede e a que ela rende, e o ritmo dos inimigos que chegam depois do alarme |
| `after` | `id` da fase que é preciso cumprir antes desta, ou uma lista deles; sem isto, só a experiência conta |
| `escape` | `true` põe a extração longe do acampamento, no lugar que o traçado diz em `far` (`extraction` e `trail`, o rastro que leva a ela) |
| `clima` | um de `climas.gd` ou do tema |
| `seed` | outro número muda morros, árvores e mato |
| `barco` | só nos traçados `rio` e `rio_encosta`: `ida` (chega de barco), `fuga` (foge nele; precisa de `escape`) ou `ida_volta` (os dois; precisa de `escape`) |
| `lancha` | o barco da equipe: `patrulha`, `inimiga` (a lancha preta, com metralhadora que gira toda) ou `voadeira` (sem metralhadora) |
| `patrulhas` | lanchas inimigas que rondam o canal: `[[de, até]]`, em partes do curso, de 0 (sul) a 1 (norte) |
| `barreira` | em que parte do curso fica a balsa dos bandidos com a linha de tambores; a passagem é do outro lado |
| `tracado` | um de `tracados/`; sem isto, `ribeira`. `estrada` e `estrada_encosta` são os mapas compridos, em que se chega de jipe ou de moto |
| `lay` | ajuste do traçado: `flip` -1 espelha; `start`, `river` e `camp` deslocam partida, pontes e acampamento, em metros |
| `mix` | multiplica a quantidade de cada árvore, por cima do tema e da mata |
| `tents`, `gear` | só na planta `comando`: quatro barracas, e objetos como `[modelo, x, z, giro]`, a partir do centro do acampamento |
| `rides` | veículos prontos na clareira da chegada, até dois pequenos e o jipe: `["quadri_areia", "moto", "jipe_militar"]`. Só faz sentido onde há estrada; sem isto, vale o do traçado, e os mapas curtos não têm nenhum |
| `convoy` | em que veículos os reforços chegam quando o alarme toca, na ordem; sem isto, os do tema, e `[]` os faz vir a pé |
| `posts` | rondas a mais, só desta fase |
| `treads` | só com `escavadeira`: os pontos por onde ela passou, da trilha até onde está escondida. As curvas são amaciadas, nenhum tronco nasce no caminho e ela fica no último ponto |
| `say` | troca textos do objetivo: `{"refem": {"task": "..."}}`; as chaves estão em `objetivos.gd` |
| `hostage`, `boss` | nome e corpo do refém; corpo e arma do chefe |

## Criar um tema

1. Crie `temas/<nome>/` com `tema.gd`, `mapa.gd` e `fases/`. O mais fácil é copiar `amazonia/`.
2. Em `tema.gd` só são obrigatórios `name`, `tagline`, `bases`, `trees`, `camp_trees` e `trail_tree`. O resto vem de `comum/padrao.gd`, onde cada chave está explicada.
3. No título, A e D passam a mostrar o tema novo, em vez das bases.

Cada item de `bases` tem `id`, `name`, `state` (sigla), `region` (nome do estado), `at`, `clima` e `mata` do pátio, `seed`, `captain` e `medic`.

O que o tema pode trocar: nome do jogo, capa, bandeira, cores da tela e do mapa, textos, nome e corpo da equipe, inimigos, chefe, refém, gente da base, árvores, chão, capim, mato, morros, montanhas no horizonte (`ridge`), bichos, climas e som de fundo (`mata` ou `vento`). No chão (`ground`), além de folhiço, musgo e lama, há `rock` (a rocha das rampas fortes) e `gravel` (o cascalho das estradas), todos texturas de `art/mata/`.

Para refazer a capa com uma foto da equipe em uma fase do próprio tema: `godot --path . res://tests/temas.tscn -- capa amazonia 3`. Salva em `art/capas/` a imagem do título e a do arsenal.

**Clima próprio.** Copie um de `comum/climas.gd` para a chave `climas` do tema e mude os valores; o começo daquele arquivo explica cada um. Além da luz, um clima define as nuvens (`clouds`, `cloud`, `belly`), a névoa rente ao chão (`mist`, `mist_high`), o clarão que põe as árvores em silhueta (`glare`) e a cor de filme (`shadows`, `lights`, `saturation`, `contrast`). Com `"falls": "chuva"`, mata, roupa e objetos ficam molhados, a trilha enche e os pingos estouram no chão. Para ver e medir: `godot --path . res://tests/clima.tscn -- nome 3`, que salva `shots/clima_nome_amazonia_3.jpg`.

**Mapa comprido.** Um traçado pode ser feito sobre outro: `"base": "ribeira"` copia tudo dele, e o arquivo só diz o que muda. É assim que `estrada.gd` acrescenta 1 km de estrada ao traçado original. As chaves novas: `area` (onde se anda: x, z, largura e comprimento, em metros), `roads` (estradas de terra, sem árvores e com sulcos de roda), `rides` e `parked` (veículos prontos, da equipe e do inimigo), `swell` (altura dos morros que a estrada cruza) e `rough` (multiplica os morros pequenos da mata em volta). Sem `area`, o mapa tem 140 por 220 m. Para conferir: `godot --headless --fixed-fps 60 --path . res://tests/veiculos.tscn -- comprido 2`, com o número de uma fase que use o traçado.

**Planta de acampamento.** Cada tipo de crime tem a sua, em `comum/acampamentos/`. As coordenadas são em metros, a partir do centro: x para leste, z para o sul; o último número é o giro.

| Planta | O que é |
|---|---|
| `garimpo_cava`, `garimpo_poco`, `garimpo_balsa` | barranco com dala; poços com sarilho e cantina; apoio em terra das dragas |
| `laboratorio`, `deposito`, `pista` | refino da droga; carga prensada e barcos; monomotor escondido |
| `cativeiro`, `cacadores` | gaiolas com bicho vivo; couro, tartaruga e armadilha |
| `serraria`, `carvoaria` | tora e prancha; fornos de barro acesos |
| `coleta`, `estrados`, `posto_radio` | biopirataria; acampamento da cheia; antena e guaritas |
| `comando` | tenda de comando, barracas e barricadas; a única que serve para `defesa` |

Chaves: `casa` (onde ficam dados e refém, em texto: entra no lugar de `{casa}`), `data`, `fire`, `objetos` (`[modelo, x, z, giro]`), `alvos` (três, para `maquinas` e `laboratorio`), `gaiolas` (`[modelo, x, z, giro, espécie, quantos]`), `lamps` (`[x, z, altura, alcance]`), `smoke` (fornos acesos), `ammo`, `depots`, `samples`, `crates`, `sandbags`, `palisades`, e os guardas como em `comando.gd`. O que é miúdo (toco, lenha, lixo, banco) o jogo espalha sozinho, diferente em cada fase. Deixe livres a entrada do sul (x perto de 0) e a do nordeste, por onde chegam os comboios. Para conferir no papel e desenhar todas: `python models/fontes/campo_inimigo/conferir.py plantas`. Para fotografar no jogo: `godot --path . res://tests/acampamentos.tscn -- 12`.

**Traçado ou acampamento próprio.** Crie `tracados/` ou `acampamentos/` dentro do tema, com as mesmas chaves dos comuns. O tema procura primeiro na pasta dele. `encosta.gd` é um exemplo de traçado bem diferente do original.

**Árvore, bicho, arma ou corpo novo.** Isso pede modelo 3D e passa por `models/fontes/`. Depois, a espécie entra em `comum/arvores.gd`, o bicho em `scripts/bicho.gd`, a arma em `scripts/arsenal.gd` e o corpo em `scripts/rig.gd`.

## O que ainda é fixo

O rio corta todo mapa em z = 10 e o jogo vai do sul ao norte. No mapa comprido, o trecho novo fica todo ao sul do traçado original, que não muda de lugar. Cada base pode ter a sua planta em `plantas.gd`, na pasta do tema (`PLANTAS`, com o `id` da base); sem ela, vale a de `comum/planta.gd`, onde cada chave está explicada. As três habilidades da equipe também não mudam. Um objetivo com regra nova precisa de código em `scripts/game.gd` e `World._goal`.
