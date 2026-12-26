# Splinter

Playground FPS de destruição voxel (Three.js + Rapier). Uma vila do velho oeste
inteira em voxels de 8 cm: saloon, capela com sino, caixa d'água, moinho que
gira, banco com cofre, estábulo, loja, cadeia, torre de vigia, vagão nos trilhos.
Cinco armas, personagem que anda, corre, pula e agacha, física de verdade nas
portas, correntes e no que cai.

Planos: [`GAME_PLAN.md`](./GAME_PLAN.md) (origem) e
[`GAMEPLAY_PLAN.md`](./GAMEPLAY_PLAN.md) (v2, movimento + estruturas + voxels
menores).

```bash
npm install && npm run dev
npm test
npm run build
```

## Controles

| Desktop | Toque | Gamepad |
|---|---|---|
| WASD anda · Shift corre · Espaço pula · Ctrl/C agacha | joystick anda · PULO | analógico esq. · A pula · L3 corre · LT agacha |
| mouse mira · clique atira · 1–8 troca arma · R recarrega | arrasta para mirar · FOGO · RECARGA · barra | analógico dir. · RT atira · LB/RB arma · X recarrega |
| E usa (sino, poço, empurrar) · Q ou botão direito detona | USAR · BOOM | Y usa · B detona |
| B liga/desliga bandidos · L hora do dia · P pós-processamento · T modo · Backspace reconstrói · M som · Esc pausa | botões no topo | |

## Armas

1 revólver · 2 escopeta · 3 rifle · 4 dinamite · 5 laser (acende madeira e feno; superaquece) ·
6 metralhadora Gatling (segure: os canos giram e disparam em rajada) · 7 gancho (puxa objetos soltos ou você até a parede) ·
8 detonador (bananas remotas; Q explode tudo).

Munição limitada nas armas 1–4, 6 e 8: caixas douradas espalhadas pela vila repõem 50% e reaparecem.

## Bandidos

Ondas de bandidos chegam pelas bordas da vila (B desliga). Pistoleiros param
para mirar — o cano brilha antes do tiro —, dinamiteiros (camisa vermelha, a
partir da onda 2) arremessam bananas de dinamite, e o grandalhão de escopeta
(onda 3+) avança para o corpo a corpo. Eles desviam de paredes, se escondem
atrás do cenário e as balas perdidas lascam os voxels. Tiro na cabeça vale
×2,2 de dano; o laser põe fogo neles, o gancho puxa e a
dinamite (inclusive a deles) explode quem estiver perto. Quando morrem, viram
pedaços com física e às vezes deixam tônico (+35 de vida) ou munição.

O jogador tem 100 de vida, que volta sozinha depois de 5 s sem levar dano. Ao
cair, volta ao início e a onda recomeça.

## Objetos destrutíveis

Barris de pólvora vermelhos explodem ao serem atingidos ou queimados (e
detonam os vizinhos em cadeia — há alguns perto da caixa d'água, do saloon e
do estábulo). Também há caixotes empilhados, garrafas em trilhos de cerca,
carroça de feno, barris d'água, bebedouro, torre de vigia, casinha, varal,
tumbleweeds ao vento e, fora da vila, cactos, pedras e árvores secas.

## Modos

T alterna entre modo livre e cinco contratos (derrubar 3 prédios, tombar a caixa d'água, soltar o sino,
queimar o estábulo, derrubar o moinho) com tempo e recorde local. Alvos de galeria sobem e descem
atrás das cercas e valem 50 pontos; o que cai sem tiro direto (reação em cadeia) vale o dobro.

## Assets gerados

- SFX: `python scripts/generate_assets.py audio` (ElevenLabs sound generation, `ELEVENLABS_API_KEY`).
- Texturas: `python scripts/generate_assets.py textures` (Fal `flux/schnell`, `FAL_KEY`); o script dobra em espelho para ficarem contínuas.
- Braços do jogador e bandidos: modelos articulados em código (GLB gerado é malha estática, sem
  esqueleto). Os braços (`src/render/player-arms.ts`) têm ombro–cotovelo–punho e dedos em três
  segmentos que seguram, puxam o gatilho e abrem na recarga; os bandidos
  (`src/game/enemies.ts`) têm quadril/joelho e ombro/cotovelo com ciclo de marcha, mira,
  coice, arremesso e pânico em chamas, e continuam virando pedaços com física ao morrer.
- Armas: modelos 3D gerados a partir das imagens de referência em `weapon-concepts/`, otimizados
  por `python scripts/optimize_weapon_glbs.py` para `public/assets/models/weapons/` (0,3–1,6 MB
  cada) e carregados por `src/render/weapon-glb.ts`, que encaixa cada GLB no volume do modelo
  voxel homônimo. Os modelos voxel de `src/render/weapon-models.ts` (grade de 1,5 cm, com peças
  móveis) continuam como fallback enquanto o GLB carrega ou se ele falhar; como o GLB é uma
  malha estática única, telha/alavanca/canos/pistão não se mexem nele — recuo, bombeamento das
  mãos e demais animações do viewmodel seguem iguais. Os GLBs brutos do gerador ficam em
  `generated_models/` (fora do runtime) e os antigos da Fal em `legacy-models/`.

O runtime só lê arquivos locais em `public/assets/`; sem chave nenhuma o jogo
roda com texturas procedurais e sem os sons novos.
