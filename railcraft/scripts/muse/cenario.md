# Tarefa: gerar modelos 3D de cenário para o jogo "Linha da Serra"

Você está gerando assets para um simulador de ferromodelismo (maquete ferroviária em miniatura) ambientado
numa região cafeeira serrana do Brasil dos anos 1930–50. Use SOMENTE as ferramentas `muse.image_generation`
e `muse.asset_generation` e cópias de arquivo. NÃO edite código, NÃO rode git, NÃO crie nem altere nada fora
de `generated_images/`, `generated_models/`, `public/models/` e `art/muse-ref/`.

## Fluxo por asset

1. Gere UMA imagem de referência com `muse.image_generation` usando o prompt indicado abaixo + o sufixo de estilo.
2. Envie a imagem para `muse.asset_generation` (operation `generate`, format `glb`, variant `pro`,
   `target_face_count` indicado). Dispare os jobs de todos os assets antes de ficar esperando: gere as imagens
   e submeta cada job assim que a imagem ficar pronta, depois consulte `status` e faça `download`.
3. Copie o GLB final para `public/models/<id>.glb` (crie a pasta se faltar). Copie também a imagem de referência
   para `art/muse-ref/<id>.png` (ou a extensão original).
4. Se um asset falhar duas vezes, pule-o e siga para o próximo.
5. Ao terminar, escreva `public/models/manifest-cenario.json` com
   `{"assets":[{"id":"...","file":"<id>.glb","ok":true|false,"nota":"..."}]}` e responda com um resumo curto.

## Sufixo de estilo (acrescente a todos os prompts)

"single isolated object, centered, full object in frame, three-quarter view from slightly above, plain pure white
background, no ground, no cast shadow on background, no text, no people, stylized hand-painted model-railway
miniature (HO-scale diorama piece), clean readable shapes, matte paint, soft even studio lighting, warm palette:
cream plaster walls, terracotta ceramic roof tiles, petrol-teal enamel trim, light wood"

## Assets (id · target_face_count · prompt)

1. `estacao` · 30000 · small Brazilian countryside railway station building from the 1930s, single storey,
   cream plaster walls, terracotta tiled gable roof with a long platform canopy on carved wooden posts on one
   long side, petrol-teal doors and window frames, a small clock on the gable, low stone platform base
2. `armazem` · 24000 · long coffee warehouse (goods shed) beside a railway, brick lower walls and cream plaster,
   terracotta gable roof, big sliding wooden doors painted petrol-teal, small loading dock with a few burlap coffee sacks
3. `casa` · 16000 · small Brazilian farmhouse cottage, cream walls, terracotta hip roof, teal shutters, tiny porch
4. `caixa_dagua` · 14000 · railway water tower for steam locomotives: cylindrical riveted iron tank on a tall
   brick-and-timber trestle, spout arm, tank painted wine red
5. `arvore` · 9000 · broad-crowned tropical shade tree with a thick trunk and wide rounded dense green canopy
6. `araucaria` · 9000 · Araucaria angustifolia (Paraná pine) tree, tall bare straight trunk with candelabra-shaped
   umbrella crown of dark green branches at the top
7. `arbusto` · 5000 · rounded coffee bush with glossy green leaves and small red coffee cherries
8. `rocha` · 4000 · weathered granite boulder cluster with a little moss
9. `cerca` · 5000 · one straight segment of rustic wooden ranch fence, three posts and two horizontal rails
10. `poste` · 5000 · old wooden telegraph / lamp pole with crossarm, ceramic insulators and a small enamel lamp shade
11. `banco` · 5000 · station platform bench, cast-iron sides painted petrol-teal with light wood slats
12. `placa` · 5000 · railway station name sign: blank petrol-teal enamel plate with cream border on two short
    wooden posts (no lettering at all)
