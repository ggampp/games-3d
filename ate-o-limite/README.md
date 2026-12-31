# Até o Limite

Corrida e destruição em 3D no navegador, nas ruas de Niterói, na Ponte, no Centro do Rio e na Zona Sul até Copacabana. No espírito de Burnout: arriscar enche o turbo, rival bom é rival no muro, e bater faz parte da diversão.

```
npm install
npm run dev        # http://127.0.0.1:5190
```

| Comando | O que faz |
|---|---|
| `npm test` | Regras, física, replay e o robô jogando todas as missões |
| `npm run build` | Confere os tipos e gera `dist/` |
| `npm run carros` | Refaz os carros a partir de `modelos/*.sculta` (só os que mudaram) |
| `npm run predios` | Refaz os prédios especiais e os pontos famosos a partir de `modelos/predios/*.sculta` (só os que mudaram) |
| `npm run texturas` | Refaz `public/texturas/` a partir de `originais/texturas/` (fora do Git) |
| `npm run sons` | Refaz `public/audio/` a partir de `originais/sons/` (fora do Git); `SO=menu` refaz só um grupo |
| `PYTHONUTF8=1 python scripts/faz_fonte.py` | Desenha a fonte própria (`src/ui/limite.woff2` e a cópia do login); `FOLHA=1` grava uma amostra em `artifacts/` |
| `python scripts/prepara_folhagem.py` | Recorta folhas e painéis das fichas e monta `public/texturas/folhagem.webp`, a partir de `originais/fichas/` (fora do Git) |
| `python scripts/prepara_menu.py` | Recorta a logo e pinta as pinceladas do menu (`public/ui`), a partir de `originais/menu/` (fora do Git) |
| `node scripts/olha.mjs scripts/prova-navegador.mjs` | Com o `npm run dev` ligado, passa por cada recurso no Chrome, sem som e sem janela. Com `VSYNC=1`, no ritmo da tela, como quem joga; `SO=menu,cenas` roda só essas partes |
| `node scripts/olha.mjs scripts/fotos_frota.mjs` | Folha com fotos dos carros; `BATE=1` mostra a frota amassada. `fotos_cidade.mjs` faz o mesmo com as ruas e `fotos_efeitos.mjs` com fumaça, batida e explosão |
| `node scripts/olha.mjs scripts/fotos_cenas.mjs` | Folha com abertura, largada, derrubadas, batidas, chegada, placas, rampas e atalhos |
| `node scripts/olha.mjs scripts/fotos_predios.mjs` | Folha com os pontos famosos no lugar; `SO=igreja,escola` mostra os especiais |
| `node scripts/olha.mjs scripts/fotos_rua.mjs` | Folha com árvores, pontos de ônibus, bancas, orelhões e barracas de perto |
| `node scripts/olha.mjs scripts/mede_missoes.mjs` | Tempo de cada quadro com o robô correndo |

## Controles

W/S/A/D ou setas dirigem, **Shift** turbo, **Espaço** freio de mão, **T** Show de Batidas, **F** Explosão, **R** revê a batida, **M** mapa, **G** marca o caminho da missão anunciada na rádio ou apaga o caminho marcado, **X** troca de rádio, **V** câmera, **C** olha para trás, **Q/E** giram no ar. Controle de videogame também funciona. Nos menus, setas e Enter escolhem; no controle, direcional e A. As teclas mudam em Opções.

Para começar uma missão, pare no facho de luz do cruzamento e segure W + S.

## Celular e TV

O jogo descobre sozinho em que aparelho está. No computador, `?aparelho=celular` ou `?aparelho=tv` no endereço mostra como fica nos outros.

| Onde | Como abrir | Comandos |
|---|---|---|
| Celular e tablet, no navegador | O mesmo endereço do site; dá para pôr na tela inicial | Volante do lado esquerdo da tela, pedais do lado direito; acelera sozinho (desliga em Opções). Em Opções também dá para virar inclinando o celular |
| Celular e tablet Android, aplicativo | APK, instalado à mão | Os mesmos |
| Google TV e Android TV | O mesmo APK | Controle remoto: acelera sozinho, ◀ ▶ viram, ▲ turbo, ▼ freio e ré, OK freio de mão, Voltar pausa. Controle de videogame também funciona |
| Fire TV com Fire OS | O mesmo APK | Os mesmos |

O APK leva o jogo inteiro e guarda o progresso no próprio aparelho. Só "Jogar com amigos" usa internet e pede a conta do site; o endereço vem de `site/local.env` ou de `SITE=…` na hora de compilar.

`bash android/monta.sh` compila o jogo e deixa o APK em `android/saida/`. Precisa do SDK do Android, Java 17 ou mais novo e Gradle 8.13. Sai com a chave de testes da máquina, que serve para instalar à mão; para loja, crie `android/assina.properties` (fora do Git) como explica `android/app/build.gradle`.

Para instalar pelo computador, com a depuração ligada no aparelho: `adb install -r android/saida/ate-o-limite-0.1.0-release.apk`.

**Os Fire TV Stick mais novos não aceitam APK.** O Stick HD de 2026, o Stick 4K Select e o Stick 4K de 3ª geração usam o Vega OS, que só instala pela loja da Amazon.

`node scripts/olha.mjs scripts/prova-menus.mjs` prova as opções, o Esc e o "Ir direto". `node scripts/prova-toque.mjs` e `node scripts/prova-tv.mjs` provam os comandos num celular e numa TV simulados. `node scripts/prova-online.mjs`, `prova-batida.mjs` e `prova-corrida.mjs` põem dois ou três navegadores na mesma sala, com rede atrasada; `node scripts/prova-site-online.mjs` prova login e sala com o jogo compilado (rodar antes `bash site/monta.sh`).

Para jogar junto nesta máquina: `SEM_LOGIN=1 node site/servidor/sala.mjs` e, com o `npm run dev`, abrir duas janelas com `?nome=ana` e `?nome=bia`.

## O mapa

376 km de ruas de verdade, de Piratininga a Copacabana: Niterói, a ponte inteira, o Porto, o Centro do Rio, o Aterro, Botafogo, a Urca e Copacabana, com 40 missões.

**Para ir a algum lugar:** abra o mapa (**M**) e clique em qualquer rua. A roda do mouse aproxima e arrastar move. O caminho aparece no mapa, no minimapa e em setas na pista, com uma placa que avisa a próxima virada. Quem sai do caminho ganha outro; **G** apaga.

- `python scripts/baixa_mapa.py` baixa os dados abertos para `originais/mapas/` (fora do Git). Só é preciso uma vez.
- `python scripts/prepara_mapa.py` gera `src/city/niteroi.json` e uma planta em `artifacts/mapa.png`. Leva cerca de um minuto e precisa de numpy, scipy, numba e Pillow.
- `PYTHONUTF8=1 python scripts/prepara_bairros.py` põe todas as ruas residenciais dos bairros da lista `BAIRROS` (hoje, Piratininga, Icaraí com Santa Rosa, Centro com Ingá e São Francisco com Charitas) em `src/city/niteroi.json`. Rodar logo depois de `prepara_mapa.py`; recusa rodar duas vezes no mesmo arquivo.
- `PYTHONUTF8=1 python scripts/prepara_predios.py` corta os prédios reais pelas ruas do jogo e grava `src/city/predios.json`. Leva 10 segundos e precisa de shapely. Rodar depois de `prepara_mapa.py`.
- `PYTHONUTF8=1 python scripts/baixa_prefeituras.py` baixa favelas do Rio, árvores e comunidades de Niterói. Só é preciso uma vez, e leva alguns minutos.
- `PYTHONUTF8=1 python scripts/prepara_epoca.py` põe árvores, casas de favela, pontos de ônibus e bancas no lugar e grava `src/city/epoca.json`. Leva 50 segundos. Rodar depois de `prepara_predios.py` e `acha_atalhos.mjs`.
- `node --no-warnings scripts/acha_atalhos.mjs` procura os atalhos e grava `src/city/atalhos.json`. Rodar depois de refazer o mapa.
- `node scripts/olha.mjs scripts/prova-guia.mjs` clica no mapa e dirige seguindo as setas até chegar. `fotos_lugares.mjs` e `fotos_marcos.mjs` fotografam os bairros e os marcos. `VSYNC=1 ... scripts/mede_travessia.mjs` cruza a cidade e conta os engasgos.

Ruas, prédios e áreas verdes: © colaboradores do [OpenStreetMap](https://www.openstreetmap.org/copyright). O arquivo `src/city/niteroi.json` é um banco de dados derivado deles e segue a licença ODbL. Relevo: Terrain Tiles (Mapzen, SRTM). Casas de favela do Rio: Prefeitura do Rio / Instituto Pereira Passos ([DATA.RIO](https://www.data.rio), CC BY 4.0). Árvores e comunidades de Niterói: Prefeitura de Niterói ([SIGeo](https://www.sigeo.niteroi.rj.gov.br)); a camada não informa a licença.

O mar (`src/render/mar.ts`) adapta trechos do [Ultra Water](https://github.com/IanCadle/Ultra-Water), de Humpalumps, sob licença MIT. O texto da licença vai junto com o jogo em `public/licencas.txt`.

## No ar

https://ateolimite.meusaplicativos.com, com usuário e senha. O jogo só é entregue depois do login; a tela de entrada usa um vídeo da cena do menu.

| Comando | O que faz |
|---|---|
| `bash site/publicar.sh` | Compila, testa a configuração no servidor e troca a versão no ar. Precisa de `site/local.env` (fora do Git) |
| `bash site/acesso.sh poe NOME` | Cria a pessoa ou troca a senha dela. Também `lista` e `tira NOME` |
| `bash site/testa.sh` | Sobe o site no Docker local, em http://localhost:5195; `testa.sh desce` desliga |
| `python site/prova.py URL [usuário senha]` | Confere o que deve ficar fechado e, com uma conta, a entrada e a saída |
| `node scripts/olha.mjs scripts/filma_menu.mjs` | Filma o menu quadro a quadro, para refazer o fundo do login |

## Onde está cada coisa

| Pasta | Conteúdo |
|---|---|
| `src/city` | `niteroi.json` é o mapa: dele `cidade.ts` tira malha, colisão, trânsito e minimapa. `guia.ts` traça o caminho até o ponto clicado; `compacta.ts` guarda a cidade pronta em vetores, para caber na memória de uma TV |
| `src/drive` | Modelo do carro, turbo e as fichas em `carros.ts` |
| `src/crash` | Forma dos carros em peças, dano por zona e física dos destroços |
| `src/traffic`, `src/rivals` | Trânsito e rivais |
| `src/missions` | As missões em `dados.ts` e as regras em `motor.ts` |
| `src/rede` | Jogar com amigos: posição pela rede, conversa com a sala, carros dos outros, corrida da sala e a conta do aplicativo |
| `src/replay` | Gravação e sala de replay |
| `src/sim` | O mundo que junta tudo, sem Three.js, e o robô |
| `src/render`, `src/ui`, `src/audio`, `src/save` | Visual, telas, som e salvamento |
| `modelos` | Os carros em Sculta: `_carro` e `_cabine` são o molde comum, com a forma vinda de `_curvo` (carros do jogador, com `_detalhe`) ou `_reto` (rua dos anos 80 e 90, com `_epoca`); `_cara` faz a frente e a traseira de cada um e `_cacamba` as picapes; `_arcos` ou `_abas` fazem a borda das rodas, `_tiras` a faixa lateral e `_numero` o número na porta; cada carro traz medidas, faróis, placa e enfeites próprios. A Fubica é um Fusca com molde só dela: `python scripts/casco_fusca.py` calcula o casco, e as peças estão em `fubica_extra.sculta` |
| `site` | O site com login: `entrada` (tela), `servidor/porteiro.py` (sessão), `conf` (nginx) |
| `data` | Letras e falas das duas rádios (`radios.json`), falas do narrador e origem de cada som |

A simulação roda inteira no Node. `?mudo` no endereço abre o jogo sem som.

O desenho completo, as decisões e as medições estão em [GAME_PLAN.md](GAME_PLAN.md). Sons, vozes e música foram gerados no ElevenLabs, as texturas no Muse e os carros no Sculta.
