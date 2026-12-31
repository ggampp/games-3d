# Linha da Serra — mundo aberto

O jogo deixa de ser uma maquete e vira uma região de 10 × 10 km com oito cidades. O jogador dirige uma companhia ferroviária: constrói estações e trilhos, cria linhas, compra trens, leva gente de uma cidade a outra e cumpre missões. O visual de diorama (cores quentes, sol da tarde, foco de miniatura) continua. A maquete antiga segue no menu, em `maquete.html`.

## Regras

| Tema | Regra |
|---|---|
| Mundo | Gerado por semente: serra, rio, litoral, matas, lavouras e oito cidades (de vila a metrópole), com 2 a 5 km entre vizinhas |
| Trilhos | Via dupla, desenhada em trechos ligados pela tangente. Aterro, corte, viaduto e túnel saem sozinhos da diferença entre a via e o chão, cada um com seu preço |
| Limites | Raio mínimo de 120 m, rampa máxima de 3,5%. Curva aberta permite mais velocidade |
| Estações | Colocadas na área de uma cidade; três tamanhos (plataforma, capacidade, preço) |
| Linhas | Lista de estações; o caminho pela malha é achado sozinho |
| Trens | Locomotiva + carros, ou unidades. Andam sozinhos, param, embarcam e voltam; o jogador pode assumir os comandos de qualquer um |
| Passageiros | Nascem nas cidades com destino a outra cidade ligada à rede, esperam, embarcam, fazem baldeação e desistem se a espera for longa |
| Dinheiro | Passagem por distância e rapidez; manutenção por dia; empréstimo no banco |
| Cidades | Crescem com o serviço: a população sobe e aparecem prédios novos |
| Missões | História em capítulos, com personagens e voz, mais contratos sorteados com prazo |
| Jogos salvos | Vários jogos, salvamento automático, exportar e importar |

## Código (`src/mundo/`)

- `gera.ts` relevo, rio, cidades, mata, uso do solo; `cidade.ts` ruas e lotes.
- `malha.ts` nós, trechos, traçado, perfil, custo e busca de caminho.
- `sim.ts` trens, passageiros, dinheiro; `missoes.ts` história e contratos; `salvos.ts` gravação.
- `cena/` relevo em níveis de detalhe, céu, água, mata, cidades, via, estações, trens.
- `ui/` barra, painéis, mapa, menu.

A simulação não depende do Three.js e roda nos testes (`tests/mundo-*.test.ts`).
