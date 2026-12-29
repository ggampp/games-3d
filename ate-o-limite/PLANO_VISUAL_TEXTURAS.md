# Plano de Evolução Visual: Texturas e Sombreamento Estilizado

> **Projeto:** Até o Limite  
> **Objetivo:** Elevar o visual do ambiente para um estilo de **ilustração / desenho estilizado de alta qualidade** (referências: *Art of Rally*, *Circuit Superstars*, *Horizon Chase*, *Sable*), mantendo rigorosamente a meta de **60 FPS (≤ 16,7 ms/quadro) em 1080p na Intel UHD 770**.

---

## 1. Diagnóstico da Arquitetura Atual

O jogo já possui uma base de renderização muito bem otimizada em Three.js (`0.188`) + WebGL:

| Componente | Arquivo | Como funciona hoje | Custo / Limite atual |
|---|---|---|---|
| **Palco e Luz** | `src/render/palco.ts` | 1 `DirectionalLight` com shadow map `1536×1536` que acompanha a câmera + 1 `HemisphereLight` + céu em `ShaderMaterial` + `PMREM` para reflexo dos carros + `ACESFilmicToneMapping`. | Sombra do sol: ~3 ms. Quadro total: **11,3–13,3 ms**. |
| **Montagem da Cidade** | `src/render/fabrica.ts`, `src/render/fabrica.worker.ts`, `src/render/blocos.ts` | Geometria procedural gerada em **Web Worker** em quarteirões de `384 m`, mesclada em até 3 malhas por bloco (`solo`, `pred`, `luz`) com `vertexColors`, atributo `camada` e `pesos` (splatting de 4 canais). | **94–127 draw calls** (teto: 300) e **334k–398k triângulos** (teto: 400k). |
| **Texturas do Ambiente** | `src/render/texturas.ts`, `src/render/camadas.ts`, `scripts/prepara_texturas.py` | 2 `DataArrayTexture` (`Texture2DArray`): `public/texturas/chao.webp` (`512×512 × 9`) e `public/texturas/fachadas.webp` (`1024×1024 × 5`), injetadas via `onBeforeCompile` em `MeshLambertMaterial`. | **~0,7 ms** no quadro inteiro. |
| **Objetos e Água** | `src/render/cidadeMalha.ts` | Objetos destrutíveis (postes, árvores, palmeiras, quiosques, containers, placas, muretas) via `InstancedMesh` compartilhando o material `mat` do chão. Água em `ShaderMaterial` próprio. | Reaproveita o mesmo material do chão (baixo custo de troca de estado). |
| **Carros** | `src/render/carros.ts` | `MeshStandardMaterial` com `onBeforeCompile` (amassado com transição para facetas, `roughness`/`metalness` por vértice), `InstancedMesh` no trânsito, vulto invisível para sombra e mancha radial de contato sob o carro. | Visual já bem resolvido; destaca-se muito mais que o cenário. |

### Por que o ambiente ainda parece “liso” ou “chapado” em vários trechos

1. **Texturas originais com luz totalmente uniforme:** Conforme `originais/texturas/roteiro.md`, todas as 14 texturas atuais foram geradas com iluminação perfeitamente plana e contraste muito baixo. Sem sombras internas (oclusão sob sacadas, toldos, molduras de janelas e juntas de calçada), os prédios parecem caixas revestidas com adesivo.
2. **Muitos elementos em `camada = 0` (cor sólida):** Telhados, árvores, palmeiras, rampas, muretas, containers, quiosques, postes e marcos históricos usam apenas cor plana por vértice, sem textura e sem gradiente de altura.
3. **Iluminação `MeshLambertMaterial` puramente linear:** A transição luz→sombra é linear e cinzenta. Em jogos estilizados de alto nível, a sombra tem **cor própria** (ex.: azul/violeta suave no fim de tarde) e a transição tem faixas mais definidas, dando cara de ilustração.
4. **Falta de oclusão de contato (*Contact AO*) no cenário:** Onde prédios, pilares, árvores e muretas encostam no chão, não há escurecimento gradual na base. Quando a sombra dinâmica do sol não alcança (ou é desligada no modo baixo), os elementos parecem “flutuar”.

---

## 2. Pesquisa: Como montar texturas com sombreamento leve em jogos 3D de carro

Em jogos 3D de corrida para WebGL/navegador com estética estilizada (“desenho elevado”), a regra de ouro é **mover o custo da iluminação complexa do tempo de execução (GPU) para a textura e para o vértice (tempo de autoria / Worker)**.

### Técnicas recomendadas (alto impacto, custo mínimo)

1. **Sombreamento “assado” (*Baked AO + Cavity + Edge Highlights*) direto no Albedo (`0 ms` na GPU)**
   * Em vez de usar `normalMap` ou `roughnessMap`, pinta-se o volume diretamente na imagem 2D:
     * **Ambient Occlusion (AO):** sombras suaves e densas em reentrâncias (debaixo de sacadas, sob toldos de lojas, nos cantos das molduras de janela, nas juntas das pedras).
     * **Edge Highlights:** pequenos filetes mais claros nas quinas superiores (borda superior da sacada, parapeito, topo do meio-fio).
     * **Gradiente direcional leve:** escurecer sutilmente a parte inferior de cada andar ou painel cria sensação imediata de profundidade sem adicionar um único polígono.
2. **Vertex Color AO e Gradiente Vertical (`0 ms` na GPU)**
   * Como `src/render/blocos.ts` já envia `color` por vértice a partir do Web Worker, multiplicar a cor dos vértices inferiores de caixas, cilindros e esferas por um fator de sombra (ex.: `0.78–0.85` na base, `1.0` no topo, com leve deslocamento de matiz para frio) ancora prédios, árvores, pilares e muretas no solo de forma gratuita.
3. **Sombreamento Estilizado (*Soft Cel / Stylized Ramp* + *Rim Light*) no `onBeforeCompile` (`~0,1–0,2 ms`)**
   * Mantendo `MeshLambertMaterial` (muito mais leve que `MeshStandardMaterial`), intercepta-se o resultado da luz no fragment shader para:
     * **Quantização suave (Soft Toon / Half-Lambert):** cria 2 a 3 bandas macias de luz/meio-tom/sombra, evitando tanto o aspecto “plástico/cinza” do Lambert puro quanto o aspecto “cartum duro demais” do `MeshToonMaterial` padrão.
     * **Sombra colorida por clima:** mistura a região sombreada com uma cor fria/quente harmonizada com o céu (`tarde`, `dia`, `noite`, `neblina`).
     * **Rim Light (Fresnel sutil):** uma borda fina iluminada na silhueta voltada para o sol/céu destaca prédios, árvores e morros contra o horizonte sem custo de pós-processamento.
4. **Expansão da `DataArrayTexture` / Trim Sheets (`0` draw calls extras)**
   * Como o jogo já usa `sampler2DArray`, adicionar novas camadas na pilha `chao.webp` (telhas/lajes, metal corrugado de containers, folhagem pincelada para copas de árvores, faixa de concreto/rampa) elimina quase todo o visual de “bloco sem textura” mantendo **exatamente o mesmo número de draw calls**.
5. **Anti-tiling procedural barato em `vMundo.xz` (`~0,05 ms`)**
   * Em retas longas (Ponte, Aterro, orla), texturas quadradas repetidas criam padrão visível. Uma modulação de baixa frequência baseada em `sin`/`cos` de `vMundo.xz` (variação de ±6% de brilho/tom) quebra a repetição no asfalto, na grama e na areia sem leituras extras de textura.

### O que **NÃO** fazer (armadilhas de performance na Intel UHD 770)

* **Não adicionar `normalMap`, `roughnessMap` ou `aoMap` separados na cidade:** dobram/triplicam a largura de banda de textura e, em alta velocidade (200–320 km/h), detalhes finos viram *aliasing*/ruído.
* **Não migrar a cidade para `MeshStandardMaterial`:** PBR completo em 400 mil triângulos estouraria o orçamento de 16,7 ms na GPU integrada.
* **Não usar pós-processamento pesado (SSAO, Outline pass full-screen, Bloom multi-pass):** consomem facilmente 4–6 ms em 1080p na UHD 770.
* **Não adicionar luzes dinâmicas (`PointLight`/`SpotLight`) extras:** cada luz ativa multiplica o custo do loop de iluminação em todos os pixels.

---

## 3. Detalhamento Técnico do Desenvolvimento

A implementação é dividida em **4 etapas independentes**, ordenadas do maior retorno visual imediato (e menor risco) para o refinamento completo.

---

### Etapa 1 — Vertex Color AO e Gradiente Vertical (`0 ms` na GPU)

**Arquivos:** `src/render/blocos.ts`, `src/render/fabrica.ts`, `src/render/cidadeMalha.ts`

#### 1.1. Evolução de `Blocos` (`src/render/blocos.ts`)
Adicionar suporte a cores distintas entre base e topo nos métodos geométricos, mantendo compatibilidade total com todas as chamadas atuais:

* **`quadGrad(a, b, c, d, corBase, corTopo, uv?)`** (ou sobrecarregar `quad` para aceitar um par `[corBase, corTopo]`):
  * Vértices `a, b` (base) recebem `corBase`; vértices `c, d` (topo) recebem `corTopo`.
* **`caixa(..., aoBase = 1)`:**
  * Nas 4 faces laterais, aplicar `corBase = cor * aoBase` nos vértices em `y` e `corTopo = cor` nos vértices em `y + h`.
  * Valores recomendados:
    * Prédios (corpo principal): `aoBase = 0.80` (sombra suave junto à marquise/térreo).
    * Térreo / lojas / pilares da ponte / muretas / marcos: `aoBase = 0.76`.
    * Casas baixas: `aoBase = 0.82`.
* **`cilindro(..., aoBase = 0.78, aoTopo = 1.04)`:**
  * Troncos de árvores/palmeiras, postes, torres e colunas ficam automaticamente mais escuros na base e levemente mais claros no topo.
* **`bola(..., aoBase = 0.72, aoTopo = 1.08)`:**
  * Interpola a cor do vértice conforme a altura relativa `j / m` da esfera (de `0` na base até `1` no topo).
  * Isso dá **volume de ilustração imediato** às copas das árvores (`arvore`) e cúpulas (`igreja`) sem custo adicional de renderização.

#### 1.2. Oclusão de contato nas ruas (`src/render/fabrica.ts`)
* Em `ruas()` e `saias()`:
  * Na faixa externa do asfalto ou nas saias laterais (`saias()`), escurecer os vértices inferiores que encontram o terreno (`aoBase = 0.78`), eliminando a linha dura entre rua e chão.
  * Nas calçadas (`fita`), aplicar um leve escurecimento na borda do meio-fio (opcionalmente já embutido na textura `calcada_pedra` / `calcada_onda`).

---

### Etapa 2 — Shader Estilizado, Sombra Colorida e Anti-Tiling (`~0,15 ms` na GPU)

**Arquivos:** `src/render/texturas.ts`, `src/render/palco.ts`, `src/render/cidadeMalha.ts`

#### 2.1. Uniforms de estilo por clima (`src/render/texturas.ts` e `src/render/palco.ts`)
Criar um bloco compartilhado `uEstilo` injetado tanto em `texturizaChao` quanto em `texturizaPredio`:

```ts
const uEstilo = {
  corSombra: { value: new THREE.Color(0x5b6ea8) }, // sombra fria na tarde/dia
  forcaSombra: { value: 0.28 },                    // intensidade da tinta na sombra
  corRim: { value: new THREE.Color(0xffe6b8) },    // brilho de borda do sol
  forcaRim: { value: 0.22 },
  dirSol: { value: new THREE.Vector3(0.62, 0.88, 0.46).normalize() },
};
```

Em `Palco.muda(c: Clima)` (`src/render/palco.ts`), atualizar `uEstilo` conforme o clima:
* **`tarde`:** `corSombra = 0x5c5b9e` (azul-violeta), `corRim = 0xffd28f`, `forcaRim = 0.26` (contraste quente/frio estilo ilustração).
* **`dia`:** `corSombra = 0x5c85b8` (azul-céu), `corRim = 0xfff8e6`, `forcaRim = 0.18`.
* **`noite`:** `corSombra = 0x162142`, `corRim = 0x7aa2ff`, `forcaRim = 0.16`.
* **`neblina`:** `corSombra = 0x7e8f96`, `corRim = 0xdce4e6`, `forcaRim = 0.08`.

#### 2.2. Rampa estilizada (*Soft Cel*) + *Rim Light* no fragment shader
Nos materiais `MeshLambertMaterial` (`texturizaChao` e `texturizaPredio`), passar `vNormalMundo` (ou usar `normal` em view-space já disponível no chunk do Three.js) e injetar no final da iluminação (`#include <lights_fragment_end>`):

```glsl
// 1. Soft Cel / Rampa estilizada sobre a luz direta do sol
// Suaviza o Lambert em bandas macias, mantendo o aspecto de pintura e não de plástico
float lum = dot(reflectedLight.directDiffuse, vec3(0.299, 0.587, 0.114));
float banda = mix(smoothstep(0.05, 0.45, lum), smoothstep(0.45, 0.85, lum), 0.35);
float fator = mix(0.65, 1.12, banda);
reflectedLight.directDiffuse *= mix(1.0, fator / max(lum, 0.001), 0.35);

// 2. Sombra colorida (evita sombra cinza morta)
float naSombra = 1.0 - smoothstep(0.08, 0.55, lum);
reflectedLight.indirectDiffuse = mix(
  reflectedLight.indirectDiffuse,
  reflectedLight.indirectDiffuse * corSombra * 1.45,
  naSombra * forcaSombra
);

// 3. Rim light discreto (destaca silhuetas de prédios, árvores e morros)
vec3 viewDir = normalize(vViewPosition);
float fresnel = pow(1.0 - saturate(dot(normalize(normal), viewDir)), 3.0);
float ladoSol = saturate(dot(normalize(normal), normalize((viewMatrix * vec4(dirSol, 0.0)).xyz)) * 0.5 + 0.5);
reflectedLight.directDiffuse += corRim * fresnel * ladoSol * forcaRim * diffuseColor.rgb;
```

> **Nota de calibragem:** os pesos (`0.35`, `forcaSombra`, `forcaRim`) devem ser ajustados visualmente nas capturas de `fotos_cidade.mjs` nos 4 climas para não estourar no `ACESFilmicToneMapping` nem escurecer demais a pista.

#### 2.3. Anti-tiling leve no chão (`src/render/texturas.ts`)
No trecho do `texturizaChao` para `k == 1` (asfalto) e `k == 4` (terreno):

```glsl
// Onda barata em coordenadas de mundo: quebra repetição em retas longas sem texture fetch extra
float macro = 0.94 + 0.06 * sin(w.x * 0.037 + sin(w.y * 0.029)) * cos(w.y * 0.041 - w.x * 0.019);
diffuseColor.rgb *= macro;
```

---

### Etapa 3 — Upgrade das Texturas com Sombreamento Assado (`0 ms` na GPU)

**Arquivos:** `originais/texturas/roteiro.md`, `scripts/prepara_texturas.py`, `src/render/camadas.ts`, `src/render/texturas.ts`

#### 3.1. Nova diretriz de estilo para `originais/texturas/roteiro.md`
Trocar a instrução atual de *"luz uniforme, muito baixo contraste"* por uma diretriz de **ilustração estilizada com sombreamento assado**:

> *Estilo comum:* pintura digital estilizada limpa (referência: *Art of Rally*, *Studio Ghibli* arquitetônico, *Overwatch/TF2* simplificado), pinceladas legíveis e formas claras de longe, **com oclusão de ambiente (AO) e sombras de relevo suavemente pintadas de cima para baixo** (luz vinda do alto, ~70°), realces sutis nas quinas superiores, paleta vibrante mas controlada, **sem fotorrealismo**, sem ruído granulado fino, sem texto/logos, perfeitamente *seamless* (ladrilho sem emenda).

#### 3.2. Melhorias específicas por textura existente

| Textura | O que mudar na arte para ganhar volume ("desenho elevado") |
|---|---|
| `fachada_a.png` (residencial) | Pintar **sombra projetada curta sob cada sacada e sob os parapeitos**; profundidade escura atrás do vidro com reflexo diagonal estilizado em 2 tons; borda superior da sacada mais clara (highlight). |
| `fachada_b.png` (comercial) | Brises verticais com **sombra lateral suave assada** de um lado e filete claro do outro; reflexo estilizado de céu em faixas diagonais no vidro; junta horizontal sombreada entre andares. |
| `fachada_c.png` (colonial) | Molduras dos arcos com **AO interno** e sombra sob o peitoril; venezianas com textura de ripas pintadas e profundidade entre as folhas. |
| `fachada_d.png` (modernista) | Cobogós com **interior sombreado profundo** (dá sensação real de vazado 3D); painéis coloridos recuados com sombra fina no topo de cada módulo. |
| `lojas.png` (térreo) | **Sombra projetada marcante embaixo dos toldos listrados** sobre as vitrines; interior de vitrine com gradiente quente/escuro; rodapé levemente sombreado junto à calçada. |
| `asfalto.png` | Manter baixo ruído de alta frequência (para não cintilar), mas adicionar **variação tonal em pinceladas largas**, pequenas trincas com borda levemente iluminada e sulcos sutis. |
| `calcada_pedra.png` | Juntas entre placas com **AO mais definido** + leve chanfro claro em uma borda de cada laje (simula relevo sem `normalMap`). |
| `calcada_onda.png` | Pedras portuguesas com leve variação de valor entre pedrinhas e sombreamento sutil nas juntas para parecer mosaico pintado à mão, não vetor chapado. |
| `grama.png` / `mata.png` | Tufos e copas com **sombreamento de baixo para cima** (base da moita em verde-azulado escuro, topo em verde-amarelado iluminado) — cria sensação de volume imediata nos morros. |
| `rocha.png` / `concreto.png` | Planos facetados pintados com luz vinda de cima (topo quente/claro, fendas e base em cinza-azulado escuro); no concreto, juntas de fôrma com sombra fina e escorridos verticais suaves. |
| `areia.png` | Ondulações de vento com lado iluminado quente e lado sombreado levemente mais frio/dourado. |

#### 3.3. Novas camadas na pilha `chao.webp` (`0` draw calls extras)
Expandir `chao.webp` de **9 para 13 camadas** (`512×512` cada — adiciona apenas ~80 KB em WebP e ~4 MB em VRAM, com **0 draw calls extras**):

| Camada (`camadas.ts`) | Índice na pilha | Onde aplicar (`fabrica.ts` / `cidadeMalha.ts`) | Descrição da textura |
|---|---|---|---|
| `TELHA = 7` | `9` | Telhados de casas baixas e prédios estilo 2 | Telhas cerâmicas coloniais estilizadas com sombra sob cada fileira de telhas. |
| `LAJE = 8` | `10` | Topos de prédios modernos, garagens, plataformas | Laje impermeabilizada com juntas, marcas suaves de água e borda de platibanda. |
| `CONTAINER = 9` | `11` | `conteiner` em `cidadeMalha.ts` e carga do guindaste | Chapa metálica corrugada vertical com sombras assadas entre as dobras (multiplicada pela cor da instância!). |
| `FOLHA = 10` | `12` | Copas de `arvore` e folhas de `palmeira` | Pinceladas largas de folhagem estilizada com sombra interna (multiplicada pela cor do vértice + gradiente vertical da Etapa 1). |

**Ajustes necessários no código para as 4 novas camadas:**
1. `scripts/prepara_texturas.py`: incluir `('telha', 'laje', 'container', 'folha')` na lista de `chao.webp`.
2. `src/render/camadas.ts`: exportar `TELHA = 7, LAJE = 8, CONTAINER = 9, FOLHA = 10`.
3. `src/render/texturas.ts`:
   * Atualizar `pilha(base + 'chao.webp', 512, 13)` e o tamanho do array `media` para `13`.
   * Adicionar os ramos `k == 7..10` no fragment shader de `texturizaChao` (usando projeção planar `w` para telhado/laje e triplanar simples ou `vTx` para container e folhagem).
4. `src/render/fabrica.ts` e `src/render/cidadeMalha.ts`: setar `b.camada = TELHA | LAJE | CONTAINER | FOLHA` ao gerar telhados, containers e árvores.

---

### Etapa 4 — Coerência Visual entre Climas, Carros e Cenário

**Arquivos:** `src/render/palco.ts`, `src/render/cidadeMalha.ts`

1. **Ajuste de `HemisphereLight` e `fog`:** Com o AO por vértice e a sombra colorida no shader, calibrar `amb.intensity` em `CLIMAS` (`palco.ts`) para manter a pista limpa e legível a 300 km/h (respeitando a regra do `GAME_PLAN.md`: *"do carro até o horizonte, a pista é sempre a área mais limpa da tela"*).
2. **Harmonia carros × cidade:** Os carros usam `MeshStandardMaterial` com reflexo do céu (`PMREM`), o que já os destaca naturalmente do cenário fosco/estilizado. Vale apenas verificar se a saturação das fachadas novas não compete com os rivais; se competir, reduzir `1.08` em `diffuseColor.rgb * 1.08` (`texturas.ts`, linha 78) para `0.98–1.02`.
3. **Modo qualidade baixa (sem sombra dinâmica):** Com o Vertex AO (Etapa 1) + Baked AO nas texturas (Etapa 3), o modo `baixa` (que desliga `sol.castShadow`) passará a ficar muito mais bonito e coerente, ganhando os ~3 ms da sombra sem perder sensação de profundidade.

---

## 4. Impacto Estimado no Orçamento de Performance

| Etapa | Draw Calls extras | Memória VRAM extra | Custo estimado (Intel UHD 770, 1080p) | Impacto Visual |
|---|---|---|---|---|
| **Etapa 1:** Vertex Color AO + Gradiente | `0` | `0 MB` | **0,00 ms** | Alto (ancora tudo no chão e dá volume a árvores/prédios) |
| **Etapa 2:** Shader Soft Cel + Rim + Anti-tiling | `0` | `0 MB` | **+0,15 a 0,25 ms** | Muito alto (identidade de ilustração / desenho elevado) |
| **Etapa 3a:** Refazer 14 texturas com Baked AO | `0` | `0 MB` | **0,00 ms** | Muito alto (fachadas, lojas e calçadas ganham profundidade real) |
| **Etapa 3b:** +4 camadas em `chao.webp` | `0` | `~4 MB` (mipmaps) | **~0,05 ms** | Alto (telhados, containers e árvores deixam de ser lisos) |
| **Total estimado** | **`0`** | **`~4 MB`** | **`+0,20 a 0,30 ms`** | **Transformação visual completa mantendo ~12–13,6 ms (< 16,7 ms)** |

---

## 5. Checklist de Validação e Testes

Após cada etapa, validar usando a suíte já existente no repositório:

1. **Compilação e testes lógicos:**
   ```powershell
   npm run typecheck
   npm test
   npm run build
   ```
2. **Reempacotamento das texturas (Etapa 3):**
   ```powershell
   npm run texturas
   ```
3. **Inspeção visual automática (antes e depois):**
   ```powershell
   # Com `npm run dev` rodando:
   node scripts/olha.mjs scripts/fotos_cidade.mjs
   ```
   Comparar nos 4 climas (`tarde`, `dia`, `noite`, `neblina`), checando:
   * Leitura da pista em alta velocidade.
   * Ausência de emendas (*seams*) visíveis nas fachadas e no chão.
   * Iluminação noturna das janelas (`aceso` em `texturas.ts` continua detectando vidros corretamente após a nova arte das fachadas).
4. **Benchmark de performance na GPU integrada:**
   ```powershell
   node scripts/olha.mjs scripts/mede_missoes.mjs
   ```
   Confirmar que:
   * Quadro típico permanece **≤ 14 ms** (folga segura abaixo de 16,7 ms).
   * Pior 5% permanece **≤ 16,7 ms**.
   * Draw calls permanecem na mesma faixa (**~94–127**, muito abaixo do teto de 300).
