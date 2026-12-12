# Tarefa: gerar o modelo 3D de um automóvel de cenário para o jogo "Linha da Serra"

Peça de cenário de um simulador de ferromodelismo (maquete em miniatura, região cafeeira do Brasil, anos 1940).
O veículo é ORIGINAL: nada de marcas, logotipos, placas com texto ou números. Use SOMENTE as ferramentas
`muse.image_generation` e `muse.asset_generation` e cópias de arquivo. NÃO edite código, NÃO rode git, NÃO crie
nem altere nada fora de `generated_images/`, `generated_models/`, `public/models/` e `art/muse-ref/`.

1. Gere UMA imagem com `muse.image_generation` usando este prompt:

   "single isolated vintage 1940s four-door sedan car, generic fictional design, rounded fenders and running
   boards, wine-red body with cream roof, black tyres with cream hubcaps, chrome bumpers, complete with four
   wheels, NO road, NO ground, NO base, NO pedestal, centered, whole car in frame, three-quarter view from the
   front-left and slightly above, plain pure white background, no cast shadow, no text, no logos, no licence
   plate text, no people, stylized hand-painted model-railway miniature (HO-scale die-cast car), clean readable
   shapes, satin paint, soft even studio lighting"

2. Envie a imagem para `muse.asset_generation` (operation `generate`, format `glb`, variant `pro`,
   `target_face_count` 6000). Consulte `status` até terminar e faça `download`.
3. Copie o GLB final para `public/models/carro.glb` e a imagem de referência para `art/muse-ref/carro.png`
   (ou a extensão original).
4. Se falhar duas vezes, pare e explique. Ao terminar, responda com um resumo curto (faces e tamanho do arquivo).
