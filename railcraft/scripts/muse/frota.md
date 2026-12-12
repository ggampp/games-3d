# Tarefa: gerar modelos 3D do material rodante do jogo "Linha da Serra"

Você está gerando assets para um simulador de ferromodelismo (maquete ferroviária em miniatura). Os veículos são
ORIGINAIS: nada de logotipos, nomes de ferrovias reais, números de série reais ou texto. Use SOMENTE as
ferramentas `muse.image_generation` e `muse.asset_generation` e cópias de arquivo. NÃO edite código, NÃO rode
git, NÃO crie nem altere nada fora de `generated_images/`, `generated_models/`, `public/models/` e `art/muse-ref/`.

## Fluxo por asset

1. Gere UMA imagem de referência com `muse.image_generation` usando o prompt indicado abaixo + o sufixo de estilo.
2. Envie a imagem para `muse.asset_generation` (operation `generate`, format `glb`, variant `pro`,
   `target_face_count` indicado). Submeta todos os jobs antes de esperar; depois consulte `status` e faça `download`.
3. Copie o GLB final para `public/models/<id>.glb` (crie a pasta se faltar) e a imagem de referência para
   `art/muse-ref/<id>.png` (ou a extensão original).
4. Se um asset falhar duas vezes, pule-o e siga para o próximo.
5. Ao terminar, escreva `public/models/manifest-frota.json` com
   `{"assets":[{"id":"...","file":"<id>.glb","ok":true|false,"nota":"..."}]}` e responda com um resumo curto.

## Sufixo de estilo (acrescente a todos os prompts)

"single isolated railway vehicle, perfectly straight, complete with bogies and wheels, uncoupled, NO track, NO
rails, NO ground, centered, whole vehicle in frame, three-quarter view from the front-left and slightly above,
plain pure white background, no cast shadow, no text, no logos, no numbers, no people, stylized hand-painted
model-railway miniature (HO-scale model train), clean readable shapes, satin paint, soft even studio lighting"

## Assets (id · target_face_count · prompt)

1. `locomotiva` · 40000 · fictional 1950s diesel-electric hood locomotive (four-axle road switcher with a single
   cab near one end and a long hood), livery: cream upper body, wine-red lower band and roof, thin gold pinstripe,
   black bogies, round headlight on the nose, small horn on the cab roof
2. `locomotiva_vapor` · 40000 · fictional small steam tank locomotive (2-6-2 side-tank engine, no tender), dark
   petrol-teal boiler and side tanks with brass dome and wine-red wheels, black smokebox and chimney, wooden cab
3. `carro_passageiros` · 30000 · vintage passenger coach on two bogies, livery matching: cream upper body with a row
   of windows, wine-red lower band, dark grey arched roof, end vestibule doors
4. `vagao_fechado` · 20000 · wooden boxcar (covered freight wagon) on two bogies, plank sides painted oxide wine-red,
   sliding central door, grey roof
5. `vagao_gondola` · 20000 · open gondola freight wagon on two bogies, petrol-teal steel sides, loaded with
   stacked burlap coffee sacks
