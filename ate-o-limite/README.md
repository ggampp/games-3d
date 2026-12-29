# Até o Limite

Corrida e destruição em 3D no navegador, entre o Rio e Niterói, com a ponte no centro do mapa. No espírito de Burnout: arriscar enche o turbo, rival bom é rival no muro, e bater faz parte da diversão.

```
npm install
npm run dev        # http://127.0.0.1:5190
```

| Comando | O que faz |
|---|---|
| `npm test` | Regras, física, replay e o robô jogando as 40 missões |
| `npm run build` | Confere os tipos e gera `dist/` |
| `npm run carros` | Refaz os carros a partir de `modelos/*.sculta` (só os que mudaram) |
| `npm run texturas` | Refaz `public/texturas/` a partir de `originais/texturas/` (fora do Git) |
| `npm run sons` | Refaz `public/audio/` a partir de `originais/sons/` (fora do Git) |
| `node scripts/olha.mjs scripts/prova-navegador.mjs` | Com o `npm run dev` ligado, passa por cada recurso no Chrome, sem som e sem janela |
| `node scripts/olha.mjs scripts/fotos_frota.mjs` | Folha com fotos dos carros; `BATE=1` mostra a frota amassada. `fotos_cidade.mjs` faz o mesmo com as ruas e `fotos_efeitos.mjs` com fumaça, batida e explosão |
| `node scripts/olha.mjs scripts/mede_missoes.mjs` | Tempo de cada quadro com o robô correndo |

## Controles

W/S/A/D ou setas dirigem, **Shift** turbo, **Espaço** freio de mão, **T** Show de Batidas, **F** Explosão, **R** revê a batida, **M** mapa, **G** marca o caminho da missão anunciada na rádio, **V** câmera, **C** olha para trás, **Q/E** giram no ar. Controle de videogame também funciona. As teclas mudam em Opções.

Para começar uma missão, pare no facho de luz do cruzamento e segure W + S.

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
| `src/city` | `ruas.ts` é o traçado: dele saem malha, colisão, trânsito, rotas e minimapa |
| `src/drive` | Modelo do carro, turbo e as fichas em `carros.ts` |
| `src/crash` | Forma dos carros em peças, dano por zona e física dos destroços |
| `src/traffic`, `src/rivals` | Trânsito e rivais |
| `src/missions` | As 40 missões em `dados.ts` e as regras em `motor.ts` |
| `src/replay` | Gravação e sala de replay |
| `src/sim` | O mundo que junta tudo, sem Three.js, e o robô |
| `src/render`, `src/ui`, `src/audio`, `src/save` | Visual, telas, som e salvamento |
| `modelos` | Os carros em Sculta: `_carro`, `_cabine` e `_detalhe` são o molde comum; cada carro traz medidas e enfeites próprios |
| `site` | O site com login: `entrada` (tela), `servidor/porteiro.py` (sessão), `conf` (nginx) |
| `data` | Falas da rádio e do narrador e origem de cada som |

A simulação roda inteira no Node. `?mudo` no endereço abre o jogo sem som.

O desenho completo, as decisões e as medições estão em [GAME_PLAN.md](GAME_PLAN.md). Sons, vozes e música foram gerados no ElevenLabs, as texturas no Muse e os carros no Sculta.
