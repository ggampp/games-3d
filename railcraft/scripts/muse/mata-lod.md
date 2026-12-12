# Tarefa: versões leves (LOD) da vegetação para a mata instanciada de "Linha da Serra"

O jogo desenha centenas de cópias destas quatro peças, então precisamos de malhas MUITO leves.
Use SOMENTE `muse.image_generation`, `muse.asset_generation` e cópias de arquivo. NÃO edite código, NÃO rode
git, NÃO altere nada fora de `generated_images/`, `generated_models/`, `public/models/` e `art/muse-ref/`.

## Fluxo

1. Para cada peça, gere UMA imagem nova com `muse.image_generation`, passando a referência existente em
   `image_paths` e o prompt indicado + o sufixo de estilo. O objetivo é a mesma peça, com as mesmas cores, mas
   de formas simples e SEM base, SEM caixa de plantio, SEM muro, SEM chão.
2. Envie cada imagem para `muse.asset_generation` (operation `generate`, format `glb`, variant `nano` se
   disponível — senão `pro` —, com o `target_face_count` indicado). Submeta os quatro jobs antes de esperar;
   depois consulte `status`, faça `download` e copie o GLB para o destino.
3. Responda com um resumo curto: para cada arquivo, o número de faces obtido e o tamanho.

## Sufixo de estilo

"single isolated object, centered, whole object in frame, three-quarter view from slightly above, plain pure
white background, no ground, no base, no pedestal, no cast shadow, no text, chunky low-poly stylized
model-railway miniature with big simple faceted shapes, matte paint, soft even studio lighting"

## Peças

| referência (`image_paths`) | prompt | target_face_count | destino |
|---|---|---|---|
| `art/muse-ref/arvore.*` | the same broad-crowned shade tree: thick short trunk and a wide rounded canopy made of a few big faceted leaf clumps in two greens | 1400 | `public/models/arvore_lod.glb` |
| `art/muse-ref/araucaria.*` | the same Araucaria (Paraná pine): tall bare straight trunk with a flat candelabra umbrella crown of a few faceted dark green tiers at the very top | 1400 | `public/models/araucaria_lod.glb` |
| `art/muse-ref/arbusto.*` | the same rounded coffee bush: one faceted dark green rounded shrub with a few red cherries, growing straight from nothing | 500 | `public/models/arbusto_lod.glb` |
| `art/muse-ref/rocha.*` | the same weathered granite boulder cluster: two or three faceted grey rocks with a touch of moss | 400 | `public/models/rocha_lod.glb` |
