# A mata e a beira do rio

O que dá ao jogo a cara da Amazônia, de onde veio e como mexer. Os tipos de mata (terra firme, várzea, igapó...) continuam em `temas/comum/matas.gd`; aqui está o que todos eles usam.

## De onde veio

Vídeo de referência: [Descubra uma região amazônica nunca antes explorada](https://www.youtube.com/watch?v=VTYfgHobmJY), do canal Juruá Aventuras: dez horas de canoa pelo rio Moa e pelo igarapé Cabo Vítor, na Serra do Divisor, Acre. Junto com ele, a caminhada da mesma expedição, no vídeo que já servia de base ao dossiê da floresta. Os quadros servem só para olhar: nada deles está no jogo.

| O que se vê no vídeo | Quando | No jogo |
|---|---|---|
| Barranco de barro em camadas, com a mata colada na beira | 1:12, 13:57, 19:42 | `Rio.bed` (barranco) e a textura `barranco` nas rampas |
| Raízes penduradas onde a terra caiu | 15:42, 19:42 | `Folhagem.raizes` |
| Parede de folhas até a água, samambaia no pé | 5:07, 20:57 | `Beira.planta` |
| Galhos e cortinas de cipó por cima da canoa | 8:57, 10:17, 18:37 | árvore `inga` e `Folhagem.cortina` |
| Balseiro: a madeira que a cheia amontoa | 14:42 a 17:47 | `balseiro.glb`, `Rio._drift` |
| Árvore tombada de uma margem à outra | 13:17, 18:07, 18:52 | `tombada.glb`, `Beira.pinguelas` e `Beira.tomba` |
| Tronco alto, claro e reto, com manchas de líquen | 14:57, 22:37 | árvore `angelim`, casca `casca_liquen` |
| Mata-pau: raízes que abraçam outra árvore | 20:17 | `matapau.glb`, `Flora._mata_pau` |
| Arbusto de folha grande na altura do peito | 28:12, 24:57 | `Folhagem.arbusto` e `arvoreta` |
| Palmeira de leque, folha seca caída | 28:32 | `Folhagem.leques`, `palha_no_chao` |
| Helicônia vermelha e amarela | 27:17 | `Folhagem.heliconia` |
| Chão de folha cinza-marrom, não laranja | 28:32, 28:47 | textura `folhico_b` |

## Onde mexer

- `scripts/folhagem.gd` faz as plantas em código. Todas usam a mesma folha de texturas, `art/mata/viva.png`, e por isso o mesmo material: planta nova quase não pesa.
- `scripts/beira.gd` enche as margens, no riozinho que se atravessa a pé e no rio navegável. Trilha, ponte, corda, portos e clareiras ficam livres (`_livre`). Em praia e garimpo a margem tem menos mato (`mais`).
- `scripts/flora.gd` planta o resto: árvores, sub-bosque (a lista `sets`), trepadeira e bromélia nos troncos, cipós.
- `temas/comum/arvores.gd` tem as espécies. As novas são `angelim`, `macaranduba`, `inga` e `paxiuba`; `viva` diz que a folha vem da folha única. A parte de cada uma está em `trees`, no `tema.gd`.
- Mudou uma copa ou uma espécie? Refaça a imagem de longe: `--path . res://models/fontes/arvores/imagens.tscn -- angelim inga`, e importe de novo.

## Como as peças foram feitas

1. As folhas, cascas e fichas foram geradas no Muse, em fundo magenta. Pedidos e originais em `../originais/mata/`, fora do Git.
2. `models/fontes/mata/viva.py` recorta e junta as folhas; `texturas.py` tira a emenda das superfícies e cria o relevo.
3. Mata-pau, balseiro e árvore tombada saíram do Meshy a partir das fichas (20 créditos cada), e `models/fontes/mata/modelos.py` os põe no tamanho do jogo.

O `.import` de `viva.png` precisa de compressão e mipmaps: com o ajuste padrão do Godot ela ocupa 16 MB na placa em vez de uns 6, e cintila de longe.

## Conferir

- `--path . res://tests/folhagem.tscn`: a vitrine, com uma estaca de 1,75 m ao lado de cada planta
- `--path . res://tests/barco.tscn -- 47 margem`: a margem vista do barco, em seis pontos, mais um balseiro e uma árvore tombada
- `--path . res://tests/barco.tscn -- 47 camadas`: quanto pesa cada camada no meio do rio
- `--path . res://tests/mata.tscn -- 6 1`: seis lugares do rastro, com o tempo da placa

Na UHD 770, em 1600 x 900: a pé, 20,1 ms em média na fase 6, antes e depois. De barco, na fase 47, de 17,5 para 18,2 ms. Cada grupo de planta custa perto de meio milissegundo; o que mais ajudou foi encurtar o alcance do mato miúdo.
