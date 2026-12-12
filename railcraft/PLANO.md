# Linha da Serra | Plano de design e produção

12 de dezembro de 2026 · Simulador 3D de ferromodelismo para navegador · Nome provisório

**Primeiro resultado jogável.** Um trem de três carros percorre uma maquete, entra em um ramal, para antes do fim e volta de ré. O jogador muda uma curva, desfaz a alteração e volta a dirigir. Esse teste reúne os dois prazeres centrais do projeto, construir uma ferrovia e descobrir como ela se comporta em movimento.

## 1. O que a referência ensina

Inspeção da [demonstração pública de Railcraft](https://holy-finch-5hep.here.now/) em navegador desktop. A tabela distingue comportamentos experimentados de funções anunciadas pela interface. Os parâmetros e as soluções das seções seguintes são propostas para um jogo original. Toda a produção usará código, maquetes, interface, pinturas, sons e modelos próprios ou licenciados.

| Evidência | O que foi possível verificar | Consequência para o projeto |
|---|---|---|
| Teste direto | A cena abriu com duas composições paradas. A partida global fez as duas ganharem velocidade. Após a pausa, os indicadores marcavam 2 e 1 km/h. | Separar relógio global, seleção do jogador e controle individual. Pausar preserva a velocidade. |
| Teste direto | Foi possível alternar entre condução e construção e abrir ferramentas de via, cenário e relevo. | Manter um único mundo. Trocar de modo deve preservar a composição e a posição da câmera anterior. |
| Observação visual | Trem em primeiro plano, trilhos e fiação detalhados, vegetação, edificações, uma sala ao fundo e foco seletivo reforçam a escala de brinquedo. | Validar a sensação de miniatura cedo, com uma curva bem acabada e uma câmera baixa. |
| Painéis de operação | A demonstração mostrou duas linhas de 787 e 726 m, desvios com retorno e um ramal terminal. O mapa exibe voltas, distância, estações e paradas editáveis de 8 s. | Separar a geometria da ferrovia do itinerário de cada trem. Testar as duas topologias. |
| Painéis da frota | Foram listadas 13 locomotivas. Há atribuição de via, seleção de composição, opções de carros e duas cores. | Começar com uma locomotiva e validar a troca de composição antes de ampliar o catálogo. |
| Painéis de criação | Edição por pontos, novos circuitos, desvios por lado e comprimento, fios e sinais opcionais. Objetos em sequência, rotação, escala, densidade de mata e quatro pincéis de terreno. | Compartilhar prévia, validação e histórico entre ferramentas. |
| Painéis de ambiente e exibição | Quatro cenários, seis câmeras, horário e ciclo diário, condições atmosféricas, controle de desfoque, sombras, qualidade, foto e ocultação dos controles. | Produzir um cenário completo antes das variações. Priorizar legibilidade na cabine e no editor. |
| Painéis de arquivos | Opções de nova maquete, cópia, restauração, importação, exportação e indicação de salvamento local. | Prever recuperação de trabalho desde o primeiro editor utilizável. |

Não foram verificados o comportamento real de colisões, a circulação completa pelos desvios, a precisão das paradas, os arquivos exportados, a persistência após recarga, o áudio ou o funcionamento em celular. Nenhuma inferência sobre a tecnologia interna do site é necessária.

## 2. Experiência proposta

**Fantasia.** Operar uma ferrovia em miniatura construída numa bancada de marcenaria. A primeira região, Serra do Café, reúne uma estação de alvenaria, um armazém, um rio estreito, uma ponte metálica e lavouras em encostas. A composição atravessa a fachada da estação ao sair da curva. Da cabine, o armazém indica de longe onde começa o ramal.

**Primeiros cinco minutos**

1. **0–30 s.** A cena abre parada, com a locomotiva enquadrada e um comando destacado para iniciar. O regulador começa em 25%. A câmera acompanha o primeiro movimento.
2. **30–90 s.** O jogador aumenta a tração, experimenta o apito e muda para a cabine. Uma placa e o mapa anunciam a próxima estação. Uma sugestão oferece parada assistida.
3. **90–150 s.** O jogador aciona o desvio para o armazém. O mapa destaca o caminho previsto e mostra a distância até o batente. O trem freia e a interface ensina a inverter o sentido.
4. **150–240 s.** Em construção, o tempo congela. O jogador alonga uma curva, planta uma fileira de árvores e testa desfazer e refazer. A maquete informa quando foi salva.
5. **240–300 s.** De volta à condução, a câmera fixa mostra o trem passando pelo trecho alterado. O jogador pode fotografar a cena ou continuar construindo.

O modo livre não exige recursos, pontuação ou vitória. Como diferencial, oferecer **cartões de operação** opcionais. O primeiro pede estacionar no armazém, voltar à linha e parar na plataforma. Cada etapa se completa por eventos da simulação e pode ser repetida sem apagar a maquete.

## 3. Escopo e decisões de produto

| Sistema | Protótipo técnico | MVP para teste externo | Versão 1 proposta |
|---|---|---|---|
| Ferrovia | Circuito e ramal predefinidos | Duas linhas, ramal e desvio de passagem editáveis | Múltiplas linhas, sinais de ocupação, postes e catenária |
| Frota | Uma locomotiva e três carros simples | Duas composições em linhas independentes, pintura e carros ajustáveis | Quatro famílias de locomotiva, seis tipos de carro, circulação compartilhada com reservas |
| Operação | Tração, freio, ré, pausa e emergência | Mapa, paradas, troca de trem, apito, luzes e velocidades de tempo | Cartões, sino, telemetria de percurso e retomada da sessão |
| Câmeras | Órbita e acompanhamento | Acrescentar cabine e vista superior para edição | Acrescentar câmera de passagem e vista da bancada, foto sem interface |
| Construção | Mover um ponto e desfazer | Criar circuitos, editar desvios, quatro pincéis e 12 objetos | 32 objetos, posicionamento em série, variações de bioma e densidade |
| Mundo | Bancada com volumes provisórios | Serra do Café, dia e entardecer | Também Porto das Marés e Chapada de Pedra, ciclo diário, chuva e neblina |
| Arquivos | Cenário de teste reproduzível | Salvamento local, cópia, JSON e recuperação | Biblioteca com miniaturas e migrações testadas |

**Limites conscientes.** Desktop primeiro, com mouse e teclado. Projetar controles por toque desde o início e validar em aparelhos na versão 1. Neve, quarto bioma, catálogo ampliado, túneis escaváveis, economia, multiplayer e compartilhamento em nuvem ficam fora da primeira versão. Não prometer compatibilidade com arquivos do site.

## 4. Regras de operação

### Relógio e condução

- Separar pausa global de freio. Escalas iniciais de 0,5×, 1× e 2×. A câmera, a seleção e os menus continuam ativos em pausa. Ao entrar no editor, guardar o estado anterior e retomar somente quando a saída for confirmada.
- Calcular em metros, segundos e m/s. Converter apenas na interface. Valores iniciais para a locomotiva de teste em pista plana: limite de 90 km/h, aceleração máxima de 0,7 m/s², freio de serviço de 1 m/s² e emergência de 1,8 m/s². Ajustar após teste de tempo por volta.
- A cada passo, integrar tração, arrasto, inclinação e freio. Frear corta a tração. Impedir que a frenagem troque o sentido. Permitir inversão apenas parado, com regulador zerado. Emergência mantém o freio até parada e rearme explícito.
- Ao selecionar outro trem, apresentar seus próprios valores imediatamente. O anterior mantém os comandos. Ao parar só um trem, os demais continuam. Se a via estiver curta para a composição, explicar o comprimento necessário antes de aplicar.

### Vias, desvios e vagões

Representar a rede como nós conectados por trechos percorríveis nos dois sentidos. Um circuito pode ser dividido em novos trechos sem alterar sua forma. O desenho abaixo é o cenário de validação, com medidas propostas.

~~~text
              +---- plataforma B ----+
              |                      |
 estação A -- J1 ------ direta ----- J2 ----- J3 ------ curva
    |                                         |           |
    |                                    armazém ⊣        |
    +------------------ retorno --------------------------+
~~~

1. Traçar um circuito de aproximadamente 900 m. Criar entre J1 e J2 uma passagem alternativa de 160 m. Em J3, anexar um ramal de 120 m. Reservar 60 m para a composição inicial. Separar todos os entroncamentos por espaço suficiente para liberar a cauda.
2. Calcular uma tabela de comprimento acumulado por curva. Consultar distância por busca binária e interpolação. Uma velocidade constante deve produzir deslocamento uniforme mesmo com pontos muito próximos.
3. Guardar a sequência orientada de trechos sob a composição. Calcular os dois truques de cada carro por distância nessa sequência. A posição média define o centro e a reta entre eles orienta o carro. Animar rodas pela distância percorrida.
4. Ao entrar na agulha, registrar a saída escolhida e bloquear a mudança até o último eixo sair. Ao inverter, trocar a extremidade que lidera e percorrer o caminho ocupado em ordem inversa. Nunca recalcular a posição dos vagões pela escolha atual do jogador.
5. Na passagem, alinhar a saída correspondente e liberar o par após a cauda. No ramal, prever a parada pela extremidade dianteira no sentido atual. Preservar margem de 2 m até o batente e oferecer o comando de retorno.
6. No MVP, aceitar um trem por circuito. Na versão 1, dividir a via em blocos, reservar o percurso até além da distância de frenagem e liberar cada bloco pela cauda. Se houver conflito, frear antes da entrada e informar qual trem ocupa o trecho. Testar impasse em via singela com reserva da travessia inteira antes da entrada.

### Mapa e assistência

O mapa é uma projeção superior da mesma rede do mundo 3D. O jogador toca na via para criar uma parada ou num marcador para removê-la. Diferenciar estações permanentes, paradas pessoais e desvios por forma e texto. Exibir trem ativo, sentido, distância, voltas e próximo evento alcançável.

Para a frenagem automática, partir de **d = v² / (2a) + margem**. A 36 km/h e 1 m/s² são 50 m antes da margem. Recalcular a cada passo com a desaceleração disponível e a rota atual. Se uma parada opcional for criada tarde demais, avisar e programar a próxima passagem. Para um terminal, limitar a velocidade de aproximação independentemente do modo assistido.

Estados da assistência: procurar destino → aproximar → frear → aguardar → partir. Usar 8 s simulados como valor inicial ajustável. Pausar também interrompe a contagem. O freio manual cancela a partida automática. Rearmar o marcador somente após o trem deixar a zona da parada. Registrar volta ao cruzar uma referência orientada após completar o circuito, evitando contagem dupla em manobras.

## 5. Construção e salvamento

| Ferramenta | Interação | Regra de confirmação |
|---|---|---|
| Selecionar | Clicar no objeto, arrastar pela base, girar, duplicar, dimensionar ou excluir | Mostrar contorno e área ocupada. Esc cancela o gesto. Um arrasto gera uma entrada no histórico. |
| Trilho | Marcar pontos no chão, pré-visualizar a curva e fechar no primeiro ponto. Clicar na linha insere um ponto. Arrastar remodela. | Exigir quatro pontos distintos para o primeiro circuito. Mostrar em vermelho e por texto raio insuficiente, cruzamento sem conexão ou inclinação excessiva. |
| Desvio | Escolher trecho, lado, comprimento e tipo. Exibir agulhas, retorno ou batente antes de aplicar. | Recusar sobreposição com outro desvio ou plataforma. Criar e desfazer a estrutura inteira numa operação. |
| Relevo | Elevar, rebaixar, nivelar pela altura inicial ou pintar água. Roda com modificador ajusta raio. | Aplicar queda suave até a borda. Preservar o leito da via. Um vão sobre água exige ponte válida ou cancelamento. |
| Cenário | Escolher peça, girar e visualizar antes de colocar. Arrastar distribui cópias com espaçamento mínimo. | Rejeitar invasão do espaço do trem. Usar semente fixa para manter as mesmas árvores após recarga. |

**Limites iniciais de projeto.** Bancada virtual de 400 × 300 m na escala da simulação, raio mínimo de curva de 30 m e rampa máxima de 4%. Verificar visualmente o maior carro na menor curva antes de fixar esses valores. Na primeira entrega, impedir cruzamentos em nível e sobreposições sem ligação. Incluir uma ponte predefinida na primeira cena.

**Editar uma linha ocupada.** Pausar, guardar uma cópia da rede afetada e gerar a nova geometria em memória. Reprojetar âncoras de estações e trens pelo trecho de origem e distância proporcional. Conferir comprimento, continuidade, ocupação e posição dos dois extremos. Se a alteração invalidar o trem, oferecer reposicionamento na estação ou cancelamento. Nunca excluir uma composição silenciosamente. Desfazer restaura também suas âncoras.

**Arquivos.** Separar projeto e sessão. O projeto contém versão de formato, identificador, nome, semente, relevo, curvas, conexões, objetos, frota, pinturas e paradas. A sessão guarda velocidades, caminho ocupado, câmera e relógio. Exportar apenas o projeto em JSON. Abrir uma importação pausada em uma nova cópia.

- Manter em IndexedDB o último salvamento válido e uma versão anterior. Gravar 1 s após o último comando confirmado e ao sair da edição. Mostrar estados de gravação, sucesso e falha. Se faltar espaço, preservar o estado na memória e oferecer exportação.
- Validar tamanho, versão, números finitos, limites de entidades e referências antes de instanciar qualquer geometria. Rejeitar versões futuras com uma mensagem específica. Migrar versões anteriores em uma cópia.
- Manter 50 operações de desfazer/refazer como alvo inicial, armazenando apenas as áreas alteradas nos pincéis. Restaurar uma maquete inicial deve preservar uma cópia do trabalho anterior.

## 6. Interface, arte e som

**Organização.** Reservar a maior área possível à maquete. Um seletor lateral alterna Oficina, Condução e Mapa. A barra de transporte inferior reúne tempo, trem ativo e velocidade. Abrir à direita apenas o painel da tarefa atual. Em telas estreitas, usar uma gaveta inferior recolhível e manter o freio de emergência acessível durante a condução.

| Ação proposta | Mouse e teclado | Toque |
|---|---|---|
| Explorar | Arrastar para orbitar, botão secundário para deslocar, roda para aproximar | Um dedo gira, dois deslocam, pinça aproxima |
| Dirigir | W/S regulam potência, A/D reduzem ou aumentam freio, X aciona emergência, Espaço pausa | Dois controles deslizantes e botões separados de emergência e pausa |
| Observar | C alterna câmera, Tab troca de trem fora de menus, V abre mapa | Botões de câmera, frota e mapa |
| Construir | Clique confirma, Esc cancela, Q/E giram, Ctrl+Z desfaz, Ctrl+Shift+Z refaz | Prévia com confirmação, rotação por botões, dois dedos navegam |

Separar clique de arrasto por um limiar inicial de 6 px. Suspender atalhos ao editar texto. Oferecer navegação por foco, ícones com rótulos, alvos de toque de pelo menos 44 px, unidades km/h ou mph, movimento reduzido e avisos que não dependam só de cor.

**Câmeras.** Órbita com pivô no ponto selecionado. Acompanhamento com amortecimento e correção de obstáculos. Cabine presa ao carro com horizonte estabilizado. Vista superior ortográfica com zoom no cursor. Câmera de passagem escolhida à frente do trem e mantida até a cauda sair. Vista da bancada com a sala inteira. Transições curtas e canceláveis. Desligar desfoque em edição e cabine.

**Direção visual.** Madeira clara, placas esmaltadas verde-petróleo, telha cerâmica, vegetação em camadas e material rodante com pintura creme e vinho. Mostrar parafusos, juntas, dormentes e lastro perto da câmera. Reduzir o detalhe à distância. Usar luz lateral quente, sombra de contato nas rodas e foco seletivo suave. O primeiro teste de arte deve mostrar a mesma curva em vista baixa, aérea e de cabine.

**Primeiros 12 objetos.** Estação, armazém, casa, caixa-d’água, árvore de copa larga, araucária, arbusto, rocha, cerca, poste, banco e placa. Cada peça recebe pivô na base, área de ocupação, escala padrão, material e variante distante. A estação ganha uma âncora de parada ao ser associada a um trecho.

**Áudio.** Separar motor, rodas, ambiente e interface. Usar carga para modular o motor e distância percorrida para disparar juntas dos trilhos. Atenuar fontes distantes e filtrar agudos dentro da cabine. Iniciar após gesto do jogador. Pausa silencia a tração, mantendo o retorno sonoro dos menus. Dar confirmação curta na mudança de agulha e retorno textual quando estiver bloqueada.

## 7. Arquitetura recomendada

Projeto iniciado do zero. Proposta de Vite, TypeScript estrito, Three.js com WebGL 2, HTML/CSS para painéis, SVG para o mapa, Web Audio, IndexedDB, Vitest e Playwright. Manter a simulação independente da renderização para executar percursos completos em testes sem abrir uma janela 3D.

| Módulo proposto | Responsabilidade e contrato |
|---|---|
| src/core | Identificadores, relógio fixo de 1/60 s, fila de comandos e eventos. Interpolar poses entre passos para renderizar. |
| src/rail | Curvas Catmull-Rom centrípetas, amostragem adaptativa, distâncias, grafo, conexões e validação. Fornecer a mesma linha central para mapa, malha e veículos. |
| src/sim | Movimento longitudinal, caminho da composição, freios, agulhas, blocos, paradas e telemetria. Consumir comandos por ordem determinística. |
| src/editor | Seleção por raio, prévias e operações reversíveis. Publicar quais trechos e regiões precisam ser reconstruídos. |
| src/world | Grade de alturas, água, biomas, leito ferroviário e distribuição de vegetação. Dividir em setores para atualizações locais. |
| src/render | Malhas de trilhos, instâncias de dormentes e vegetação, modelos GLB, câmeras, iluminação e qualidade. Descartar recursos ao trocar de mundo. |
| src/ui e src/audio | Exibir estado e reagir a eventos. Atualizar instrumentos em 10 Hz e manter movimento 3D independente. |
| src/storage e tests | Esquemas, migrações, gravação e cenários determinísticos de regressão. |

**Ordem por passo.** Aplicar comandos → resolver rotas e reservas → calcular limites e freios → avançar composições → atualizar ocupação, paradas e voltas → publicar eventos. Se a aba perder visibilidade, pausar e descartar o intervalo oculto para impedir saltos. Em 2×, executar mais passos mantendo o mesmo intervalo físico.

**Metas de desempenho a medir.** Cena de referência com duas linhas, dois trens de seis veículos cada, 2.000 árvores e 100 objetos. Medir 60 s após aquecimento, em cabine, órbita e vista geral. Registrar equipamento, navegador, resolução e percentil 95 do tempo de quadro. Alvos iniciais de até 16,7 ms em desktop 1080p e 33,3 ms em celular no modo econômico. Reduzir primeiro desfoque, resolução de sombras e densidade distante. Manter os passos da simulação. Validar que dez trocas de cena não acumulem malhas antigas.

## 8. Sequência de produção e esforço

Estimativa preliminar em dias úteis de uma pessoa com experiência em TypeScript e 3D, dedicação integral, modelagem estilizada modular e sem servidor. Inclui testes por etapa. Reestimar depois do protótipo com tempos reais de construção de curvas e modelos.

| Marco | Dias | Depende de | Entrega e condição para avançar |
|---|---:|---|---|
| M0 · Base | 1–2 | Pasta vazia | Projeto, testes, cena de escala, medidor de quadros e controles de câmera. Abrir localmente sem erros. |
| M1 · Prova ferroviária | 5–8 | M0 | Circuito, J3, três carros, condução, ré e edição de um ponto. Completar o teste descrito na abertura. |
| M2 · Operação | 4–6 | M1 | J1/J2, segundo trem, painel, mapa, assistência e cabine. Completar dez voltas sem deriva nem parada duplicada. |
| M3 · Oficina | 6–9 | M1 e integração com M2 | Desenho, terreno, objetos, histórico e arquivos. Criar do zero, exportar, reabrir e dirigir. |
| M4 · Primeiro lançamento de teste | 5–8 | M2 e M3 | Primeira região, dois trens acabados, áudio, tutorial e teste com usuários. Fechar os critérios do MVP. |
| M5 · Expansão | 9–15 | MVP aprovado | Reservas compartilhadas, regiões adicionais, catálogo, clima, câmeras, cartões e biblioteca. |
| M6 · Validação | 5–8 | M5 | Toque, desempenho, falhas de armazenamento, acessibilidade e regressão nos navegadores escolhidos. |

**Totais acumulados.** Protótipo em 6–10 dias, MVP em 21–33 e versão 1 em 35–56. Com reserva de 20% para retrabalho, prever cerca de 42–68 dias úteis para a versão 1. O maior fator de variação é o acabamento dos veículos visto de perto. Se o prazo apertar, reduzir regiões e catálogo antes de comprometer o editor e a integridade dos arquivos.

## 9. Testes de aceite

| ID | Ensaio | Resultado esperado |
|---|---|---|
| T01 | Percorrer 10 voltas a velocidade fixa em curva com pontos irregulares, a 30 e 60 FPS | Mesma distância simulada com erro inferior a 0,1 m no mesmo passo. Sem saltos na emenda. |
| T02 | Tentar mudar J1 com metade do trem no desvio | Comando bloqueado com explicação. Todos os carros saem pela mesma ligação. |
| T03 | Entrar em J3, parar e sair de ré. Repetir invertendo com o trem ainda sobre a agulha | Nenhum eixo ultrapassa o batente ou troca de trecho abruptamente. Agulha liberada após a cauda. |
| T04 | A 36 km/h, programar uma parada a 100 m em via plana e pausar durante a espera | Parada a até 1 m do alvo. Espera de 8 s simulados, tolerância de um passo. |
| T05 | Trocar controle entre dois trens, frear um e pausar ambos | Reguladores independentes. Pausa não altera posições ou velocidades. |
| T06 | Encurtar uma via ocupada além do limite, cancelar e desfazer uma edição válida | Trem e estações preservados. Mapa e geometria coincidem. |
| T07 | Pintar água sob a via, plantar uma fileira e desfazer dois gestos | Ponte válida ou aviso antes de confirmar. Terreno e objetos retornam ao estado inicial. |
| T08 | Exportar e importar, depois tentar JSON incompleto, versão futura e falta de espaço | Projeto válido equivalente após normalização. Nenhuma falha apaga o último salvamento. |
| T09 | Dois trens tentam acessar o mesmo bloco em sentidos opostos na versão 1 | Só um recebe autorização. O outro aguarda fora do bloco e retoma após liberação. |
| T10 | Alternar edição, câmera, redimensionamento e troca de aba com simulação acelerada | Sem avanço oculto, comandos presos ou perda de seleção. |

**Validação com pessoas.** Convidar cinco participantes para iniciar o trem, parar no armazém, voltar de ré, alterar uma curva e recuperar a maquete. Registrar tempo, erros e pedidos de ajuda. Meta de quatro concluírem o percurso sem orientação em até dez minutos. Se o primeiro obstáculo for identificar o sentido da agulha, corrigir a prévia do mapa antes de acrescentar texto ao tutorial.

**Decisão de saída do MVP.** Exigir T01–T08 e T10, primeiro cenário completo, gravação recuperável e teste de desempenho registrado no desktop de referência. Para a versão 1, incluir T09, teste de toque em aparelho real e validação das três regiões. Estes são critérios futuros. Nenhum teste do novo jogo foi executado nesta etapa de planejamento.
