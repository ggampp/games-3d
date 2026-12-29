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
| `npm run sons` | Refaz `public/audio/` a partir de `originais/sons/` (fora do Git) |
| `node scripts/olha.mjs scripts/prova-navegador.mjs` | Com o `npm run dev` ligado, passa por cada recurso no Chrome, sem som e sem janela |

## Controles

W/S/A/D ou setas dirigem, **Shift** turbo, **Espaço** freio de mão, **T** Show de Batidas, **F** Explosão, **R** revê a batida, **M** mapa, **G** marca o caminho da missão anunciada na rádio, **V** câmera, **C** olha para trás, **Q/E** giram no ar. Controle de videogame também funciona. As teclas mudam em Opções.

Para começar uma missão, pare no facho de luz do cruzamento e segure W + S.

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
| `data` | Falas da rádio e do narrador e origem de cada som |

A simulação roda inteira no Node. `?mudo` no endereço abre o jogo sem som.

O desenho completo, as decisões e as medições estão em [GAME_PLAN.md](GAME_PLAN.md). Sons, vozes e música foram gerados no ElevenLabs.
