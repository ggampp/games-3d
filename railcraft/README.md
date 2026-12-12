# Linha da Serra

Simulador 3D de ferromodelismo para navegador, construído a partir de [PLANO.md](PLANO.md). Uma maquete da Serra do Café sobre uma bancada de marcenaria: dois circuitos, uma via de passagem, o ramal do armazém, dois trens e uma oficina para remodelar tudo.

```powershell
npm install
```

```powershell
npm run dev
```

Abre em `http://localhost:5183`. `npm test` roda os ensaios de aceite e `npm run build` gera `dist/`.

## Como jogar

| Ação | Teclado |
|---|---|
| Iniciar / pausar | `Espaço` |
| Regulador | `W` / `S` |
| Freio | `D` / `A` |
| Inverter o sentido (parado, regulador zerado) | `R` |
| Emergência / rearmar | `X` |
| Apito, sino, luzes | `H`, `B`, `L` |
| Parada assistida | `P` |
| Trocar de trem | `Tab` |
| Câmera | `C` |
| Mapa | `V` |
| Oficina: girar, excluir, cancelar gesto | `Q`/`E`, `Del`, `Esc` |
| Oficina: desfazer / refazer | `Ctrl+Z` / `Ctrl+Shift+Z` |
| Ocultar controles | `F9` |

Mouse: arrastar orbita, botão direito desloca, roda aproxima. Toque: um dedo gira, dois deslocam, pinça aproxima. Clique numa agulha ou num trem na cena para acioná-la ou selecioná-lo. No mapa, toque na via para criar uma parada de 8 s.

## O que está pronto

- **Ferrovia** — circuitos por pontos (Catmull-Rom centrípeta), rede de nós e trechos, via de passagem e ramal com batente, agulhas bloqueadas enquanto houver trem sobre elas, alinhamento automático pelo calcanhar.
- **Condução** — passo fixo de 1/60 s, tração/arrasto/rampa/freio, ré, emergência com rearme, proteção de fim de via (para a 2 m do batente), parada assistida com espera de 8 s, voltas, 0,5×/1×/2×.
- **Câmeras** — órbita, acompanhar, cabine, vista superior, passagem e bancada, com foco seletivo de miniatura.
- **Oficina** — selecionar/mover/girar/duplicar peças, remodelar e criar circuitos, criar e remover desvios, quatro pincéis de relevo (pontes automáticas sobre água), 12 peças de cenário em série, 50 níveis de desfazer.
- **Arquivos** — salvamento automático em IndexedDB com versão anterior, cópias guardadas, importação validada e exportação em JSON.
- **Mundo** — Serra do Café em dia e entardecer; cartão de operação "Manobra no armazém"; dicas dos primeiros cinco minutos.

## Fora desta entrega

Do plano, ficam para depois: circulação compartilhada com blocos e reservas (T09), mais de um trem por circuito, postes e catenária, as regiões Porto das Marés e Chapada de Pedra, clima, biblioteca com miniaturas e os testes com pessoas e em aparelhos de toque reais. O desempenho foi medido só de forma pontual (ver o medidor em Preferências), não no protocolo de 60 s do plano.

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
| `tests` | Ensaios T01–T08 e T10 do plano (Vitest, sem janela 3D) |

`src/rail`, `src/sim`, `src/world`, `src/editor/ops.ts` e `src/project` não dependem de renderização.

## Assets

- **Modelos** — 21 GLB em `public/models`, gerados pelo Muse a partir dos roteiros em `scripts/muse/*.md` (referências em `art/muse-ref/`). Depois de gerar, rode `python scripts/optimize_models.py`: ele guarda os originais em `generated_models/_raw/`, reduz as texturas e regrava `manifest.json`. Sem um GLB, a peça cai para a versão procedural.
- **Sons** — 18 efeitos em `public/audio`, gerados pelo ElevenLabs com `npm run sons` (lê `ELEVENLABS_API_KEY` do `.env` de `../acrobatic-train`; só gera os arquivos ausentes e consome créditos).
