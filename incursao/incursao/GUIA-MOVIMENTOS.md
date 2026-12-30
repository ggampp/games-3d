# Guia de movimentos dos personagens

Para quem vai criar ou corrigir um movimento no Incursão (Godot 4.7), inclusive outra sessão que não viu nada do que foi feito. Explica como o corpo se move hoje, como tirar movimento de um vídeo e o que costuma dar errado. Conferido no código em 2026-12-30.

| Pasta | O que é |
|---|---|
| `D:\claude_projects\dev-games\games-3d\incursao\incursao` | o jogo. `LEIA-ME.md` explica o resto |
| `D:\claude_projects\dev-games\games-3d\incursao\poc-motion-matching` | o laboratório, um projeto Godot à parte. **Só existe neste PC e na branch local `feat/incursao-poc-motion-matching`: não apagar** |
| `poc-motion-matching\DESENVOLVIMENTO.md` | diário com 18 seções: cada movimento, a origem, as medidas e os erros no caminho |
| `poc-motion-matching\video` | a ferramenta de captura por vídeo. Os scripts estão no Git; o modelo e os vídeos, não |

## 1. O resumo

1. **O corpo físico manda na posição. A animação só devolve a pose.** Movimento nenhum empurra o soldado, exceto pular, escalar e levantar do chão, que têm código próprio para isso.
2. **Andar, correr, mirar e agachar vêm de captura profissional** (CMU), escolhida quadro a quadro (motion matching).
3. **Gestos com contato** (mão no muro, corda, banco) são montados por quadros-chave, com a mão ou o pé preso no ponto de apoio.
4. **Vídeo comum serve de referência e de rascunho.** Medido aqui, o erro é de 7 a 13 cm por junta. O jogo exige milímetros nos pés e nas mãos.
5. **Número bom não basta.** Os testes já passaram com o tronco parado e com braços esquisitos; quem viu foi o usuário. Sempre olhe folha de quadros e vídeo, antes e depois.

## 2. De onde tirar o movimento

| O que você quer | Fonte | Exemplo no projeto |
|---|---|---|
| Ciclo: andar, correr, agachar, recuar | captura da CMU | `banco_cmu.gd` |
| Corpo inteiro, uma vez só, sem arma | captura da CMU | `levantar.gd` (77_16 e 140_09) |
| Passada com regra própria | pés planejados, resto da captura | `Banco.gait`: andar mirando, um pé na linha do outro |
| Mão ou pé presos em algo | quadros-chave por contato, copiados de vídeo | `passar.gd`, `heli_steps.gd` |
| Cair, levar explosão | física | `ragdoll.gd` |
| Coice, peso da arma, respiração | mola ou cálculo, somado à pose | `Rig._spring`, `_heft`, `parado.gd` |
| Segurar a arma | mãos presas à arma por cinemática inversa | `Rig._pose_arm` |

Procure primeiro na CMU. Se não houver, use vídeo. A CMU não tem gente com fuzil, levando tiro nem apoiando a mão em obstáculo.

## 3. Como funciona no jogo

A cada passo de física (1/60 s), para quem está perto da câmera:

```text
soldier.gd  _capture()     diz onde está, a velocidade, o rumo, se mira, agacha, está na água
  corpo/passada.gd step()  coordena tudo abaixo
    corpo/corpo.gd   see() converte para as medidas do Líder
    corpo/busca.gd         acha no banco o quadro que melhor continua a pose e o caminho previsto
    corpo/apoio.gd         prende o pé que está no chão; giro.gd dá os passos de quem gira parado
    corpo/parado.gd        respiração e troca de peso de quem espera
    corpo/corpo.gd   fit() devolve nas medidas deste personagem
  rig.gd      update()     monta: pés, quadril, tronco, coice, tranco, pernas, arma, braços, mãos, cabeça
```

- **Busca.** Compara velocidade, onde o corpo estará em 0,2, 0,4 e 0,6 s, quadril e pés. Procura a cada 4 passos ou quando o comando muda, e só entre os clipes da postura pedida (`SETS`).
- **Longe ou atrás da câmera** volta o andar calculado (`Rig._foot`, `stride`), atualizado poucas vezes. Todo gesto novo precisa funcionar, ou ser dispensado, nesse caso.
- **O Líder é a régua.** O banco foi montado nas medidas dele. Os outros 18 corpos recebem a pose em escala (`size`) e em outra cadência (`rate`, de 0,72 a 1,36).
- **Pular, passar e escalar:** `travessia.gd` conduz o corpo físico; o desenho do gesto está em `passar.gd` e no clipe `Pular`.
- **`dados/fuzil.json`** (postura das duas mãos no fuzil, Rokoko) é opcional e **não pode ser publicado**. Sem ele a arma vai em uma mão. Teste dos dois jeitos.

### Convenções

- Metros e radianos. X para a direita, Y para cima, **frente em −Z**. Índice 0 é esquerda, 1 é direita.
- Chão em 0 no espaço do personagem. O tornozelo do Líder fica a 13,1 cm do chão; a sola é um ponto abaixo dele (`SOLE`).
- `tilt` do pé: positivo levanta a ponta, negativo levanta o calcanhar.

**Pose da passada** (`rig.matched_pose`):

| Campo | O que é |
|---|---|
| `hip` | deslocamento do quadril: lado e altura em relação a em pé |
| `rot` | tronco: inclinação (x, para a frente é negativo), giro dos ombros (y), pende para o lado (z) |
| `twist`, `girdle` | giro da bacia; inclinação e subida da linha dos ombros |
| `feet[i]` | `ankle`, `knee` (direção da dobra), `yaw`, `tilt`, `down` |
| `phase` | de 0 a 1 no ciclo |

**Corpo inteiro por pontos** (`rig._pose_points`), 13 juntas nesta ordem: ombros, quadris, cabeça, cotovelos, mãos, joelhos, tornozelos, sempre esquerda antes de direita. Antes da primeira pose, chame `rig.update()` uma vez e depois `rig._note_limbs()`; sem isso braços e pernas não obedecem.

**Uma linha de `dados/cmu.json`** (25 colunas): quadril lado e altura; tronco inclina, gira, pende; bacia gira; pé esquerdo (x, altura, z, giro, inclinação); pé direito (idem); joelho esquerdo (x, y, z); joelho direito; ombros inclinam e sobem; oscilação do rumo.

## 4. Tirar o movimento de um vídeo

### 4.1 Escolher ou filmar

- Corpo inteiro no quadro, câmera parada, sem corte no trecho, uma pessoa só, roupa justa, fundo que contraste, 60 quadros por segundo.
- **Ângulo.** De três quartos, os dois lados do corpo saem parecidos. De lado, a perna perto da câmera sai melhor e a de trás, muito pior. O ideal é ter os dois.
- Filme em velocidade normal e anote a altura da pessoa. Em câmera lenta, a duração do vídeo não é a do gesto.
- Vídeo gravado pelo próprio usuário é o melhor caso: sem dúvida de direitos e com o ângulo certo.

### 4.2 Copiar a olho (o jeito usado até hoje)

Foi assim que saíram os braços da escalada, a passada de tiro e a descida pela corda. Abra o vídeo no navegador do app e cole isto no console da página. Nada é baixado:

```js
window.folha = async (tempos, colunas = 6, corte = [0, 0, 1, 1]) => {
  const v = document.querySelector('video');
  v.muted = true; v.pause();
  document.getElementById('folha')?.remove();
  const c = document.createElement('canvas'); c.id = 'folha';
  const lw = v.videoWidth * corte[2], lh = v.videoHeight * corte[3];
  c.width = 1600; const w = c.width / colunas, h = w * lh / lw;
  c.height = Math.ceil(tempos.length / colunas) * h;
  c.style.cssText = 'position:fixed;left:0;top:0;width:100vw;max-height:100vh;object-fit:contain;z-index:2147483647;background:#000';
  document.body.appendChild(c);
  const g = c.getContext('2d'); let perdidos = 0;
  for (const [i, t] of tempos.entries()) {
    await new Promise(ok => {
      const fim = setTimeout(() => { perdidos++; ok(); }, 4000);
      v.addEventListener('seeked', () => { clearTimeout(fim); ok(); }, { once: true });
      v.currentTime = t;
    });
    await new Promise(ok => setTimeout(ok, 80));
    const x = (i % colunas) * w, y = Math.floor(i / colunas) * h;
    g.drawImage(v, v.videoWidth * corte[0], v.videoHeight * corte[1], lw, lh, x, y, w, h);
    g.fillStyle = '#ff0'; g.font = '20px sans-serif'; g.fillText(t.toFixed(2), x + 4, y + 20);
  }
  return { quadros: tempos.length, perdidos, anuncio: !!document.querySelector('.ad-showing'), duracao: v.duration };
};
await folha(Array.from({ length: 12 }, (_, i) => 60 + i * 0.1), 4)   // de 60,0 a 61,1 s, 4 por linha
```

Depois tire uma foto da tela. `corte` amplia um pedaço: `[x, y, largura, altura]`, de 0 a 1. Confira `perdidos: 0` e `anuncio: false`. Para um arquivo local:

```bash
ffmpeg -ss 2 -t 2 -i video.mp4 -vf "fps=10,scale=320:-1,tile=5x4" -frames:v 1 folha.png
```

Como ler a folha:

1. Primeiro a cada 0,5 s, para achar o trecho. Depois a cada 0,05 a 0,1 s, ampliado no corpo.
2. Anote os **contatos**: que mão ou pé toca o quê, em que instante chega e em que instante solta. Eles são a estrutura do gesto.
3. Entre os contatos, anote quadril, inclinação do tronco, **para onde aponta cada cotovelo e joelho**, palma e olhar. Cotovelo errado é o que mais parece estranho.
4. Converta o tempo: passos = segundos × 60. Meça distâncias em proporção à perna ou à altura da pessoa, não em pixels.
5. Escreva uma tabela "o que a pessoa faz / como está hoje / como vai ficar" antes de programar.

### 4.3 Capturar automaticamente

A ferramenta acha a pessoa em cada quadro (MediaPipe), limpa o sinal e grava as juntas em metros, a 60 por segundo, já na ordem de `_pose_points`, mais a ponta de cada pé. Rode na pasta `poc-motion-matching`:

```bash
cd video
python capturar.py entrada/exercicio_exercito.webm 47 53 --sai exercicio
```

- Saem `saida/exercicio.json` (dados), `saida/exercicio.jpg` (esqueleto sobre o vídeo; **olhe sempre**) e `exercicio_cru.npz` (sem limpeza).
- `--cada 2` usa um quadro sim, um não. São uns 0,1 s por quadro. Vídeo comprido: divida em trechos.
- O modelo (30 MB) já está em `video/modelo`, neste PC. Em outro, baixe do endereço no começo de `capturar.py`. O exemplo é o vídeo [Conditioning Drill: Eight Count T Push-Up](https://commons.wikimedia.org/wiki/File:Conditioning_Drill-_Eight_Count_T_Push-Up.webm), em domínio público.

Para ver a captura no corpo de um personagem (salva `saida/exercicio_corpo.jpg`), na pasta `poc-motion-matching`:

```bash
G=$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_*/Godot_v4*_console.exe | tail -1)
"$G" --audio-driver Dummy --path . --script video/mostrar.gd -- video/saida/exercicio.json lider 90 10
```

**Quanto erra.** Medido contra a posição exata das juntas do nosso Líder, filmado no Godot (`medir_erro.py`), descontada a diferença fixa entre os pontos dos dois esqueletos:

| | De lado | Três quartos |
|---|---|---|
| Erro médio por junta, andando / correndo | 7 / 13 cm | 8 / 13 cm |
| Ângulo do joelho, perna perto da câmera | 3 a 14° | 6 a 21° |
| Ângulo do joelho, perna longe da câmera | 8 a 40° | 4 a 21° |

Para refazer a medição, `video/filmar_no_jogo` tem a cena que filma o Líder e grava as juntas: copie os dois arquivos para `tests/` do jogo e siga o comando no topo do `.gd`.

É um personagem 3D com um fuzil na frente do corpo, não uma pessoa. Com gente de verdade só há conferência visual, em um vídeo do Exército dos EUA em domínio público: a prancha, o agachamento e o ficar em pé saíram reconhecíveis no Líder, com o antebraço dobrado demais na prancha.

**O que ela não dá:**

- **Deslocamento.** Uma câmera só não diz quanto a pessoa andou. O quadril sai fixo no centro.
- **Pé ou mão presos.** O tornozelo erra uns 10 cm. Prenda de novo no contato.
- **Salto.** O pé mais baixo é posto no chão em todo quadro. No ar, a altura vem de um arco com a gravidade do jogo (18 m/s²).
- **Dedos, giro do antebraço e arma.** Continuam por conta de `rig.gd`.
- **O que está tapado.** Ela inventa. Olhe `confianca` no JSON: abaixo de 0,5, desconfie.

Use para tempo, ritmo, altura do quadril, inclinação do tronco e desenho geral. Leve isso para os quadros-chave da seção 5.

### 4.4 Captura profissional da CMU

```bash
cd poc-motion-matching
python mocap/converter.py        # refaz cmu.json com todas as tomadas; precisa de numpy e scipy
```

1. Escolha a tomada no índice da CMU (assunto_tentativa, como `35_17`). Os números não descrevem bem o que há dentro: **meça antes de usar** velocidade, giro e tempo de cada pé no chão, com `features()` do conversor.
2. Acrescente em `TAKES` o trecho, o número de amostras e se é ciclo. O primeiro quadro do BVH é pose de referência e é descartado.
3. Ciclo começa e termina com o mesmo pé na mesma fase. Os do projeto têm de 24 a 44 amostras.
4. As tomadas antigas têm de sair **idênticas**. Compare o `cmu.json` antes e depois.
5. Copie `cmu.json` para `incursao/dados/`. Hoje os dois são iguais.

O site da CMU estava fora do ar em 2026-12-30. O conversor baixa de um espelho no GitHub, com revisão fixada.

### 4.5 Não testado

O Meshy tem `video_to_motion` e `text_to_motion`, que geram animação para um esqueleto Mixamo. O primeiro pede vídeo em endereço público e custa 5 créditos por segundo. O resultado seria um clipe pronto: para o nosso `Rig`, ainda seria preciso ler as juntas quadro a quadro, como `mocap/extrair_fuzil.gd` faz. Gasta crédito: pergunte antes.

## 5. Do dado ao jogo

Faça primeiro no laboratório, mostre ao usuário e só depois leve ao jogo.

**Ciclo novo.** Tomada em `converter.py` → clipe em `banco_cmu.gd` com nome em `SETS` → limites no `match` de `busca.gd` → postura em `wanted()` → nome em `STILL` de `apoio.gd`, se os pés forem planejados. Confirme que ele não rouba a vez dos outros: em velocidade constante não pode haver troca de clipe.

**Gesto com contato.** Siga `passar.gd`:

1. Um `_key` para cada instante importante: quadril, direção do tronco, pés, joelhos.
2. `_hold` para mão presa em um ponto, `_arm` para mão solta. Os dois pedem a direção do cotovelo.
3. Interpolação monótona: contato repetido em dois quadros-chave não se mexe entre eles.
4. O gesto **começa** na pose e na velocidade em que o corpo está e **termina** em uma pose que a busca aceita (`ending`).
5. Tudo em função das medidas do corpo (`leg`, `arm`, `trunk`, `ankle`) e do objeto (altura, espessura).
6. Calcule tudo no começo e meça o custo: preparar a escalada já levou 95 ms, um engasgo visível. Hoje leva 12.

**Corpo inteiro capturado.** Siga `levantar.gd`: ache onde a raiz tem de ficar, desfaça a pose anterior em uns 24 passos, entregue os pés presos no fim.

## 6. Cuidados

Cada um destes já deu errado aqui.

**Pés**
- Pé no chão não desliza. Prenda a **sola**, não o tornozelo, e no mundo, não no clipe: ao trocar de clipe a âncora continua.
- Pé preso além do alcance da perna levanta o calcanhar ou dá outro passo. Não arrasta.
- "Apoiado" no banco pode ser um pé ainda descendo. Meça só com a sola a menos de 5 mm do chão.
- Ladeira, buraco e beira de rio: cada pé pergunta a altura do chão. No ar, não puxe o pé para baixo.

**Tronco e ombros**
- Correndo, os ombros giram uns 20° e a bacia uns 10°. Só as pernas se mexendo parece boneco.
- Correndo, o tronco vai uns 20° à frente, em arco, e a cabeça continua reta (`RUN_LEAN`).
- Mirando é o contrário: ombros quase parados, joelhos absorvem o passo, a arma balança poucos milímetros.
- Parado também se mexe, e cada um no seu ritmo. Todos no mesmo compasso chama atenção na hora.

**Braços e mãos**
- Mão no apoio, braço quase reto, ombro por cima dela. Cotovelo aberto em "T" é o erro mais comum.
- O pulso não dobra mais que uns 86°, e o antebraço acompanha metade do giro da mão.
- Mão aberta no apoio, fechada na arma e na corda. Ela só fecha quando o braço chega.
- A arma não some, não salta de lugar e não atravessa o corpo nem o chão. Alguém a leva até as costas.
- Com a mão perto do ombro o cotovelo pode virar de um quadro para o outro: gire aos poucos.

**Emendas**
- Todo gesto parte da pose atual. Teste em **várias fases da passada**: um tremor da Batedora só aparecia em um instante.
- Meça a continuidade no mundo e nos ossos do esqueleto, não em `_joints`, que ignora a mistura.
- Quem segue um caminho corrige o rumo o tempo todo; as teclas, não. O laboratório nunca mostrou isso. Teste com companheiros e inimigos.
- Índice −1 em GDScript é o último item da lista. Já fez a busca recomeçar no clipe errado.

**Corpos e objetos**
- São 19 corpos. Teste no mínimo Líder, Batedora (braço curto), Pesado (colete largo) e um inimigo.
- O objeto pode ser mais grosso ou mais irregular que o do laboratório. Em estante e pilha a mão fica no ar.
- Meça no modelo que se vê, não na caixa de colisão. Já foi aprovada uma foto com a Lara dentro de um tronco.
- Interrupções: levar tiro, cair, entrar em veículo, água, recarga no meio, trocar de personagem.

**Desempenho**
- A placa é uma Intel UHD 770 e o alvo é 60 quadros. Hoje cada soldado perto custa 0,4 ms por passo.

## 7. Testar

Em todos: `APPDATA` em pasta temporária, para não tocar no progresso do usuário, e som desligado. Rode na pasta do jogo:

```bash
G=$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_*/Godot_v4*_console.exe | tail -1)
T=$(mktemp -d)
APPDATA=$(cygpath -w "$T") "$G" --headless --audio-driver Dummy --fixed-fps 60 --path . res://tests/passada.tscn
```

| Mexeu em | Meça sem janela | Olhe, com janela (fotos em `shots/`) |
|---|---|---|
| passada, tronco, apoio | `passada`, `tropa`, `postura` | `andar`, `poses`, `postura` |
| mira, tiro, recarga, troca | `passada` | `tiro`, `joelho`, `maos`, `recarga`, `saque` |
| pular, passar, escalar | `obstaculos -- mao`, `-- muro`, `-- pulo` | `obstaculos -- foto` |
| quem está parado | `parado` | `avontade` |
| queda e levantar | `passada` | `quedas` |
| colisão, caminhos | `seguir -- 3`, `seguir -- 30`, `raizes` | |
| qualquer coisa | `playtest -- jogo` | vídeo antes e depois |

`obstaculos` inteiro passa de 80 s: rode as partes separadas. `passada` e `tropa` só imprimem medidas; leia os números. Com janela, tire `--headless`.

Com arquivo novo de script com `class_name`, ou imagem nova, rode uma vez `"$G" --headless --path . --import` na pasta em que o jogo vai abrir. Sem isso o `Jogar.bat` dá erro.

**Limites usados** (por passo de 1/60 s; "tranco" é quanto o deslocamento muda de um passo para o outro):

| Medida | Aceitável |
|---|---|
| Sola pousada que desliza | até 3 mm; 5 mm correndo |
| Tranco em velocidade constante | 45 mm no tornozelo, 50 mm no joelho |
| Tranco em troca de postura ou gesto | 115 a 150 mm; 160 mm no tornozelo da impulsão |
| Mão longe do ponto de apoio | até 40 mm |
| Corpo dentro do obstáculo | até 35 mm |
| Pulso longe da arma | até 5 mm |

**O teste também precisa ser testado:** rode-o na versão antiga e confirme que ele reprova. Um teste daqui passava com a escada desligada.

## 8. Decisões do usuário

- Andar com as **duas mãos na arma**; balanço do tronco em 100%.
- **Aprovados, não mudar sem pedido:** braços da passagem e da escalada, embarque e assento no helicóptero, descida pela corda.
- Movimento novo é feito e mostrado no laboratório antes de entrar no jogo. Documente em `DESENVOLVIMENTO.md` o que foi feito, as medidas e os erros.
- Na base ninguém anda agachado nem segura a arma longa: ela pende da bandoleira.
- Responda em português simples, com foto ou vídeo do antes e depois.

## 9. Direitos

- **CMU:** uso livre, com o crédito que está em `versao/creditos.gd`.
- **Rokoko (`fuzil.json`):** nunca publicar. O repositório é público.
- **YouTube e outros:** veja no navegador e copie a ideia do gesto. Não baixe nem publique o vídeo.
- **Captura automática:** use vídeo do próprio usuário, domínio público ou licença livre, e anote a origem.
- LaFAN1 (Ubisoft) proíbe uso comercial e derivados. Ficou de fora.

## 10. Pedido pronto para outra sessão

> Leia `D:\claude_projects\dev-games\games-3d\incursao\incursao\GUIA-MOVIMENTOS.md` inteiro antes de começar. Quero o movimento **[qual]**, para **[quem]**, como neste vídeo: **[endereço ou arquivo, de tanto a tanto]**. Faça primeiro em `poc-motion-matching`, com folha de quadros do vídeo, tabela de contatos e teste. Me mostre antes e depois, de perto e de mais de um ângulo, antes de levar ao jogo.
