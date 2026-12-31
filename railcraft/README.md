# Linha da Serra

Jogo de ferrovia em mundo aberto, para navegador, Windows e Android. Uma região de 10 × 10 km com serra, rio, litoral e oito cidades, de vilas a uma metrópole de 240 mil habitantes. O jogador dirige a companhia: constrói estações e trilhos, cria linhas, compra trens, leva gente de uma cidade a outra e cumpre missões. Plano e regras em [PLANO-MUNDO-ABERTO.md](PLANO-MUNDO-ABERTO.md).

```powershell
npm install
```

```powershell
npm run dev
```

Abre em `http://localhost:5183`. `npm test` roda os ensaios e `npm run build` gera `dist/`.

## Onde roda

O mesmo jogo (`dist/`) vai para os três lugares. Cada aparelho guarda os próprios jogos salvos; para levar uma partida de um para outro, use *Exportar* e *Trazer de arquivo* em Jogos salvos.

| Onde | Como gerar | O que sai |
|---|---|---|
| Web | `npm run build` | pasta `dist/`, para qualquer hospedagem de arquivos com https |
| Windows | `npm run windows` (na primeira vez, `npm install` e `npx install-electron` dentro de `windows/`) | instalador e versão sem instalar em `windows/saida/` |
| Android | `npm run android` | APK em `android/saida/` |

- **Web:** no celular e no computador dá para instalar pelo menu do navegador (*Instalar* ou *Adicionar à tela inicial*). Instalado, baixa tudo e abre sem internet (`scripts/app/sw.js`).
- **Windows:** abre em tela cheia; `F11` alterna, e *Sair* fica no menu. Fechar pelo X guarda a partida. Sem certificado de editor, o Windows avisa na primeira vez: *Mais informações*, *Executar assim mesmo*.
- **Android:** 7 ou mais novo, com o Android System WebView em dia (a loja atualiza sozinha), deitado ou em pé, sem internet e sem nenhuma permissão. O APK sai com a chave de testes desta máquina; para loja, criar `android/assina.properties`. Precisa do SDK do Android, Java 17 ou mais novo e Gradle 8.13.
- Dedos: arrastar move o chão, dois dedos aproximam e giram. Na obra, o toque mostra a prévia e *Construir* confirma. O gesto de voltar fecha o que estiver aberto.
- O que muda em cada lugar está em `src/mundo/aparelho.ts`. Ícones: `python scripts/app/icones.py`.
- Provas, todas mudas: `scripts/app/prova-web.mjs` (celular simulado e sem internet), `prova-windows.mjs` e `prova-android.mjs`.

## Como jogar

1. **Estação:** Construir → escolha o tamanho e clique numa rua. Dentro da cidade ela encaixa sozinha: paralela à rua, de frente para a calçada. `R` troca para a outra rua e `F` põe o prédio do outro lado. Fora da cidade o ângulo é livre, e uma avenida liga o largo à rua mais próxima.
2. **Trilhos:** clique na ponta de uma plataforma e vá clicando até a outra. Na cidade a via segue reta pelo miolo das quadras, com passagem de nível em cada rua, e só faz curva depois do último quarteirão. Aterro, corte, viaduto e túnel saem sozinhos. *Grade reta* atravessa o morro em vez de contornar.
3. **Linha:** escolha as estações na ordem.
4. **Trem:** compre e ponha na linha. Ele anda, para, embarca e volta sozinho; em *Dirigir*, você assume a cabine.

## Melhorar as cidades

Em *Cidades → Melhorar* (ou em *Construir → Na cidade*), escolha um tipo de quadra. Apontar o terreno ao lado da cidade abre um bairro com ruas; apontar uma quadra que já existe faz uma reforma.

| Quadra | O que faz |
|---|---|
| Casas, prédios, torres | abrem lugar para moradores; prédio pede 12 mil habitantes, e torre, 80 mil |
| Praça, escola | sobem a satisfação, e gente satisfeita viaja mais |
| Comércio, mercado, fábrica | atraem viagens e pagam aluguel todo dia; a fábrica baixa um pouco a satisfação |

Cidade cheia para de crescer até ganhar moradia. Ao passar de 20, 80 e 180 mil habitantes ela muda de porte e paga um prêmio. Depois do primeiro capítulo, as prefeituras mandam pedidos com prazo e prêmio, na lista de *Missões*. Regras em `src/mundo/urbano.ts`; medalhões recortados por `scripts/mundo/recorta_obras.py`.

| Ação | Controle |
|---|---|
| Mover, girar, aproximar | arrastar, botão direito, roda (ou `W A S D`, `Q E`) |
| Painéis | `B` construir, `L` linhas, `T` trens, `I` cidades, `F` finanças, `J` missões |
| Mapa, câmera do trem | `M`, `C` |
| Pausa e velocidade | `Espaço`, `1` a `4` |
| Trilhos: grade reta, altura do fim, desfazer | `G`, `Page Up/Down`, `Ctrl+Z` |
| Estação: outra rua (ou girar, em campo aberto), lado do prédio | `R`, `F` |
| Cabine: força e freio, emergência, apito, sair | `W S`, `X`, `H`, `Esc` |
| Salvar | sozinho depois de cada obra e a cada dia; `Ctrl+S` |

Modos: **História** (oito capítulos, com personagens e voz) e **Mundo livre** (região sorteada por número). Cada jogo salvo pode ser exportado e trazido de arquivo.

## Peças do projeto

- `src/mundo/` é o mundo aberto; a simulação (`gera`, `cidade`, `ruas`, `urbano`, `malha`, `sim`, `missoes`, `salvos`) não usa Three.js.
- `public/models/mundo/`: prédios, trens e carros da comunidade do Meshy (CC0, ver [docs/CREDITOS-MODELOS.md](docs/CREDITOS-MODELOS.md)), enxugados por `scripts/mundo/reduz_modelos.py`; túnel, viaduto, gare, litorina, carro e árvores feitos em `scripts/mundo/pecas/`.
- Interface: folhas geradas no ElevenLabs e recortadas por `scripts/mundo/recorta_ui.py`.
- Vozes, efeitos e músicas: `npm run audio:mundo` (ElevenLabs; lê `ELEVENLABS_API_KEY`).
- `prova-mundo.html` abre três cidades já ligadas, sem interface, para olhar o cenário.

---

# Maquete (o jogo original)

Continua no menu e em `/maquete.html`. Simulador 3D de ferromodelismo para navegador, construído a partir de [PLANO.md](PLANO.md). Uma maquete da Serra do Café sobre uma bancada de marcenaria: dois circuitos, uma via de passagem, o ramal do armazém, dois trens e uma oficina para remodelar tudo.

## Como jogar

| Ação | Teclado |
|---|---|
| Iniciar / pausar | `Espaço` |
| Regulador | `W` / `S` |
| Freio | `D` / `A` |
| Inverter o sentido (parado, regulador zerado) | `R` |
| Emergência / rearmar / recolocar nos trilhos | `X` |
| Apito, sino, luzes | `H`, `B`, `L` |
| Parada assistida | `P` |
| Trocar de trem | `Tab` |
| Câmera | `C` |
| Mapa (tela cheia ou janela) | `V` |
| Mapa: aproximar, afastar, enquadrar | `+`, `-`, `0` |
| Oficina: girar, excluir, cancelar gesto | `Q`/`E`, `Del`, `Esc` |
| Oficina: desfazer / refazer | `Ctrl+Z` / `Ctrl+Shift+Z` |
| Ocultar controles | `F9` |

Mouse: arrastar orbita, botão direito desloca, roda aproxima. Toque: um dedo gira, dois deslocam, pinça aproxima. Clique numa agulha ou num trem na cena para acioná-la ou selecioná-lo. O mapa abre em tela cheia; pelo painel ele vira uma janela, que se redimensiona arrastando o canto inferior direito. Roda ou pinça aproximam e arrastar move.

O mapa tem dois usos, escolhidos no painel:

- **Operar** — toque na via para criar uma parada de 8 s, num losango para removê-la e numa agulha para mudá-la.
- **Editar** — as cinco ferramentas da Oficina funcionam direto no mapa 2D, com o tempo congelado: colocar e mover peças, desenhar circuitos novos, criar desvios e pintar ou aterrar o rio. O botão esquerdo usa a ferramenta; o direito (ou dois dedos) move o mapa. Também é ali que se muda o **tamanho do terreno**, de 200 × 200 m a 800 × 600 m em passos de 100 m.

Uma peça **Estação** colocada a até 32 m de uma via ganha sozinha a plataforma e a parada; movê-la leva as duas junto e apagá-la as remove.

Ao arrastar um ponto da via (ou subir a sua altura), os pontos vizinhos acompanham só o necessário para a curva manter o raio mínimo de 30 m e a rampa máxima de 4%.

## Estações, passageiros e rotas

- **Passageiros** aparecem nas plataformas com destino a outra estação do mesmo circuito. Sobem e descem com o trem parado na estação; cada carro de passageiros leva 14. O painel mostra quem está a bordo e quantos já foram entregues.
- **Rotas** ligam duas ou mais estações. Em Mapa → Operar → **Nova rota**, toque nas estações na ordem da viagem e conclua. Com **Usar**, o trem ativo passa a andar sozinho: alinha as agulhas, respeita as curvas, para em cada estação e volta de ré quando a próxima ficou para trás (num ramal). **Dirigir eu mesmo** devolve o controle.
- **Descarrilamento**: entrar rápido demais numa curva tomba a composição. O velocímetro avisa "devagar!" antes do limite, e **Recolocar** põe o trem de volta. Dá para desligar em Preferências.

## O que está pronto

- **Ferrovia** — circuitos por pontos (Catmull-Rom centrípeta), rede de nós e trechos, via de passagem e ramal com batente, agulhas bloqueadas enquanto houver trem sobre elas, alinhamento automático pelo calcanhar.
- **Condução** — passo fixo de 1/60 s, tração/arrasto/rampa/freio, ré, emergência com rearme, proteção de fim de via (para a 2 m do batente), parada assistida com espera de 8 s, voltas, 0,5×/1×/2×.
- **Câmeras** — órbita, acompanhar, cabine, vista superior, passagem e bancada, com foco seletivo de miniatura.
- **Oficina** — selecionar/mover/girar/duplicar peças, remodelar e criar circuitos, criar e remover desvios, quatro pincéis de relevo (pontes automáticas sobre água), 32 peças de cenário em série, 50 níveis de desfazer.
- **Arquivos** — salvamento automático em IndexedDB com versão anterior, cópias guardadas, importação validada e exportação em JSON.
- **Mundo** — Serra do Café, Porto das Marés e Chapada de Pedra. Os dois cartões de operação tratam de manobras no armazém e de transporte de passageiros.
- **Frota** — quatro modelos de locomotiva, seis tipos de carro ou vagão, três pinturas e até quatro trens simultâneos.

## Como testar as novidades

1. Em **Oficina → Regiões**, abra Porto das Marés ou Chapada de Pedra. A troca guarda a maquete atual antes de abrir a nova. **Oficina → Arquivos → Cópias guardadas** mostra as seis cópias mais recentes com miniaturas esquemáticas das vias.
2. No Porto, selecione o Litorâneo. Em **Condução → Rota e passageiros**, ative a rota entre Cais Sul e Farol e inicie a simulação. Acompanhe o embarque e a entrega no cartão.
3. Em **Oficina → Frota**, escolha a via e adicione outro trem. Também é possível trocar a via de uma composição sem passageiros. Selecione cada trem pelos botões numerados e ajuste a potência individualmente. Os blocos de até 12 m protegem também as entradas de agulhas. A reserva considera a distância de frenagem. O painel indica qual trem está bloqueando o trajeto.
4. Em **Preferências**, selecione tempo limpo, chuva ou neblina, ative os postes e a catenária ou habilite o ciclo automático. Cada fase dura dois minutos simulados. O botão de horário permite alternar entre dia, entardecer e noite. A Oficina suspende os efeitos atmosféricos para facilitar a edição.

## Validação e limites

- Execute `npm test` e `npm run build`. Para testar o pacote compilado, use `npm run preview -- --host 127.0.0.1 --port 4193`. A pasta `dist` pode ser servida via HTTP por qualquer hospedagem estática. Abrir o HTML diretamente no disco não carrega os módulos e modelos corretamente.
- A validação local incluiu 42 testes em sete arquivos, teste de carregamento dos 41 arquivos públicos e inspeção WebGL em desktop e largura de celular. O navegador integrado apresentou cerca de 2 FPS durante a inspeção inicial. O modo econômico agora usa vegetação simplificada e menor resolução interna. A meta de desempenho sustentado ainda precisa de medição em hardware de referência. A emulação de tela não substitui testes de toque em aparelhos físicos.
- Em um encontro de frente em via singela, a proteção para as composições. O jogador deve recuar uma delas ou usar um desvio. Não há despachante automático para decidir qual composição deve recuar. O T09 cobre a parada e a retomada após liberação.
- O jogo retoma pausado. O JSON preserva o traçado, agulhas, trens, rotas, clima e objetos. A câmera e os contadores de sessão ficam no navegador. Os arquivos antigos da versão 1 continuam usando os valores padrão para campos opcionais.
- Na falta de espaço para uma cópia, a troca de maquete é cancelada. Exporte o JSON e preserve uma cópia fora do navegador.

## Estrutura

| Pasta | Papel |
|---|---|
| `src/core` | Matemática, relógio fixo, eventos |
| `src/rail` | Curvas, traçado, rede percorrível, validação |
| `src/sim` | Composição sobre o caminho ocupado, física, agulhas, paradas |
| `src/world` | Relevo, água, catálogo de peças, mata semeada |
| `src/editor` | Histórico, operações reversíveis, ferramentas da oficina |
| `src/project`, `src/storage` | Formato do projeto, validação, salvamento |
| `src/render` | Three.js: via, relevo, trens, câmeras, palco |
| `src/ui`, `src/audio`, `src/game` | Interface, som, integração |
| `tests` | Ensaios T01–T10 do plano, mais terreno, estações, passageiros, rotas e descarrilamento (Vitest, sem janela 3D) |

`src/rail`, `src/sim`, `src/world`, `src/editor/ops.ts` e `src/project` não dependem de renderização.

## Assets

- **Modelos** — 22 GLB em `public/models`, gerados pelo Muse a partir dos roteiros em `scripts/muse/*.md` (referências em `art/muse-ref/`). Depois de gerar, rode `python scripts/optimize_models.py`: ele guarda os originais em `generated_models/_raw/`, reduz as texturas e regrava `manifest.json`. Sem um GLB, a peça cai para a versão procedural.
- **Sons** — 18 efeitos em `public/audio`, gerados pelo ElevenLabs com `npm run sons` (lê `ELEVENLABS_API_KEY` do `.env` de `../acrobatic-train`; só gera os arquivos ausentes e consome créditos).
