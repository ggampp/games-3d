# Acrobatic Train (3D)

Jogo 3D de trem acrobático em Three.js integrado com a suíte de ferramentas de decisão ultrarrápidas **TypeSafe Jev (System One)** para agentes de codificação e automação E2E.

## Trens e manobras

Use as setas do menu para escolher uma locomotiva disponível. A garagem mostra os sete modelos. Cyber, Vulcão GT e Aurora X estão liberados desde o início. O Vulcão ganha velocidade mais rápido e o Aurora atinge 89 km/h no infinito. A campanha define o ritmo por fase. O online mantém o Cyber e as manobras automáticas para os dois jogadores.

No infinito, a primeira rampa fica no centro aos 45 m. Antes de saltar, pressione **F** ou toque no seletor de manobra. O giro 360°, o rolamento duplo e o parafuso valem respectivamente 15, 25 e 35 pontos extras ao pousar, antes do multiplicador da locomotiva. No modo automático, entre reto para um mortal ou na diagonal para um rolamento.

## Fases especiais e recursos

**Escolher fase → Especiais** abre Vale dos saltos, Pátio de cobre e Expresso glacial. As três pistas têm recordes próprios, ficam disponíveis desde a primeira partida e não alteram o desbloqueio nem o troféu das nove fases da campanha.

O jogo carrega 23 modelos GLB do Muse em `assets/models`, com texturas WebP. A montagem da via, os volumes de colisão, a suspensão e os movimentos das cancelas e vagões continuam sob controle da simulação. Os modelos repetidos compartilham geometrias e materiais. Para recriar as prévias a partir da cena, use `node scripts/render-routes.js`.

Os efeitos de lançamento, pouso, impacto, coleta, trilhos, cancela, vagão e vitória foram gerados pelo ElevenLabs e são reproduzidos localmente. O sintetizador Web Audio cobre o intervalo até a decodificação. O comando opcional `node --env-file=.env scripts/generate-rail-sounds.js` usa a API e consome créditos apenas para arquivos ausentes. A chave fica no ambiente do Node.

Com Playwright instalado ou `PLAYWRIGHT_MODULE_DIR` configurado, rode `node scripts/test-summit-browser.js` e `node scripts/test-express-browser.js` em sequência para verificar as manobras, a troca de trens, o áudio e a conclusão das pistas extras.

M4 disponível: campanha solo completa de nove fases, com mapa/briefing, desbloqueio e progresso salvo. Fases 1–3 têm barreiras, trilhos rompidos e rampas; fases 4–6 trazem cancelas temporizadas, pórticos de alinhamento e vagões de manutenção cruzando a via; fases 7–9 combinam até duas dessas famílias por encontro, e vencer a 9 concede o troféu da campanha (galeria no mapa). Modo infinito separado, sem efeito no progresso oficial. M5: **corrida online para dois jogadores** (sala por código, servidor autoritativo em `/ws`, adversário como fantasma), sem efeito na campanha, no saldo ou no troféu. A loja preserva compras; seleção durante a corrida equipa na próxima tentativa. Execute `npm start`, `npm test`, `npm run test:browser`, `npm run test:browser:m3`, `npm run test:browser:m4` e `npm run test:browser:m5` (Playwright instalado ou `PLAYWRIGHT_MODULE_DIR` configurado). Veja o [relatório M5](docs/planejamento/VALIDACAO_M5.md), o [relatório M4](docs/planejamento/VALIDACAO_M4.md), o [relatório M3](docs/planejamento/VALIDACAO_M3.md), o [relatório M2](docs/planejamento/VALIDACAO_M2.md) e o [histórico M0/M1](docs/planejamento/VALIDACAO_M0_M1.md).

---

## 🛠️ Suíte de Ferramentas Jev (System One)

O projeto conta com ferramentas automatizadas alimentadas pelo modelo de decisão rápida da TypeSafe AI (`jev-latest`), operando em frações de segundo (< 0.4s) e sem custos de geração contínua de texto:

| Comando | Ferramenta | Descrição |
| :--- | :--- | :--- |
| `npm run jev:guardrail` | **Pre-Edit Guardrail** | Intercepta edições e diffs antes da gravação para garantir cumprimento estrito das regras de arquitetura e segurança (`AGENTS.md`). |
| `npm run jev:review` | **PR Review Gate** | Executa 7 perguntas objetivas (Sim/Não) sobre o diff git para aprovação rápida (*Fast-Pass*) ou escalonamento para revisão sênior. |
| `npm run jev:rerank` | **Fast File Reranker** | Substitui subagentes caros de exploração ranqueando em ~0.3s os arquivos mais relevantes para uma tarefa. |
| `npm run jev:coverage` | **Control Layer (Test Coverage)** | Audita especificações documentadas e verifica se existem testes automatizados cobrindo cada regra. |
| `npm run jev:skills` | **Skill Selection Hook** | Avalia o prompt do usuário contra o catálogo de skills em milissegundos, evitando poluição de contexto. |
| `npm run jev:browser` | **Goal-Driven Browser Action** | Seleciona o próximo elemento a ser clicado no navegador em testes E2E sem necessidade de modelos multimodais lentos. |
| `npm run jev:compact` | **Fast Context Compactor** | Triagem instantânea de histórico de contexto para compactar sessões longas com economia de tokens. |
| `npm run jev:test` | **Suite Completa** | Executa todos os testes e verificações das ferramentas Jev em sequência. |

---

## ⚙️ Configuração e Chaves

1. As dependências oficiais do TypeSafe SDK (`@typesafe-ai/sdk`) já estão instaladas.
2. A chave de API pode ser configurada via variável de ambiente ou arquivo `.env`:
   ```bash
   TYPESAFE_API_KEY=sua_chave_typesafe_aqui
   ```
3. O cliente possui modo de simulação resiliente com retentativas automáticas (`scripts/jev/client.js`).

---

## 🏗️ Diretrizes de Arquitetura (`AGENTS.md`)
O arquivo [`AGENTS.md`](./AGENTS.md) serve como fonte de verdade para o Guardrail do Jev e para o agente de codificação:
- Separação modular de Three.js (`src/core/`, `src/scene/`, `src/entities/`, `src/physics/`, `src/audio/`, `src/ui/`).
- Proibição de mutações diretas no DOM dentro de loops de render/física (60 FPS).
- Descarte limpo de geometrias e materiais WebGL ao descarregar cenas.
- Proteção absoluta de chaves e variáveis sensíveis.
