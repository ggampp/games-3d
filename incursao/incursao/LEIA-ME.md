# Incursão

Protótipo em terceira pessoa para um jogador, feito no Godot 4.7. Para jogar, abra `Jogar.bat`. Para editar, importe `project.godot` no Godot.

| Tecla | Ação |
|---|---|
| W A S D / Shift / C | Mover / correr / agachar |
| M | Mapa do lugar da missão, com o jogo parado; M ou Esc fecha |
| N | Mostrar ou esconder o minimapa |
| F2 | Gramado cheio, leve ou desligado |
| B (na tela inicial ou na pausa) | Arsenal: escolher a arma principal e a secundária de cada personagem |
| Mouse esquerdo / direito | Atirar / mirar |
| 1 2 3 ou Tab | Trocar de personagem |
| Q | Habilidade: marcar (Batedora), morteiro (Líder), supressão (Pesado) |
| Passar por cima | Recolher a munição deixada por inimigos |
| E (segurar) | Interagir, reanimar, neutralizar por trás, embarcar no helicóptero |
| E perto de moto, quadriciclo ou jipe | Subir; em cima dele, descer |
| W S A D dirigindo | Acelerar, frear e dar ré, virar. O mouse olha em volta |
| Enter durante um voo | Pular a cena |
| F | Líder: mandar avançar até o ponto mirado ou atacar o inimigo mirado |
| G | Equipe segue ou espera |
| X ou roda do mouse | Trocar entre arma principal e secundária |
| R / Esc | Recarregar / pausar |
| F1 | Guia de comandos, na tela inicial, na pausa e durante o jogo; F1 ou Esc fecha |

A tela inicial e a pausa usam o mesmo menu (`scripts/pause_menu.gd`): uma lista com subtelas para trocar de base, salvar, carregar, nova campanha, opções e comandos. O guia de comandos está em `GUIDE` e `NOTES`, em duas folhas; mudou uma tecla em `controls.gd`, mude ali também. Setas ou W S escolhem, Enter ou clique entra, A D muda o valor, Esc volta. O que perde alguma coisa pergunta antes, com Cancelar já aceso.

- Salvar e carregar (`scripts/campaign.gd`): o jogo guarda sozinho cada missão cumprida em `progresso.cfg` e as armas em `arsenal.cfg`. Uma das três vagas (`campanha_1.cfg` a `campanha_3.cfg`) é uma cópia dos dois. Antes de carregar ou de começar outra campanha, a atual vai para `campanha_automatica.cfg`. Missão em andamento não é guardada
- Opções (`scripts/options.gd`): tela, resolução interna, limite de quadros, sombras, bordas, gramado, volumes (geral, música, vozes, mata) e mouse, em `opcoes.cfg`, fora da campanha. Para acrescentar uma, inclua a linha em `ROWS` e o efeito em `apply()`

## Onde mexer

- `scripts/operative.gd`: atributos, armas e habilidades da equipe (tabela `DATA`)
- `scripts/enemy.gd`: visão, dano e comportamento dos inimigos
- `temas/`: temas e fases, em arquivos de dados. O guia para criar outros está em [temas/LEIA-ME.md](temas/LEIA-ME.md)
- `scripts/themes.gd`: carrega o tema escolhido; `scripts/missions.gd`, as fases dele, a dificuldade e o progresso
- O mundo é montado em três camadas: `scripts/terrain.gd` (traçado, clima, chão, rio), `scripts/flora.gd` (árvores e mato) e `scripts/world.gd` (acampamento, objetivos, helicóptero, patrulhas e reforços)
- `models/`: armas e equipamento em `.glb`. O texto que gera cada peça está em `models/fontes/`; depois de editar, rode `models/fontes/gerar.sh nome` (usa o Sculta 0.5.0 via `npx`)
- `models/campo/`: os objetos dos acampamentos inimigos, feitos aqui em três passos, em `models/fontes/campo_inimigo/`. 1) a ficha visual (`fichas/*.webp`, imagens do Muse) mostra o objeto inteiro, as vistas e as peças separadas; 2) a ficha de modelagem (`<nome>.sculta`) monta peça por peça, em metros, e as peças que se repetem estão em `comum.sculta`; 3) `acabar.py`, no Blender 5.3 sem janela, põe textura no sentido do veio, corta onde o ladrilho acaba, calcula a sombra dos cantos, o limo, o barro e o gasto das quinas. `./gerar.sh nome` faz os passos 2 e 3; sem nome, faz todos. Todos usam um material só: o atlas de 44 fotos de `tex/` (`python atlas.py ../../campo`), mais `sujeira.webp`, que escorre por cima em outra escala. As caixas de colisão são as peças `solido*`, `caminho*` e `tiro*` da ficha e vão para `objetos.json`. Para ver: `godot --path . res://tests/objetos.tscn -- motobomba dala` (com `caixas` na frente, mostra a colisão). Como cada um quebra está em `scripts/campo.gd`
- `models/corpo_*.glb`: um corpo por personagem, já com roupa e equipamento. `batedora` (Lara), `lider` (Rafael) e `pesado` (Jorge) saíram das fichas em `../originais/personagens/equipe/`, pelo Meshy; os outros são aparências dos inimigos, sorteadas sem repetir (lista `FOES` em `scripts/rig.gd`)
- Porte dos inimigos comuns: `scripts/porte.gd` refaz os ossos e a malha do mesmo corpo com outras proporções (magro, baixo, forte, barrigudo e grande), medidas em pessoas geradas pelo GNM Body (Google, Apache-2.0). `CAST` diz quais portes cada aparência pode ter, e `World._porte` reveza. A área de tiro, a mira e os olhos acompanham a altura (`Rig.stature`). Equipe, chefes, elite, amigos e reféns ficam como são. Cada par leva uns 90 ms, no carregamento; quem chega depois da guarnição só usa os que já estão prontos
- Para acrescentar um inimigo: ponha o GLB em `../originais/personagens/inimigos/`, reduza com `models/fontes/inimigo/reduzir.gd`, junte com `models/fontes/personagens/empacotar.py`, dê esqueleto no Meshy (modelo Mixamo, com dedos) e passe em `models/fontes/personagens/preparar.py` com `--bracadeira`. Ele mostra as medidas para `HEIGHTS` e `FRONT`, em `scripts/rig.gd`; inclua o nome em `FOES` e confira com `res://tests/elenco.tscn`
- `models/corpo_inimigo.glb`: a partir de "Tactical Operator", de bitstyler (comunidade do Meshy, CC0), com os scripts de `models/fontes/inimigo/`. Os outros 11 inimigos também vieram da comunidade; a página de cada um não foi conferida, mas os termos do Meshy (seção 3.3, lidos em 2026-12-28) põem em CC0 todo modelo publicado lá
- Coletes, chapéu, lenço, mochila e as outras peças avulsas de roupa em `models/` eram dos corpos antigos e não são mais usadas pelo jogo
- `models/` do cenário, da comunidade do Meshy (CC0): `barraca` (army_tent, de dividebytube), `tenda` (Weathered Canvas Shelter, de oatsananjinda.065), `caixa` (Weathered wooden crate, de meishancui), `caixa_municao` (Army Crate, de Artisan), `sacos` (Barricade Sandbag 1, de inepsa), `moto_velha`, `moto_carga` e `utilitario` (baixados em dezembro de 2026), `fogueira` (Campfire Circle, de kevg411), `ponte` (Old Wooden Bridge, de admin), `ponte_corda` (Rope Bridge at Dusk, de jumpylion87), `mesa_radio` (Field Radio Set, de theanh75), `samambaia` (Big tropical jungle fern plant, de Kava), `tronco` (Mossy Hollow Log, de RaBBiT_Studios) e `pedra` (detailed wide rock, de rezasotodeh2025). As tendas, camas, caixas e a cadeira (dezembro de 2026) estão listadas em `models/fontes/cenario/acampamento.txt`. Em `models/fontes/cenario/`, `objeto.py` reduz e prepara cada um, `veiculos.py` separa rodas e hélices para girarem, `sons_veiculos.py` gera os motores no ElevenLabs, `pontes.py` acerta o tamanho das pontes e `folhagem.py` cuida da samambaia
- Equipamento das bases, da comunidade do Meshy, todos CC0 na página de cada um em 2026-12-28: `barraca_campanha` (Military Field Tent, de talebianreza103), `barraca_arco` (Tent, de Kezoran), `barraca_aberta` (Olive Weathered Canvas Shelter, de PixelLarch), `barraca_medica` (Canvas WW1 Medic Camp Tent), `torre_madeira` (Wooden Watchtower, de MKHORIZON), `torre_radar` (Military Radar Tower), `gerador` (Military Field Generator), `torre_luz` (Portable Military Light Tower), `casamata` (Low Poly Sandbag Bunker), `caminhao` (Weathered Military Cargo Truck, de Basil), `lavatorio` (Field Wash Station) e `fogueira_panela` (Camp fire with cooking pot). Originais em `../originais/bases/`; medidas em `models/fontes/cenario/bases.txt`, para `inimigo/reduzir.gd` e `cenario/objeto.py`
- Bandeiras dos estados: `art/texturas/bandeiras/<sigla>.webp`, a partir dos desenhos oficiais do Wikimedia Commons (domínio público)
- Veículos nossos: `helicoptero`, `moto`, `quadri`, `quadri_areia` e `jipe_militar`, feitos no Meshy a partir de imagens do Muse, e `escavadeira`, com imagem e modelo do Meshy. `models/fontes/veiculos/preparar.py` acerta tamanho e frente, separa rodas, volante e hélices, refaz as pás do rotor e pinta o quadriciclo de areia. Os originais ficam em `../originais/veiculos/nossos/`
- Armas do arsenal: fuzis AK-47, AKM, AK-74, AK-105, Galil AR, HK33, SIG SG 550, Type 81, FN FAL, G3, M14 e SKS; submetralhadoras MP5 e Uzi; pistolas Beretta 92FS, Colt M1911, Glock 17 e Tokarev TT-33. Os inimigos usam as mesmas armas, sorteadas a cada partida. Modeladas no Sculta a partir das fichas de identificação da Small Arms Survey (smallarmssurvey.org), em `models/fontes/`. Dados em `scripts/arsenal.gd`
- Armas da comunidade do Meshy: `carabina_furtiva` (Stealth Combat Rifle with Suppressor, de -X-ScornGames, CC0), `revolver` (Revolver Aesthetic, de Black_Ops_Research, CC0) e `fuzil_inimigo` (AR Style Rifle with Red Dot Sight; página do modelo não conferida; pelos termos do Meshy, também CC0). Em `scripts/rig.gd`, a tabela `WEAPONS` diz onde ficam cano, mãos e saída da cápsula
- `scripts/rig.gd`: medidas de cada corpo; em `TEXTURES`, tecidos e metais recortados das fichas (`art/texturas/`)
- `sons/`: gravações feitas no ElevenLabs, com variações numeradas (`fuzil_1.ogg`, `fuzil_2.ogg`); acrescente outro número e o jogo passa a sortear também. Volumes em `RECORDED`, no `scripts/sfx.gd`
- Motores (`moto_`, `quadri_`, `jipe_`: liga, lenta, acelera, desliga), `pneu`, `suspensao`, `poca` e `muda`: gerados no ElevenLabs e preparados por `models/fontes/veiculos/sons.py`, que faz os laços sem emenda e recorta as pancadas
- Passos: `sons/passo_<piso>_<n>.ogg` andando (terra, folha, tábua, piso duro) e `sons/corre_<piso>_<n>.ogg` correndo (terra e folha), um passo por arquivo, recortados por `models/fontes/passos/sons.py` das caminhadas geradas no ElevenLabs. `Rig` avisa quando um pé toca o chão, `floor_of()` diz o piso (em `world.gd` e `base.gd`) e `Sfx.foot` toca: mais forte correndo, quase nada agachado, mais pesado no Pesado e mais leve na Batedora. Inimigos também soam, até 28 m. Na água, continua o som da água
- Música: `scripts/trilha.gd` escolhe a faixa pelo momento (base, mata, combate, fuga) e cruza uma com a outra; vitória e derrota têm um fecho. Com o alarme dado, mas ninguém atirando, o combate toca mais baixo. Volumes em `LOOPS`
- Vozes: `scripts/falas.gd`. `Falas.team(quem, "recarga")` faz alguém da equipe falar, `Falas.mate` um companheiro, `Falas.anyone` qualquer um de pé, e `Falas.radio("vindo")` entra na fila do rádio. Só uma voz da equipe por vez; as de `URGENT` cortam a comum; `AGAIN` diz quanto a mesma fala espera para se repetir. Antes do combate, falam baixo
- `sons/voz_<quem>_<fala>_<n>.ogg` e `sons/musica_<nome>_1.ogg` saem de `models/fontes/vozes/sons.py`: ele tem o texto de cada fala e a voz do ElevenLabs de cada um, corta a gravação pelos silêncios, põe o chiado no rádio e acha onde emendar cada laço. `python sons.py conferir` ouve tudo com o Whisper e compara com o texto. Os originais ficam em `../originais/sons_vozes` e `sons_musica`
- Árvores: `temas/comum/arvores.gd` define as espécies e as fotos de folha e casca; a porcentagem de cada uma está no `tema.gd`. Gramado: `scripts/grass.gd`
- `art/armas/`: desenhos das armas na tela; rode `res://tests/icones.tscn` depois de mudar um modelo
- Cenário que quebra: `scripts/breakables.gd`. A tabela `KINDS` diz quanto cada coisa aguenta (um tiro de fuzil tira uns 30). O que está em `PIECES` é montado em pedaços: o modelo é cortado em segundo plano na carga (cacos, `"tabua"` para caixas ou `"fibra"` para troncos), e cada pedaço sabe com quem está ligado. O tiro trinca e solta só os da área atingida, a bala seguinte passa pelo buraco, o que ficou sem apoio até o chão cai, e quando sobra pouco o resto desaba. `STUFF` diz como cada material se comporta: quanto segura, quanto passa ao vizinho, peso, quique e formato da lasca. São três camadas: pedaço grande com física (Jolt, até `MAX_ROLLING` ao mesmo tempo), lasca, e poeira. Para um modelo novo quebrar assim, basta uma linha em `PIECES`. Árvore tomba e deixa o toco; a ponte não quebra, para a missão nunca ficar sem caminho
- `scripts/hud.gd`: interface; `scripts/controls.gd`: teclas, mouse e controle de videogame
- Controle de videogame: `PLAY`, `RANGE` e `MENU`, em `controls.gd`, dizem o que cada botão faz em jogo, no campo de tiro e nas telas. O botão vira a ação do teclado, e o resto do jogo não sabe a diferença. `Controls.pad` diz se o controle foi a última coisa usada, e `Controls.hint("E", "X")` escolhe a dica; texto novo que cite tecla precisa dela. Sobre um inimigo, a mira anda à metade
- Toque na tela: `scripts/toque.gd`, ligado por `Controls.touch` (celular e tablet). O direcional nasce onde o dedo pousa, à esquerda; à direita, arrastar olha, e o botão de tiro também leva a mira. `buttons()` diz quais botões há em cada situação. Nas telas, `MenuSkin.key` desenha cada dica de tecla como botão (`CAPS` e `PAIRS` dizem a ação de cada uma): dica nova já nasce tocável. Texto que cita tecla passa por `Controls.word`
- O padrão do celular é mais leve (`Options.HANDHELD`): resolução menor, 30 quadros, sombra baixa e mata curta. "Distância da mata" (`Options.reach`) encurta árvores, moitas e sombra e troca antes as malhas dos objetos pelas simples. Na placa integrada do PC, cai de 17 para 9 ms

## Visual

O jogo é só para PC, mas usa o renderizador `mobile` do Godot de propósito. Medido em 2026-12-28 na Intel UHD 770, em 1920 x 1080, com `res://tests/placa.tscn` (mediana de três rodadas, depois de aquecer), quadro inteiro na base e no acampamento:

| | Base | Acampamento |
|---|---|---|
| `mobile`, o do jogo | 18,6 ms, 53 FPS | 19,1 ms, 52 FPS |
| `mobile`, resolução interna de 77% | 14,3 ms, 69 FPS | 15,1 ms, 66 FPS |
| `forward_plus` sem nenhum efeito | 27,6 ms, 36 FPS | 26,8 ms, 37 FPS |
| com sombra de contato e névoa com volume, no mínimo | 35,7 ms, 28 FPS | 33,6 ms, 29 FPS |
| o mesmo, resolução interna de 59% | 21,1 ms, 47 FPS | 22,6 ms, 44 FPS |
| com luz indireta (SDFGI) | 49,6 ms, 20 FPS | 50,7 ms, 19 FPS |

Além do custo, a névoa com volume se soma à nossa, que está nos shaders da mata, e lava tendas, caixas e veículos: usá-la pediria refazer a luz dos nove climas. Só vale rever com placa de vídeo dedicada.

- `art/mata/`: fotos de chão, casca e folhas geradas no Muse; `models/fontes/mata/texturas.py` tira a emenda, cria o relevo (`*_n.png`) e recorta as folhas do fundo magenta
- Luz, céu, névoa e cor: `_light()` em `scripts/terrain.gd`, com os valores de `temas/comum/climas.gd`. Nuvens e montanhas do horizonte (chave `ridge` do tema): `shaders/ceu.gdshader`. A névoa da mata é a de `mata_nevoa`, em `shaders/ambiente.gdshaderinc`; a do Godot fica só para os objetos comuns. Na chuva, os shaders da mata são compilados com `CHUVA`. Fotos e tempo da placa por clima: `tests/clima.tscn`. Luz ambiente da mata: `shaders/ambiente.gdshaderinc`
- Terreno: `_rise()` em `scripts/terrain.gd` diz a altura de cada ponto (trilhas, acampamento e clareira ficam em zero) e `_bed()` cava o rio. `scripts/relief.gd` guarda a grade de 1 m que colisão, navegação, grama, pés e quedas consultam. Para pôr algo no chão, use `Relief.on(ponto)`, e `Ragdoll.ground(ponto)` se puder ser em cima de uma ponte
- Rio: `shaders/water.gdshader`. A profundidade vem de um mapa montado em `_bed_map()`, não da tela, e o reflexo é desenhado, para não pesar
- Capa da Amazônia: `art/capa_amazonia.webp`, criada com ImageGen a partir de `art/equipe.webp`; o tema a escolhe na chave `cover`. Emblema da equipe e ícone do jogo: `art/incursao.svg` e `art/incursao.ico`
- Visual das telas: `scripts/menu_skin.gd` desenha as chapas, a prancheta, os cartuchos e as folhas; `scripts/pause_menu.gd` diz o que vai em cada uma. As imagens de `art/menu/` foram geradas no ElevenLabs (originais e as outras duas propostas em `../originais/menu_propostas/`), menos `painel_liso.webp`, que sai de `models/fontes/menu/painel_liso.py`. São importadas com `mipmaps`, porque aparecem menores do que são. A logo é a chave `logo` do tema. Dentro do jogo ele desenha também as plaquetas (`slab`), as teclas (`key`, `keys`) e a prancheta em pé da ficha da missão (`sheet`). Todas as telas usam as mesmas letras. Fotos de cada uma, com o peso na placa: `--path . --resolution 1600x900 res://tests/telas.tscn -- base` (ou `missao`, `campo`), em `shots/tela_*.png`; em `base`, confere também se a ficha das 40 fases cabe
- Letras do menu: `fontes/incursao.ttf`, nossa, cortada por `models/fontes/menu/fonte.py` a partir da Staatliches, e `fontes/texto.ttf`, a Barlow Condensed. As duas são livres (OFL); as licenças ficam ao lado e vão nos créditos da versão
- Retratos da equipe: `art/retratos.webp`, gerados no Muse a partir das fichas
- Chão: `shaders/ground.gdshader`; casca: `bark.gdshader`; folhagem com foto: `foliage.gdshader`; sombra sob os pés: `contact.gdshader`
- Plantas, árvores da Amazônia e beira dos rios: [GUIA-MATA.md](GUIA-MATA.md) diz o que cada uma imita, onde mexer e como conferir
- Tipos de mata: `temas/comum/matas.gd` diz o que há em cada um (terra firme, várzea, igapó, tabocal, garimpo, cocais, galeria, escudo, praia): árvores grandes, sumaúmas, troncos finos, moitas, mudas, palmeirinhas, cipós, palha, capim, cor da terra e da água. A fase escolhe com `mata` e pode trocar a água com `water`. O que cada mata é de verdade está em `../referencia/floresta/`. Confira com `res://tests/mata.tscn -- 1 13` (com `partes`, quanto custa cada camada)
- Raízes (`scripts/raizes.gd`): o pé das árvores grandes é lido da própria malha, na carga. Onde a madeira passa de 0,42 m acima do chão há um muro só para quem anda a pé (camada `Game.L_ROOT`), e a malha de navegação dá a volta; na raiz baixa se passa por cima, e o pé pisa nela. Bala, visão e veículos continuam só com o tronco. Quem se abriga atrás da árvore encosta na raiz, e não no tronco (`Raizes.apart` e `tight`). Medido nas mesmas árvores: antes o corpo entrava onde a raiz tem até 1,33 m de altura. Confira com `--headless --fixed-fps 60 --path . res://tests/raizes.tscn -- 1` (com `antigo`, sem os muros, para comparar; com janela e `foto`, fotografa)
- Plantas montadas em código, em `scripts/flora.gd`: linheira (`_pole_crown`), sumaúma com raiz em tábua (`_giant_crown`, `_buttresses`), açaí, babaçu, moita (`_shrub`), muda (`_sapling`) e cipó (`_liana`). Mato colado na câmera se desfaz, para não tapar a vista (`perto`, em `foliage.gdshader`)
- Água: branca, preta, clara ou de garimpo (`AGUAS`, em `matas.gd`)
- Árvores: `scripts/forest.gd` desenha em três níveis. Até `NEAR` (17 m), o modelo com galhos; até `FAR` (46 m), uma versão leve; daí em diante, uma imagem escolhida entre 8 lados. O que está fora da visão só faz sombra
- Para mudar ou acrescentar uma árvore: ponha o GLB em `../originais/arvores/`, inclua a linha em `models/fontes/arvores/gerar.sh` e rode-o (cria malhas e texturas), acrescente a espécie em `temas/comum/arvores.gd` e a parte dela no `tema.gd`, e gere a imagem de longe com `res://models/fontes/arvores/imagens.tscn`. Confira com `res://tests/arvores.tscn`
- A chave `trees` do tema é a porcentagem de cada espécie.; a da mata e a da fase (`mix`) multiplicam por cima
- Chão: folhiço e musgo, terra batida nos rastros, rocha onde a rampa passa de uns 40%. A máscara que `_ground()` monta diz ao shader onde fica cada coisa (R rastro, G meio do rastro, A rocha), e o capim não nasce na rocha. Manchas de 200 m (`n0`) impedem que o chão se repita visto do alto
- Mapa comprido (`temas/comum/tracados/estrada.gd`): 200 por 1.060 m, com 1 km de estrada de terra entre morros de até 12 m (`_swell()`), rochedos nas encostas (`_boulders()`) e a clareira da chegada 800 m ao sul do rastro. Cabe no mesmo orçamento porque tudo é local: as árvores ficam em blocos de 24 m (`Forest._cells`) e só as de perto são conferidas a cada quadro, o mato troca de malha em volta de quem olha (`Flora._lod_at`), e relevo e máscara são calculados em várias linhas ao mesmo tempo. Carga: 5,4 s, contra 1,5 s do mapa original
- **Para criar ou corrigir um movimento, comece por [GUIA-MOVIMENTOS.md](GUIA-MOVIMENTOS.md)**: como o corpo funciona, como tirar movimento de um vídeo, cuidados, testes e limites
- Corpo de quem anda (`scripts/corpo/`, `dados/cmu.json`): perto da câmera, a passada vem de captura de movimento (CMU). `soldier.gd` continua dono da posição e da velocidade; `_capture()` conta a `Passada` o que ele está fazendo, `busca.gd` acha o quadro do banco que combina, `apoio.gd` prende os pés no chão, `corpo.gd` leva a pose às medidas de cada um dos 19 corpos e `rig.gd` monta o esqueleto. Longe ou atrás da câmera, volta o andar calculado, que aceita ser atualizado poucas vezes. `levantar.gd` levanta do chão, na posição em que o corpo caiu. `Passada.on = false` desliga tudo. `dados/fuzil.json` (postura das duas mãos no fuzil, Rokoko) é opcional: sem ele a arma vai em uma mão. Custo por soldado perto: 0,4 ms por passo, contra 0,2 do andar calculado
- Quem está parado (`scripts/corpo/parado.gd`): respira, troca o peso de perna, ajeita os pés e às vezes mexe os ombros, olha para um lado ou endireita as costas. Cada soldado tem ritmo e sorteio próprios. A captura de repouso tem só 1,3 s: repetida, girava o tronco de todos juntos, 14° de ponta a ponta; dela ficou a postura média. Vale para quem está de pé, ajoelhado ou sentado; mirando, só a respiração
- Arma pendurada: na base, a equipe e a guarnição ficam com a arma longa na bandoleira e as mãos livres (`_at_ease()` em `soldier.gd`; `sling`, `hang()` e `_sling` em `rig.gd`; o lugar dela é `Carry.stowed`). Quando a missão é chamada, cada um a pega de volta; ao descer do helicóptero, solta. No campo de tiro a arma fica na mão
- Trilha dos veículos (`scripts/road.gd`, `shaders/trilha.gdshader`): a linha do traçado é arredondada e serpenteia (`wind`), e ganha dois sulcos na bitola do jipe, buracos a cada 2 a 7 m, um atoleiro a cada 75 a 130 m e, a cada 16 a 42 m, algo que a corta de lado a lado: valeta de enxurrada, calombo ou raízes (`lay`, `root_meshes`), com água conforme o clima (`flood`). O relevo tem um ponto por metro e não guarda isso: a trilha tem malha própria, e `dent` é somado ao chão em tudo que o toca (`Ragdoll.ground`). O leito ainda ondula e pende para os lados a cada dez ou vinte metros, já no relevo (`Terrain._heave`). Debaixo dela o chão comum sai, para não ser desenhado duas vezes. O capim usa uma máscara de 25 cm (`mask`), e `Flora._verge` põe o mato que toma as beiras e as mudas no meio do caminho
- Terrain3D (addon de terreno, medido em 2026-12-27 com `res://tests/terreno3d.tscn`, em 1 km² só de chão): com o shader dele, 15 a 23 ms na UHD 770, contra 5 a 8 ms do nosso; com o shader leve dele, 9 a 12 ms; com a malha dele e a nossa pintura, o mesmo que o nosso. Não entrou no jogo. O teste só mede o Terrain3D com o addon em `addons/terrain_3d`
- Vento e passos: `shaders/vento.gdshaderinc` e `scripts/vento.gd`. O vento é um desenho de manchas que caminha pelo campo; onde passa a clara, a folha deita, e cada uma balança no próprio ritmo. A força vem da chave `wind` do clima. Gente, bicho, veículo e explosão carimbam um mapa de 45 m em volta da câmera (para onde, quanto e quando), e a folha volta sozinha, como mola. O rotor do helicóptero sopra o mato em volta. Material de mato rasteiro novo: `verde()` em `scripts/flora.gd`. O capim cresce em matas que dividem altura e lado, em `grass.gdshader`
- Panos ao vento: a roupa dos varais, as redes camufladas e a lona dos barracos dos acampamentos (`scripts/panos.gd`). Cada pano é uma malha de pontos com molas, calculada na placa por `shaders/pano_molas.glsl`, com o mesmo vento do capim; gente, arma e rotor o empurram, e quando o objeto quebra ele se solta e cai sobre o que houver embaixo. O modelo do acampamento não muda: o código tira dele só os triângulos de tecido (ladrilhos do atlas). Farda nos acampamentos do tráfico, roupa de trabalho nos outros, sorteada pela fase. Além de 42 m o pano para como estava (18 m nos barracos, que são muitos). A lona do barraco dá um tranco quando leva tiro; as caixas de colisão dele são as de sempre, então a parede barra gente, bala e visão, e a frente fica aberta. No celular, em OpenGL e sem janela, fica o tecido fixo do modelo. Na UHD 770, em 1600 x 900, custa de 1,1 a 1,5 ms com as redes e o varal na vista, e até 2 ms no meio do acampamento com mais barracos (fase 10). Tecidos em `art/panos/`, feitos no Muse
- Marcas de tiro: 14 desenhos, um por material (`scripts/marcas.gd`, `shaders/marca.gdshader`, `art/marcas/`, feitos no Muse), com profundidade, brasa e faísca no metal e terra espirrada no chão. A bala é levada da caixa de colisão à malha de verdade (`Breakables._touch`): se passa por um vão, não deixa marca, e em cano fino a marca encolhe. Nos objetos de acampamento, o ladrilho do atlas naquele ponto diz o material; nos outros, `Marcas.DE`. No celular o furo é só pintado
- Reflexo nas poças da trilha de veículos (`scripts/espelho.gd`): uma segunda câmera, espelhada, fotografa só o pedaço que as poças mostram, um quadro sim, outro não, sem sombra nem capim. Desliga sem poça à vista e em Opções > Vídeo; no celular vem desligado. Nenhuma planta nasce na água. Na UHD 770, em 1600 x 900: 0,6 ms com o jipe andando, e até 2 ms com a fase cheia de inimigos; 220 marcas em um muro a 1,5 m custam 1,8 ms
- Mata fechada: fora das estradas dos mapas compridos, só há um rastro que some e volta (`_mask_at()`). `THICKET_R` é o raio do cinturão de mato alto do acampamento, que barra a visão dos dois lados (`Game.thicket()`)
- `LOD_AT` em `scripts/flora.gd`: distância em que as moitas trocam para a malha simples. Menor é mais leve

## Animais

85 bichos de 20 espécies vivem no mapa e reagem a gente: aves levantam voo quando alguém chega perto, da equipe ou inimigo, então um bando no ar entrega movimento. Depois de um tiro a mata se cala por alguns segundos.

- `scripts/fauna.gd`: onde os bichos podem pousar e andar. Quantos são e onde vivem está na chave `fauna` do tema. Queixada, macaco-aranha, veado-mateiro e onça-pintada (dezembro de 2026) usam a voz de outro bicho em outro tom (`voice`)
- `scripts/bicho.gd`: comportamento e voz de cada espécie (tabela `SPECIES`: `fear` é a distância do susto, `call` o intervalo entre as chamadas)
- `shaders/bicho.gdshader`: anda, galopa, salta, cava e bate asas, sem esqueleto. As partes vêm marcadas na cor dos vértices
- Modelos: imagens feitas no Muse a partir das fichas em `../originais/fauna/`, modelos no Meshy. `models/fontes/fauna/bichos.py` os prepara (tamanho, frente, patas, cauda, asas)
- Sons: `models/fontes/fauna/sons.py` gera no ElevenLabs (chave em `ELEVENLABS_API_KEY`); `mata_1` e `rio_1` são os fundos contínuos
- Conferir: `res://tests/bichos.tscn` (poses de todos) e `res://tests/fauna.tscn` (cada um no mapa)

## Pular, passar por cima e escalar

**Espaço.** O gesto depende da altura do que está à frente (`scripts/travessia.gd`):

| Altura | Gesto | Exemplos |
|---|---|---|
| nada à frente, ou até 0,62 m | pula | toras finas na beira da trilha |
| até 1,20 m | uma mão no topo, fuzil na outra | sacos de areia, caixas, troncos, baús |
| até 2,15 m | escala, com o fuzil nas costas | paliçadas dos acampamentos |
| mais alto, mais grosso que 1,12 m, sem espaço do outro lado | não passa | rochas, pilhas de caixas, árvores |

- Perto de algo que dá para passar, a tela mostra **Espaço** e o que vai acontecer. Pedido cedo demais, ele espera o ponto certo; parado, anda até lá.
- Só vale para colisão de caixa. Quem tem forma irregular (estante, beliche, suprimentos) leva a marca `frouxo` e fica de fora: a mão ficaria no ar. Para liberar um equipamento novo de topo reto, ponha-o em `World.FLAT_TOP`.
- Quem conduz o corpo durante o gesto é `Travessia`; a cápsula não colide com o obstáculo. O desenho do gesto está em `corpo/passar.gd`, com as medidas tiradas na POC para muro fino; o que passa de 24 cm de espessura alonga a travessia (`THIN`).
- Os companheiros passam no mesmo lugar, atrás do jogador (`Operative._follow_over`). Eles e os inimigos também cortam caminho por cima quando a volta é grande (`Soldier._shortcut`), só perto da câmera.
- Passar com as mãos interrompe a recarga. Na água e na base não se pula. O pouso faz barulho.
- Paliçadas: até quatro por acampamento, nos lugares de `World.WALLS` que estiverem livres de barraca, ronda, objetivo e estrada. Quebram tronco a tronco (corte `estacas` em `breakables.gd`).
- A pista de treino fica à esquerda no campo de tiro: tora, sacos, caixa e paliçada.

`res://tests/obstaculos.tscn -- mao|muro|pulo|nao [batedora|pesado]` mede mão no topo, corpo que atravessa e tranco; com janela e `foto`, fotografa quadro a quadro.

## Abrigo

Quem protege é a física: a bala para no obstáculo, que vai se quebrando (`scripts/abrigo.gd`).

- **Jogador** (`Operative._tuck`). Encostado em algo durante o tiroteio, ou agachado atrás dele, ele se encolhe sozinho. Mirar ou atirar o ergue por cima do que é baixo, ou o leva um passo para o lado do que é alto; soltar o devolve. Sair andando ou correr desfaz. C levanta de propósito. O painel da equipe mostra **Abrigado**.
- **Inimigos** (`Enemy._covered`). Procuram a até 13 m algo que tape o tiro de quem ameaça, um por lugar: caixa, sacos, tronco, pedra, paliçada ou árvore. Correm até lá, encolhem-se, saem para uma rajada e voltam. Se alguém dá a volta, se o abrigo se quebra ou se de trás dele não se vê ninguém em duas saídas, procuram outro. Quem persegue avança de abrigo em abrigo.
- **Companheiros** (`Operative._fight_covered`). O mesmo, a até 8 m do jogador ou de onde mandaram ficar.
- **Soldados do posto amigo.** Continuam nas barricadas, e agora se abaixam entre as rajadas.
- Cada busca custa alguns raios; só uma acontece por passo de física, para não pesar com muita gente.

| Tempo à vista do adversário | Antes | Agora |
|---|---|---|
| Inimigos no acampamento | 82% | 36% |
| Inimigos na mata | 100% | 30% |
| Companheiros | 100% | 35 a 49% |

Os inimigos atiram quase o mesmo que antes (9,2 tiros por segundo em seis, eram 10,4). De 300 tiros contra o jogador, acertam 185 em campo aberto e 3 atrás dos sacos de areia; atrás de uma árvore, 18 em vez de 225.

### O quanto os inimigos são espertos

Cada dificuldade tem a sua linha em `Tatica.NIVEIS` (`scripts/tatica.gd`). Abrigo e espiada são de todos; o resto cresce com o nível.

| | Fácil | Normal | Difícil | Veterano |
|---|---|---|---|---|
| Atiram juntos no mesmo alvo | 2 | 3 | 4 | 5 |
| Segundos atirando onde viram alguém pela última vez | 0 | 2,5 | 4,5 | 7 |
| Dão a volta ao mesmo tempo | 0 | 1 | 1 | 2, um por lado |
| Segundos entre uma volta e outra | | 26 | 15 | 9 |
| Espiadas até trocar de abrigo | não troca | não troca | 4 | 2 |
| Cinco balas perto seguram por | 3 s | 0,9 s | 0,3 s | 0,2 s |
| Dano por minuto, seis inimigos e o jogador parado | 750 a 820 | 1.270 a 1.940 | 2.170 a 2.370 | 2.200 a 3.580 |

- Antes dos níveis, o Normal dava 1.460 de dano por minuto.
- **A vez de atirar:** quem espera fica encolhido; quem está exposto passa na frente. Enquanto alguém dá a volta, um a mais pode atirar.
- **A volta** só sai com pelo menos três lutando, e usa a última posição que o grupo conhece, não a verdadeira. Quando alguém da equipe vê, avisa por que lado.
- `--headless --fixed-fps 60 --path . res://tests/tatica.tscn -- 0|1|2|3 [semente]` refaz a tabela; com `antes`, o comportamento sem níveis, e com `rastro`, guarda os caminhos em `shots/tatica_<nível>.json`.

`res://tests/abrigo.tscn -- tropa|mata|equipe|jogador|atras [semente]` refaz essas contas; com janela e `foto`, fotografa as posturas.

## Campo de tiro

No título ou na pausa, a tecla T abre o campo de tiro, com munição à vontade.

- F troca o objeto da mesa de testes (18 opções, de garrafa a jipe) e G a distância: 10, 25, 50, 75 ou 90 m
- T passa para a próxima arma (Shift + T volta), B abre o arsenal e 1, 2, 3 trocam o personagem. O que você escolhe aqui não muda as armas da missão
- Enter repõe tudo e zera o placar
- O placar mostra dano, distância, resistência que falta, precisão da arma, pontos e agrupamento no papel, e quantos tiros cada arma levou para quebrar cada coisa
- Código em `scripts/shooting_range.gd`; a lista `OBJECTS` define os objetos
- Os 12 objetos novos são modelados por `models/fontes/campo/modelos.py`, com texturas geradas no Muse (`models/fontes/campo/tex/`)

## Versão para amigos

O número da versão é `config/version`, em `project.godot`, e aparece no canto da tela inicial. Para montar o ZIP de Windows, no Git Bash:

    versao/montar.sh [--demo] <pasta de saída> [pasta dos modelos de exportação]

- Precisa dos modelos de exportação do Godot 4.7 (`Godot_v4.7-stable_export_templates.tpz`, 1,28 GB, no GitHub do Godot). Só `version.txt` e os `windows_*_x86_64*.exe` são usados. O segundo argumento é uma pasta com `Godot/export_templates/4.7.stable` dentro
- Sai um `Incursao.exe` só, com tudo dentro (514 MB; o ZIP tem 396 MB), mais `versao/LEIA-ME.txt` e `CREDITOS.txt`, escrito por `versao/creditos.gd` com as licenças do Godot
- Testes, fotos, `models/fontes/` e `dados/fuzil.json` ficam de fora (`export_presets.cfg`), e `montar.sh` para se o arquivo da Rokoko entrar no programa. Arquivo lido sem `load()`, como os `.json`, precisa estar em `include_filter`
- A montagem leva de um a vários minutos, conforme o disco. Se for cortada no meio, sobra um `Incursao.tmp`
- Com `--demo` na frente, sai a demonstração: o preset "Demo" tem a marca `demo`, e `Themes.demo` deixa só a Base Harpia (`Themes.DEMO`) e as 7 fases dela, que abrem pela ordem, sem pedir experiência (uma base só não junta o bastante). As fases das outras bases nem entram no programa. Fase nova de outra base tem de ir para `exclude_filter` do preset; `montar.sh` para se faltar. O progresso fica na mesma pasta da versão completa e vale nas duas
- Mac: `versao/montar.sh --mac <saída> [modelos]` monta a demonstração (Intel e Apple em um aplicativo só) a partir de uma cópia do projeto em `<saída>/mac-projeto`, ajustada por `versao/para_mac.py`, e confere o pacote com `conferir_mac.py`. O Metal aceita 16 filtros por efeito: `filter_linear_mipmap_anisotropic` é o de número 17, e com ele o chão e os corpos somem, por isso a cópia usa o filtro comum. A assinatura é só local; sem a conta paga da Apple, quem baixa precisa liberar o programa nos Ajustes. Nome de arquivo dentro do pacote não pode ter acento: o Mac grava o "ã" de outro jeito, a assinatura deixa de conferir e ele diz que o programa está **danificado** (aconteceu na 0.2.2). Por isso a cópia se chama `Incursao`, com o progresso na mesma pasta de antes, e `conferir_mac.py` reprova acento. `.github/workflows/incursao-mac-aviso.yml` repete a prova com um projeto mínimo, exportado no Windows e aberto com a marca de download em macOS 15 e 26
- `.github/workflows/incursao-mac.yml` abre o jogo e o aplicativo nos Macs do GitHub e guarda fotos por 7 dias (à mão, ou no ramo `feat/incursao-mac`). Em 2026-12-28, no chip da Apple tudo passou; no Intel, a máquina virtual não tem Vulkan e o Godot fecha antes de carregar o jogo, então Mac com Intel continua sem teste
- Android (celular e tablet): `versao/montar.sh --android <saída> [modelos]` monta o jogo inteiro em um APK (390 MB), a partir de uma cópia em `<saída>/android-projeto` ajustada por `versao/para_celular.py`: texturas no formato do celular e com até 1024 pontos, filtros que as placas aceitam, a capa como tela de abertura e as variantes de chuva dos shaders já escritas. Precisa do SDK do Android, do Java 17 ou mais novo (os dois caminhos ficam em `editor_settings-4.7.tres`, na pasta dos modelos) e de `android_release.apk`. A montagem abre uma janela do Godot de propósito: sem placa de vídeo ele não deixa os shaders prontos, e a primeira abertura no aparelho leva minutos. Sai assinado com a chave de teste da máquina, que serve para instalar à mão; para a loja, `CHAVE`, `CHAVE_NOME` e `CHAVE_SENHA`, nunca no Git, e um pacote AAB, que ainda não foi feito
- `--android-teste` leva também o código do emulador e abre direto em `tests/toque`: o resultado sai em `adb logcat -s godot`
- iPhone e iPad: só um Mac monta. `.github/workflows/incursao-ios.yml` (à mão, ou no ramo `feat/incursao-ios`) compila para aparelho e para o simulador, abre nos dois e roda o teste de toque. Instalar em um aparelho pede uma conta de desenvolvedor da Apple, que ainda não há: com ela, troque `app_store_team_id` no preset "iOS"
- Ícones e tela de abertura do celular: `python versao/celular/icones.py`, a partir da logo e da capa
- Página de download com usuário e senha: `versao/site/`. `publicar.sh <zip>` monta a página, envia para a VPS, confere o arquivo e só então troca a versão no ar; `--previa` monta sem enviar. Endereço e servidor ficam em `versao/site/local.env`, e o acesso em `versao/site/acesso.local.txt`, os dois fora do Git
- APK do celular na VPS: `versao/site/publicar_celular.sh <Incursao-x.y.z.apk>` põe o jogo inteiro em `/celular/`, com a senha do dono (a do painel), sem mexer na página dos amigos. Recusa o APK de teste
- Quem testa (`scripts/contato.gd`, telas em `contato_tela.gd`, servidor em `versao/site/servidor/app.py`): a página gera um código de instalação, o jogo o pede na primeira vez, e com ele envia a máquina, as partidas e as mensagens; sem ele, nada é enviado. Tudo aparece em `/painel`, com a senha do dono, onde também se responde e se apaga um jogador. Só existe com `dados/servidor.json`, que `montar.sh --demo` escreve e apaga; sem o arquivo, o jogo fica como sempre. O que muda no que é enviado tem de mudar também nos avisos: `contato_tela.gd`, `pagina/index.html` e `versao/LEIA-ME.txt`
- Os cadastros ficam só no servidor, em `dados/registro.db`, com cópia diária das últimas sete em `dados/copias`. Testes: `python versao/site/servidor/teste.py` e `res://tests/contato.tscn`, que abre o servidor de verdade
- Para testar como um PC novo, sem tocar no próprio progresso, abra o programa com a variável `APPDATA` apontando para uma pasta vazia. O programa final ignora `--script`; para o robô jogar com o conteúdo dele, use o Godot com `--main-pack Incursao.exe`

## Testes

Com o executável de console do Godot, nesta pasta. Acrescente `--audio-driver Dummy` antes de `--path` para rodar sem som:

- Regras: `--headless --fixed-fps 60 --path . res://tests/playtest.tscn`
- Robô joga a missão: o mesmo comando com `-- bot 1` no fim (o número muda a partida)
- Teclado e mouse: `--path . res://tests/input.tscn`
- Quedas e movimentação, quadro a quadro: `--path . res://tests/quedas.tscn` e `--path . res://tests/andar.tscn` (a queda está em `scripts/ragdoll.gd`)
- Corpo novo no jogo: `--headless --fixed-fps 60 --path . res://tests/passada.tscn` faz o jogador andar, correr, mirar, atirar, agachar, cair e ser reanimado, e mede deslize dos pés e trancos (com `-- antigo`, o andar calculado, para comparar; com `-- custo`, quanto pesa). `res://tests/tropa.tscn` mede companheiros e inimigos andando sozinhos e em combate
- Braços e mãos nas armas, de quatro lados: `--path . res://tests/maos.tscn` (com `-- lider perto`, só as mãos do Líder; em `scripts/rig.gd`, `FRONT` afasta o pulso do colete e `ELBOWS` abre os cotovelos)
- Recarga de cada arma, quadro a quadro: `--path . res://tests/recarga.tscn` (com `-- fuzil glock`, só essas; o gesto está em `scripts/reload.gd`)
- Troca de armas, quadro a quadro: `--path . res://tests/saque.tscn -- lider batedora pesado` (com `parado`, sem mirar; com `posturas`, a outra arma no corpo correndo, agachado e caído). O gesto, a bandoleira e o coldre estão em `scripts/carry.gd`
- Regras em três partes, para rodar ao mesmo tempo: `res://tests/playtest.tscn -- corpos`, `-- jogo` e `-- quebra` (sem nada, todas). O robô joga qualquer missão com `-- bot 1 missao=3 nivel=2`
- Base e mapa: `--path . res://tests/base.tscn`. Missões: `--path . res://tests/missoes.tscn -- 2` (fotos, caminhos, objetivo e FPS da segunda)
- Mata: `--path . res://tests/mata.tscn -- 1 13` fotografa seis lugares de cada fase e mede a placa (com `partes`, o que cada camada custa)
- Bases: `--headless --fixed-fps 60 --path . res://tests/bases.tscn` monta as nove, muda de estado e parte para uma fase de outro; com janela, salva `shots/bases.jpg`
- Temas: `--headless --path . res://tests/temas.tscn` confere os arquivos de todos os temas e fases; com janela, fotografa o tema
- Retrato: `--headless --path . res://tests/retrato.tscn -- pasta` grava em texto tudo que cada mundo monta. Grave antes e depois de mexer na estrutura e compare as pastas: iguais, nada mudou no jogo
- Motos, quadriciclos e voos: `--headless --fixed-fps 60 --path . res://tests/veiculos.tscn -- guiar`, `-- voo`, `-- pular`, `-- resgate`, `-- patio`, `-- descanso` (a volta à base, os passos) e `-- assentos` (ninguém sentado dentro do banco nem atravessado por coluna) testam as regras. Com janela, `-- montar` mostra o gesto de subir e descer quadro a quadro; `-- fotos` mostra todos de perto; `-- cabine`, os bancos do helicóptero; `-- embarque 0`, entrar e sair pela porta quadro a quadro; `-- corda 4`, a chegada e a descida por corda na missão 4; `-- viagem 3`, da base ao mapa; `-- volta`, a equipe descendo na base; `-- cena 2`, os voos da missão 2; `-- estrada 3`, a direção na missão 3 e o tempo por quadro
- Embarque vindo de doze direções: `-- cerco`, no mesmo teste
- Reforços dirigindo: `-- comboio 1`, no mesmo teste; com janela, salva `shots/comboio_<tema>_1.jpg`
- Jipe: `-- jipe`, no mesmo teste, leva a equipe inteira até a ponte; `-- montar jipe_militar` mostra o gesto
- Mapa da missão: `--path . res://tests/mapa.tscn -- 3`
- Mapa comprido: `--headless --fixed-fps 60 --path . res://tests/veiculos.tscn -- comprido 2` confere a estrada (livre de árvores, rampa, comprimento) e leva o jipe por ela inteira. Com janela, mede o quadro na viagem e salva `shots/comprido_<tema>_2.jpg` e `_relevo.jpg`; com `relevo` no fim, só as fotos do relevo
- Carta da região: `--path . res://tests/regiao.tscn` confere as fases que a têm e fotografa a escolha da missão e o fim do voo (`shots/regiao_*.jpg`)
- Acampamentos inimigos: `python models/fontes/campo_inimigo/conferir.py plantas` acusa no papel o que se sobrepõe ou tapa caminho, e desenha as 13 plantas; `--path . res://tests/acampamentos.tscn -- 12` fotografa o da fase 12 (`shots/acamp_12.jpg`)
- Rio navegável: `--headless --fixed-fps 60 --path . res://tests/barco.tscn -- 45 ida` (o companheiro leva a lancha ao trapiche), `-- 46 fuga` (a fuga inteira, até o helicóptero), `-- 45 bordo` (lugares, tiro, queda e reanimação, descer e subir) e `-- 46 malha` (os trapiches); `-- 45 pedras` (rochedo da margem solto no ar); com janela, `corre`, `foto`, `abre`, `mede`, `peso` e `mira` (o que se vê da metralhadora)
- Companheiros: `--headless --fixed-fps 60 --path . res://tests/seguir.tscn -- 3` tira os três de vários pontos do acampamento, com ondas chegando; com `ordens`, confere avançar, segurar, a troca de personagem e quem fica preso. `--path . res://tests/caido.tscn` fotografa um deles caído (`shots/caido_*.jpg`)
- Música e vozes: `--headless --fixed-fps 60 --path . res://tests/som.tscn` confere a faixa de cada momento, se toda fala existe e é pedida em algum lugar do jogo, e se ninguém fala por cima de ninguém
- Mata alagada e climas novos: `--path . res://tests/alagada.tscn -- 15` confere rastro seco, caminhos e quem se molha, e fotografa a fase (com `dia`, sob o sol)
- Controle de videogame: `--path . res://tests/controle.tscn` simula botões e analógicos nos menus, na base e em missão, e fotografa as telas (também com `--headless`)
- Toque na tela: `--path . --resolution 1950x900 res://tests/toque.tscn` simula os dedos nas telas, na base, em missão, no barco, no veículo e no campo de tiro, e fotografa (também com `--headless`); `--resolution 1280x960` é o formato do iPad. Com `-- mede 45`, quanto a fase pesa no padrão do celular e no do computador
- Munição caída: `--path . res://tests/municao.tscn` fotografa os sinais na mata, na mira e no mapa (`shots/municao_*.jpg`); com `--headless` e `-- regras`, confere quanto cabe
- Caçada: `--headless --fixed-fps 60 --path . res://tests/cacada.tscn -- 3` (com `estrada`, a perseguição de motor nas fases de estrada; com `calada`, a saída em silêncio) confere de onde eles surgem, quantos são e quando param
- Posto amigo: `--headless --fixed-fps 60 --path . res://tests/posto.tscn -- 7` confere os soldados, o socorro e a queda do posto; com janela, salva `shots/posto.jpg`
- Trilha e peso do carro: `--headless --fixed-fps 60 --path . res://tests/veiculos.tscn -- trilha 2` confere buracos, curvas, rodas no chão, balanço, marcas, mudas e se alguém está atravessado pelo jipe
- Malha de navegação: aguenta 65 mil vértices. No mapa comprido, tronco fino a mais de 7 m da estrada fica fora dela (`off_nav`, em `Flora._trees`); `perfil` diz quantos há
- Tempo de montagem de cada etapa do mapa: `--headless --path . res://tests/perfil.tscn -- 2` (com `tracado=estrada`, qualquer fase no mapa comprido)
- Pesquisador amarrado e solto: `--path . res://tests/refem.tscn`
- FPS com todos os inimigos de uma missão: `--path . res://tests/fps.tscn -- cheia normal 3` (sem `normal`, no Veterano; `partes` mostra o que pesa)
- Ver qualquer GLB do disco: `--path . res://tests/olhar.tscn -- lado=900 arquivo.glb` (com `dentro`, vê uma tenda por dentro)
- Rio a pé: `--path . res://tests/rio.tscn` atravessa andando, fotografa, luta dentro d'água e mede o quadro. A água segura o passo, impede de correr e agachar, faz barulho e molha a roupa (`_water` em `scripts/soldier.gd`). A IA prefere a ponte quando está perto: `river.travel_cost`, em `World._split_river`
- Arsenal: `--path . res://tests/arsenal.tscn` mostra cada personagem e testa os cliques. O avatar em 3D está em `scripts/stage.gd`; o fundo é `art/arsenal_fundo.webp`, tirado com `res://tests/fundo.tscn`
- Tiro de joelho no chão: `--path . res://tests/joelho.tscn -- lider russo` (com `maos`, as mãos na pistola de perto)
- Personagens na sombra e ao sol: `--path . res://tests/luz.tscn` (com `-- variantes`, compara tons). A luz do corpo está em `shaders/corpo.gdshader`: `tone` escurece ou clareia, `wash` tira cor
- Seis pessoas paradas: ninguém em compasso com outro, ninguém se repete, pés presos: `--headless --fixed-fps 60 --path . res://tests/parado.tscn`
- Arma pendurada na base, de quatro lados, andando, e o gesto quadro a quadro: `--path . res://tests/avontade.tscn -- foto` (com `lider`, só um)
- Tela inicial, guia e pausa com teclas e cliques reais, vagas, opções e nova campanha, sem tocar no progresso de quem joga: `--path . res://tests/pausa.tscn` (com `-- telas` ou `-- campanha`, só uma parte)
- Quanto pesa cada efeito da placa, nos dois renderizadores: `--path . --rendering-method forward_plus res://tests/placa.tscn -- nome foto`
- Campo de tiro: fotos com `--path . res://tests/campo.tscn`; troca de fase com teclas reais e FPS com `--path . res://tests/troca.tscn`
- Vento e mato que se afasta: `--path . res://tests/vento.tscn` confere as regras (também com `--headless`) e salva `shots/vento_mato.jpg`, `vento_onda.jpg` e `vento_rotor.jpg`
- Cenário quebrando, quadro a quadro: `--path . res://tests/quebra.tscn` (com `-- arvore caixa`, só essas coisas)
- Correr, frear, erguer a arma, rajada e guarda, quadro a quadro: `--path . res://tests/tiro.tscn` (com `-- russo pesado`, só esses). Em `scripts/rig.gd`, `stride()` e `duty_at()` definem a passada, `shot()` e `_spring()` o coice, e `_tuck` a arma no peito durante a corrida
- Postura: `--headless --fixed-fps 60 --path . res://tests/postura.tscn` mede a inclinação do tronco parado, andando, correndo e mirando; com janela, fotografa de lado em `shots/postura_<quem>.png`. Correndo, o tronco vai uns 20° à frente, em arco, e a cabeça continua reta (`RUN_LEAN`, em `scripts/rig.gd`); a captura sozinha deixava 6°
- Portes: `--headless --fixed-fps 60 --path . res://tests/portes.tscn` compara cada porte com o modelo original em sete situações (altura, área de tiro, pés, mãos na arma, queda); com janela, salva `shots/porte_<quem>.png` (com `-- russo veterano`, só esses)
- Poses de tiro e passada, quadro a quadro: `--path . res://tests/poses.tscn`
- Todos os personagens, parados, mirando, correndo e agachados: `--path . res://tests/elenco.tscn` (com `-- russo lider`, só esses)
- Personagens de perto: `--path . res://tests/armas.tscn`
- Objetos do cenário de perto: `--path . res://tests/cenario.tscn`
- Custo de cada parte do cenário, na mesma cena: `--path . res://tests/custo.tscn`
- FPS com inimigos em pé, caindo, deitados, em tiroteio e com o cenário quebrando: `--path . res://tests/fps.tscn` (com `-- limite`, a 60 quadros como no jogo)
- Fotos e desempenho: `--path . res://tests/shots.tscn` (com `-- 3_ponte 6c_mesa`, só essas vistas)
- Panos: `--path . res://tests/panos.tscn -- 37 conferir` (com janela) mede nos três ventos se algum pano estica, para de se mexer ou entra em gente, pau ou chão; `foto`, `medir`, `quebra` e `troca` no lugar de `conferir`, e depois `varal`, `rede_camuflada` ou `barraco_lona` para ficar só com um. Com `--headless`, confere que fica o tecido fixo
- Marcas de tiro: `--path . res://tests/marcas.tscn -- conferir` (com janela); `foto`, `medir`, e `fase 9`, que dá um tiro em cada tipo de objeto da fase e monta `shots/marcas_fase_9.png`
- Poças: `--path . res://tests/pocas.tscn -- conferir` (com janela), com o número de outra fase se quiser; `foto`, `medir` e `medir gente`

## Base e missões

O jogo se passa inteiro na Amazônia: nove bases, uma por estado, e 50 fases. Cada fase parte da base do seu estado (chave `base`), e cada base tem hora, mata, capitão e nome próprios (`bases`, em `temas/amazonia/tema.gd`). No mapa, A e D trocam de missão, Q e E trocam de estado, e um clique em qualquer alfinete também. Escolher uma missão de outro estado leva a equipe para a base de lá, e o helicóptero já liga. No título e na pausa da base, A e D trocam de base. A escolha e o tempo de cada fase ficam guardados.

Os lugares das bases e das fases 16 a 40 foram conferidos em dezembro de 2026 contra as camadas de terras indígenas e de unidades de conservação do INPE (TerraBrasilis), com folga de uns 6 km. O teste `temas` cobra ao menos 54 pontos entre dois alfinetes.

O jogo começa na base (`scripts/base.gd`). Cada uma tem a sua planta, em `temas/amazonia/plantas.gd`: forma, tamanho, cerca (estacas, paliçada, arame ou cestos de terra), barracas, torres, veículos e rondas; a da Harpia, que vale para quem não tem a sua, está em `temas/comum/planta.gd`, com cada chave explicada. No mastro, a bandeira do estado fica logo abaixo da do Brasil. Depois de mexer em uma planta, rode `res://tests/plantas.tscn -- <id>`: confere se nada está em cima de nada e se se chega a tudo a pé, e fotografa de cima e do chão; com `gente`, a equipe embarca e volta. Na mesa do mapa ou no helicóptero, E abre o mapa da região (`scripts/chart.gd`, com rios e fronteiras em longitude e latitude aproximadas). A bancada abre o arsenal e o portão leva ao campo de tiro. Há alojamento, enfermaria, refeitório, depósito e oficina, em que se entra. A bandeira (4,5 por 3,15 m, mastro de 12 m) é desenhada por `models/fontes/cenario/bandeira.py` nas proporções da Lei 5.700; o pano e o vento estão em `shaders/bandeira.gdshader`. `res://tests/base.tscn -- bandeira` a fotografa de perto.

Cada fase é um arquivo em `temas/<tema>/fases/`: lugar, traçado, semente do terreno, clima, objetivo, inimigos, barracas e objetos do acampamento. Para criar outra, copie um e mude os valores ([guia](temas/LEIA-ME.md)). Tempo e dificuldade de cada uma ficam em `user://progresso.cfg`.

| Base | Nº | Fase | Perigo | Depois de | Extração | Mata | Quando | Objetivo |
|---|---|---|---|---|---|---|---|---|
| Base Harpia, AM | 1 | Eco no Rio Negro | 1 | — | perto | igapo | amanhecer com neblina | Copiar os dados do posto |
|  | 3 | Noite no Javari | 3 | 6 | perto | terra firme | noite de lua | Libertar o pesquisador e levá-lo até a extração |
|  | 4 | Tempestade no Madeira | 4 | 3 | longe | varzea | tarde de chuva | Neutralizar o chefe da madeireira |
|  | 6 | Laboratório no Juruá | 2 | 1 | perto | tabocal | madrugada com neblina | Recuperar três lotes de amostras roubadas |
|  | 10 | O Caderno de Maués | 3 | 3 | longe | garimpo | manhã, rio amarelo | Copiar o livro da cantina e tirar Elias de lá |
|  | 11 | Arroto no Madeira | 2 | 6 | perto | varzea | tarde de chuva | Queimar o diesel que alimenta as dragas |
|  | 15 | O Estrado | 2 | 6 | longe | varzea alagada | inverno, mata alagada | Copiar o caderno do estrado |
|  | 45 | O Flutuante | 2 | 1 | perto, ida de barco | igapo | meio da manhã | Chegar de lancha e soltar os animais |
| Base Arara, PA | 2 | Garimpo em Chamas | 2 | 1 | perto | garimpo | meio-dia, sol forte | Destruir os três depósitos de combustível |
|  | 7 | Cerco no Trombetas | 3 | 2 | perto | escudo | fim de tarde, chuva | Socorrer o posto e resistir a três ataques |
|  | 9 | Pista Fantasma | 4 | 12 | longe | escudo | fim de tarde | Queimar o combustível dos aviões e copiar o plano de voo |
|  | 12 | O Barranco | 3 | 2 | perto | garimpo | meio-dia, sol a pino | Parar as motobombas e neutralizar o dono do barranco |
|  | 43 | O Atravessador | 3 | 2 | perto | escudo | fim de tarde | Soltar os animais e neutralizar o atravessador |
|  | 46 | A Volta do Rio | 3 | 2 | fuga de barco | garimpo | fim de tarde | Parar o garimpo e fugir de lancha |
| Base Envira, AC | 13 | O Canal Seco | 2 | 16 | perto | tabocal | verão, dia de friagem | Marcar os fardos no igarapé seco |
|  | 16 | O Tabocal | 1 | 22 | perto | tabocal | tempo de chuva | Copiar o caderno de quem tira a madeira |
|  | 17 | A Praia do Purus | 3 | 13 | perto | praia | verão, noite de lua | Soltar os animais e tirar Nilo da praia |
|  | 18 | O Ramal | 3 | 13 | longe | terra firme | fim de tarde, com fumaça | Neutralizar o chefe do ramal |
|  | 41 | A Cozinha | 2 | 13 | perto | terra firme | tarde de chuva | Destruir os três pontos de refino da droga |
|  | 50 | O Regatão | 3 | 13 | ida e volta de barco | varzea | manhã de chuva | Pegar o caderno do regatão e voltar pelo rio |
| Base Mutum, RO | 14 | Verão no Jamari | 2 | 19 | longe | praia | verão, rio no osso | Queimar o diesel deixado na areia |
|  | 19 | O Machado no Osso | 1 | 25 | perto | escudo | verão, fumaça de queimada | Recuperar três lotes de amostras roubadas |
|  | 20 | O Furo | 3 | 14 | longe | varzea alagada | inverno, noite de temporal | Copiar o caderno do estrado |
|  | 21 | O Ramal do Mutum | 4 | 20 | longe | galeria | tarde de chuva | Neutralizar o chefe da serraria clandestina |
|  | 42 | Debaixo da Rede | 4 | 20 | longe | galeria | noite sem lua | Copiar a lista de compradores e destruir o laboratório |
|  | 47 | Contracorrente | 3 | 14 | ida e volta de barco | varzea | começo da tarde | Resgatar o barqueiro e voltar pelo rio |
| Base Jacamim, RR | 5 | Rota do Contrabando | 2 | 22 | perto | galeria | manhã de sol | Marcar três cargas para apreensão |
|  | 22 | Igapó do Anauá | 1 | 1 | perto | igapo | manhã de névoa | Copiar o caderno do igapó |
|  | 23 | Mata de Galeria | 2 | 22 | perto | galeria | verão, sol forte | Queimar o diesel escondido na galeria |
|  | 24 | Noite no Caroebe | 3 | 23 | longe | terra firme | noite fechada | Tirar Dora do acampamento |
| Base Anhuma, MT | 8 | Operação Harpia | 4 | 4, 40 | longe | terra firme | noite de tempestade | Copiar os dados, queimar o combustível e neutralizar o chefe |
|  | 25 | Praia do Teles Pires | 1 | 1 | perto | praia | verão, sol forte | Marcar três fardos na praia |
|  | 26 | Cerco no Aripuanã | 3 | 27 | perto | escudo | tarde de chuva | Socorrer o posto e resistir a três ataques |
|  | 27 | O Córrego | 2 | 25 | perto | terra firme | madrugada de friagem | Recuperar três lotes de amostras roubadas |
| Base Ararajuba, AP | 28 | Igarapé do Jari | 1 | 1 | perto | escudo | manhã de névoa | Copiar o caderno da balsa |
|  | 29 | Barranco do Araguari | 3 | 31 | longe | escudo | tempo de chuva | Queimar o diesel do barranco |
|  | 30 | Cheia da Foz | 4 | 29 | longe | varzea alagada | inverno, noite de temporal | Tirar Caetano do estrado |
|  | 31 | A Moita | 2 | 28 | perto | escudo | fim de tarde | Recuperar três lotes de amostras roubadas |
|  | 48 | A Lancha Preta | 4 | 29 | fuga de barco | varzea | noite de lua | Queimar o laboratório e fugir na lancha deles |
| Base Babaçu, MA | 32 | O Babaçu | 1 | 28 | perto | cocais | manhã de sol | Soltar os animais presos no palmeiral |
|  | 33 | O Pindaré | 2 | 32 | perto | cocais | primeira chuva, rio baixo | Queimar o diesel deixado na margem |
|  | 34 | O Ramal dos Cocais | 3 | 35 | perto | cocais | fim de tarde | Neutralizar o chefe do ramal |
|  | 35 | Noite nos Cocais | 2 | 33 | longe | cocais | noite de lua | Copiar o caderno das cargas |
| Base Curió, TO | 36 | Igarapé do Bico | 2 | 38 | longe | varzea alagada | inverno, noite de temporal | Copiar o caderno do estrado |
|  | 37 | Praia do Tocantins | 3 | 36 | perto | praia | verão, sol forte | Marcar três fardos na praia |
|  | 38 | A Galeria | 1 | 25 | perto | galeria | madrugada com neblina | Soltar os animais dos caçadores |
|  | 39 | O Ramal do Bico | 4 | 37 | longe | galeria | noite de lua | Tirar Luzia do acampamento |
|  | 40 | Debaixo da Palha | 3 | 27 | perto | garimpo | fim de tarde | Achar e destruir a escavadeira |
|  | 49 | A Boca do Furo | 2 | 38 | perto, ida de barco | praia | amanhecer | Passar a barreira do rio e acabar com a caçada |
|  | 44 | O Ronco | 2 | 25 | perto | garimpo | manhã de friagem | Destruir as três motobombas do garimpo |

O número é o do arquivo, e o que os testes pedem. "Extração longe" é a que obriga a fugir da base inimiga (chave `escape`): do outro lado do rio, a uns 130 m, ou na beira da estrada, a uns 520 m.

**Acampamentos inimigos** (`temas/comum/acampamentos/`). São 14 plantas, uma por tipo de crime: garimpo, droga, tráfico de animais, madeira, carvão e biopirataria. A fase escolhe com `acampamento`, e o jogo espalha as miudezas pelo chão com a semente dela (`World._clutter`), então duas fases com a mesma planta não ficam iguais. Três objetivos nasceram com elas: `animais` (abrir as gaiolas: `World._fill_cages`, `open_cage` e `Bicho.lock`/`release`; ave voa, os outros correm até a mata), `maquinas` e `laboratorio` (três coisas a queimar: `World._target`). As motobombas roncam até queimar, e onde há gaiola ela pode ser aberta em qualquer missão. O [guia dos temas](temas/LEIA-ME.md) explica cada chave.

**Posto amigo** (`goal` `defesa`, fases 7 e 26). Um posto pequeno pede socorro: cinco ou seis soldados (`scripts/ally.gd`, chave `friends`) guardam as barricadas, com a bandeira hasteada, e de longe só se ouvem os tiros. A luta de verdade começa quando a equipe chega perto (`Game.post_awake`). Eles atiram, mudam para a barricada mais ameaçada, caem feridos e podem ser levantados com E em até 80 s; o socorrista faz isso sozinho. Se todos morrem, o posto cai e a missão acaba. O inimigo ataca quem estiver mais perto, soldado ou equipe (`Enemy._quarry`, `Game.targets`). As barricadas e os lugares estão em `more_bags`, `posts` e `flag` do acampamento.

**Experiência** (`Missions.RANKS`). A campanha começa com uma fase só aberta. Todas aparecem no mapa, mas para entrar é preciso ter cumprido a que vem antes (chave `after`) e juntado experiência: perigo 1 não pede nada, 2 pede 200, 3 pede 1.000 e 4 pede 3.000. Cada fase cumprida vale o perigo dela vezes 100, com 0,7 no Fácil, 1,3 no Difícil e 1,6 no Veterano; repetir só rende a diferença de uma dificuldade maior. Nada disso é guardado à parte: sai dos tempos de `user://progresso.cfg`, e o que já foi cumprido continua aberto. `Missions.free = true` abre tudo, para testes. O teste `temas` joga a campanha no papel nas quatro dificuldades e acusa se alguma fase ficar inalcançável.

**Mata alagada** (chave `flood`, fases 15, 20, 30 e 36). `Relief.WATER` sobe até a beira do rastro e `Terrain._rise` afunda a mata em volta: rastro, acampamento e clareiras ficam secos, e as partes altas viram ilhas (`_drowned`). `Terrain._flood` põe água só nos blocos de 20 m que precisam. Quem entra anda mais devagar, espirra e molha a roupa; de propósito ela não passa do joelho, para ainda se poder agachar. A IA prefere o rastro.

**Fumaça e friagem** (`temas/comum/climas.gd`). Na fumaça (18 e 19) a vista encurta para os dois lados e cai cinza; na friagem (13 e 27) venta, a luz esfria e os bichos quase se calam (`calm`).

**Contêineres de diesel** (chave `tanks`, fases 11, 14, 29 e 33). No lugar dos tambores, dois de mil litros por depósito, feitos em código (`Terrain._tote`).

**Rio navegável e barcos** (chave `barco`, fases 45 a 50). Seis fases com 900 m de rio largo ao sul do mapa: em `ida` a equipe sai de um flutuante e sobe até o trapiche dos bandidos; em `fuga` ela foge de lancha depois do objetivo e pega o helicóptero na clareira do outro porto; `ida_volta` junta as duas. O que faz cada arquivo:

- `scripts/rio.gd`: o curso (`rio` em `temas/comum/tracados/rio.gd` e `rio_encosta.gd`), o leito, a margem, os portos, a onda e a rota de quem pilota sozinho, já desviada de tronco, barco parado e barreira
- `scripts/rio_mundo.gd`: trapiche, flutuante, barreira, patrulha, perseguição de lancha e o lugar dos cascos na água
- `scripts/boat.gd`: `HULLS` tem as medidas de cada barco. Cada lugar tem um papel: `piloto`, `arma` (a metralhadora do barco, que esquenta) e `tiro` (de pé ou ajoelhado, com a própria arma). O jogador assume qualquer um com 1, 2 e 3, e o companheiro segue no leme. Quem cai fica a bordo e pode ser reanimado. Casco a zero: o barco da equipe perde força, mas não afunda; o deles explode
- `scripts/wake.gd`, `shaders/asas.gdshader` e `shaders/rastro.gdshader`: a água que o casco levanta e a esteira
- `shaders/rochedo.gdshader`: a pedra da encosta com a luz e a névoa da mata. Do meio do rio se vê longe, e objeto com material comum parece solto no ar
- `tests/marujo.gd`: o que os robôs de teste fazem a bordo

Os barcos vêm da POC `games-3d/rio-amazonas`: `python models/fontes/barcos/traz.py <POC>/public/arte models/rio` os traz de novo (junta as peças paradas, vira a proa e separa as texturas). Trapiche, flutuante, barreira, linha de boias e tronqueira são fichas de `models/fontes/campo_inimigo/`.

**Carta da região** (`scripts/region_map.gd`). Entre o mapa do estado e o da missão, uns 16 km em volta com relevo e rios reais: abre com C na escolha da missão e recebe o helicóptero no fim do voo. Todas as fases têm a sua. Serve de ambientação: os rios e morros dela não são os da fase. Para uma fase nova:

1. Baixe para uma pasta o quadrado de 1 grau em `https://s3.amazonaws.com/elevation-tiles-prod/skadi/<N00>/<N00W068>.hgt.gz` (o nome é o canto sudoeste); perto da borda são dois ou quatro, e o programa diz qual falta
2. `python versao/rios.py <pasta> <id>` busca os rios e os nomes no OpenStreetMap
3. `python versao/regiao.py <pasta dos .hgt.gz> <lon> <lat> temas/amazonia/regioes/<id>.webp 16 0.4 <pasta>/<id>.json` desenha a carta e escreve a linha `region` para colar na fase: textos, lugar de 0 a 1 e ângulo

Só entram nomes de rio e de cidade. Povoados, sítios e chácaras ficam de fora de propósito: são casas de gente de verdade, e as fases são inventadas. Onde ninguém mapeou nome, a carta fica sem nenhum. Carta de fase que não é da Base Harpia também vai para `exclude_filter` dos presets da demonstração.

**Companheiros** (`Operative._companion`). A ordem de avançar (F) termina quando quem comanda se afasta 14 m dali ou quando se troca de personagem; G chama de volta quem está em uma posição. Quem fica 6 s parado, longe e fora da vista, reaparece atrás da equipe (`_catch_up`). O mapa de caminhos perde os pedaços sem saída, como o de dentro das barracas fechadas (`World._drop_islands`): quem encostava na lona ficava preso. Caído, o companheiro tem facho vermelho, sinal na tela a qualquer distância (`Hud._fallen`) e cruz nos mapas.

**Munição dos inimigos** (`World.drop_ammo`). Cada um deixa um carregador com anel no chão, facho de luz, sinal na tela com a distância até 40 m (`Hud._ammo`, os seis mais próximos) e marca nos mapas. O sinal enfraquece na mira e quando não há onde guardar mais.

**Caçada** (`Game._hunt`). Dado o alarme, não param de chegar inimigos até a equipe entrar na clareira de extração; quem cumpre o objetivo em silêncio tem 20 s até darem pela falta. O ritmo está em `Missions.PACE`, por perigo da fase, e cresce com a dificuldade. Com a missão cumprida, vêm em ondas inteiras de 4, 5, 6 e assim por diante (`Game.ESCAPE_FIRST`), em qualquer dificuldade; com 16 perseguidores vivos (`ESCAPE_CROWD`), a próxima espera a equipe abrir espaço. Eles surgem a uns 50 m, por trás ou de lado, nunca à vista (`World.hunt_spots`, `unseen`); cada onda se divide em grupos de até três, por lados diferentes, e cada um vem com o seu desvio (`Enemy._flank`); na estrada, vêm de motor e às vezes também pela frente (`World.chase`). `World.tidy` recolhe corpos velhos, perseguidores perdidos e veículos largados, e quem chega usa só armas e corpos já abertos (`_brought`, `World._warm`), porque abrir um modelo no meio da luta para o jogo por até 230 ms.

 Objetivos com regra própria: `scripts/hostage.gd` (refém), `scripts/machine.gd` (escavadeira: a marca da esteira leva até ela, tira-se a palha e a carga no motor dá 8 segundos para sair de perto; também se destrói com o morteiro do Líder, em duas chamadas, ou a tiros, com uns cinco carregadores de fuzil), `World.CARGOES` (cargas), `Game._defend`, `World.send_wave` e `scripts/ally.gd` (defesa); `goal` com mais de um item é cumprido em ordem.

**Dificuldade** (`Missions.LEVELS`): Fácil, Normal, Difícil e Veterano mudam quantos inimigos há, quanto machucam, quanto enxergam e quantos vêm no alarme. Escolhe-se no mapa, com W e S ou clicando.

## Mapa da missão

`scripts/field_map.gd` desenha o lugar a partir do terreno de verdade (`Relief`): relevo com curvas de nível a cada metro, rio, árvores, rastros e ponte (`shaders/mapa.gdshader`). O minimapa gira com a câmera; a tecla M abre a carta inteira. Só mostra o que a equipe sabe: antes de achar o acampamento, uma área provável; inimigos, só os marcados pela Batedora ou em combate por perto. Funciona em qualquer tema ou fase nova, sem arquivo a mais.

## Transporte

**Helicóptero** (`scripts/heli.gd`). Escolhida a missão, o motor liga na base e a equipe corre para a porta, em fila; com os três a bordo, decola, visto de fora (`World._leave`), e cruza o mapa da Amazônia até a missão (`main.fly_map`, `Hud._trip`, `TRIP_SECS`). Lá ele não tem onde pousar: paira a `World.HOVER` metros, solta duas cordas, a equipe desce, corre para longe do rotor e ajoelha até ele ir embora (`World.insertion`). Enter pula cada parte.

Na volta, 25 s depois que alguém entra na clareira de extração, ele pousa, todos embarcam e ele decola (`Game._board`). Quem está caído ou longe demais fica para trás depois de 14 s com o jogador a bordo; o pesquisador, nunca. A tela de resultado dura `END_SECS` (5 s, em `scripts/main.gd`) e leva direto à base, onde a equipe desce pela porta (`Base.come_home`). Lá ninguém se agacha: dois saem andando, um para o tronco da fogueira e o outro para a mesa do refeitório (sorteado a cada volta, `Base._rests`), e se sentam; o Líder desce por último e o comando volta para ele. Ao assumir um deles com 1, 2 ou 3, ele se levanta; quando se escolhe a missão, os dois levantam e correm para o helicóptero. Nos testes, a chegada só acontece com `main.air` ligado.

Os gestos estão em `scripts/heli_steps.gd`. Entrar e sair são passos calculados (`Gait`): o peso vai para o pé de apoio, o calcanhar sobe antes de o pé sair, e na descida a ponta toca primeiro. A escada da porta tem dois degraus de 41 cm, altura em que o joelho da frente dobra perto de 120° ([Smutnick e Bohannon](https://csp.org.uk/node/2809)); em voo ela se recolhe. As medidas do modelo (piso, bancos, porta, degraus, cordas) são as constantes do começo de `heli_steps.gd` e `heli.gd`. Os vídeos de treino usados: entrar e sair ([3-126 de Infantaria](https://www.dvidshub.net/video/1008701/3-126-conducts-cold-load-training)) e corda ([Guarda Nacional de Maryland](https://dvidshub.net/video/398416/fast-rope-training)). Perto do rotor girando, anda-se curvado (`Rig.stoop`).

**Motos, quadriciclos e jipe** (`scripts/vehicle.gd`). Veículo pronto só existe nas fases com estrada, em que se desce a 1 km do alvo: na clareira da chegada, um grupo de apoio deixou um quadriciclo, uma moto e o jipe, que leva a equipe inteira (e o pesquisador) em um veículo só, e o inimigo tem duas motos na saída do acampamento; os lugares estão em `World.PARKED`. Nas fases próximas não há nenhum parado. Quem o jogador controla sempre dirige. Um companheiro vai na garupa e outro pega o segundo veículo, que segue o rastro do primeiro. Velocidade, aceleração, bancos, pedais e manoplas de cada modelo estão em `SPEC`; a postura de quem senta, em `Rig._sit`. Subir e descer segue o vídeo de referência (pé no pedal, corpo à frente, perna por trás do banco): os instantes estão em `Vehicle.step`.

- Suspensão (`Vehicle._springs`): a colisão segue o relevo largo, e a carroceria anda em molas por cima dela: afunda, empina ao arrancar, mergulha ao frear e joga nas curvas. Cada roda acompanha o chão sozinha, até o fim do curso, que bate com som e sacode a câmera. Buraco segura a velocidade: na trilha o jipe faz uns 32 km/h
- No chão (`Vehicle._touch`): marca de pneu (`scripts/tire_marks.gd`, uns 130 m por roda), poeira no seco e barro espirrado na poça. Mudas deitam para a frente, mato baixo dobra e volta a meio caminho, e o jipe parte tronco fino (`Breakables.run_over`)
- No jipe, quem leva mochila grande (`Rig.PACK` acima de 0,15) vai atrás de pé, seguro na barra: sentado, a mochila atravessaria o encosto e o estepe. Se ele está na frente, o encosto daquele banco some (`_seat_backs` corta o modelo em três). O fuzil de quem dirige vai entre os bancos
- Lataria (`shaders/lataria.gdshader`, `Vehicle._paint`): o relevo de frestas e rebites sai da própria pintura, a tinta gasta nas quinas, a poeira pousa em cima e o barro sobe das rodas conforme o carro anda (`_grime`); o rio lava. Um brilho de raspão faz as vezes do reflexo
- Derrapagem (`Vehicle._slide`): na curva a inércia leva o carro para fora, mais na lama; arrancar forte faz a roda patinar, e frear, arrastar. Onde o pneu desliza a marca vira um rasgo, e saem torrões das rodas de trás (`_throw`)
- Luzes (`Vehicle._lights`): faróis e lanternas no escuro e na chuva, com facho quando há névoa (`shaders/facho.gdshader`), e luz de freio. Só o veículo do jogador ilumina de verdade; nos outros é brilho, que não pesa
- Poças (`Terrain.stir`, `shaders/trilha.gdshader`): cada roda ou bota abre a água, faz onda e levanta barro, e em uns 4 segundos tudo se acalma. São até 24 passagens ao mesmo tempo
- Avaliados nos vídeos de referência e deixados de fora por não caberem nos 16,6 ms da UHD 770: borrão de movimento, reflexo plano e oclusão de ambiente em tela
- Reforços chegam dirigindo (`World.ride_in`, `Vehicle._arrive`): com o alarme, ou da segunda onda em diante na defesa do posto, o comboio vem pelo rastro ou pela estrada, de um ponto que a equipe não vê, para ao avistá-la e todos descem. Atirar neles os faz parar antes, e quem não coube vem a pé. Depois a equipe pode tomar os veículos. Quais vêm: chave `convoy` do tema ou da fase
- O motor atrai inimigos até uns 30 m, e quem dirige não atira: para lutar, desçam
- Fora do rastro o mato segura; bater forte machuca; atropelar derruba
- Passam pela ponte de madeira, mas não pela água funda nem pela ponte de corda
- À noite, só o veículo do jogador acende o farol, por causa do desempenho
