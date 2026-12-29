/** Camadas do chão, na ordem da pilha `chao.webp` mais um. Zero é cor lisa. `TERRENO` mistura areia, grama, mata, pedra e calçada pelos pesos do vértice. */
export const ASFALTO = 1, ONDA = 2, PEDRA = 3, TERRENO = 4, CONCRETO = 5, CARTAZ = 6, TELHA = 7, LAJE = 8, CONTEINER = 9, FOLHA = 10;
/** Camadas dos prédios, na ordem de `fachadas.webp` mais um. */
export const LOJA = 5;
/** Camada de cada `estilo` de prédio (cidade.ts). 6 e 7 são vidro e lâmpada dos modelos do Sculta. */
export const daFachada = (estilo: number) => (estilo < 4 ? estilo + 1 : estilo + 4);
