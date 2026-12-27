# Marco: Amazônia antes das mudanças de ambiente

Como o jogo estava em 27 de dezembro de 2026, no commit `d09b3ca` da `main`. Fases 1 a 9.

- `incursao-amazonia-marco-2026-12-27.mp4`: 7 min 06 s, 1080p a 60 quadros, som do jogo
- `incursao-amazonia-marco-2026-12-27-720p.mp4`: o mesmo, mais leve
- `fotos/fase_N.jpg`: três lugares de cada fase (partida, rio, acampamento), sempre da mesma câmera
- `cortes.py`: os trechos usados na montagem

| Tempo | O que aparece |
|---|---|
| 0:00 | Base Harpia, embarque e decolagem |
| 0:21 | Fase 1, Alto Rio Negro, neblina: da descida por corda à extração |
| 3:06 | Fase 2, Tapajós, sol: estrada de jipe |
| 3:31 | Fase 3, Javari, noite |
| 4:05 | Fase 4, Madeira, chuva |
| 4:43 | Fase 5, Rio Branco, sol |
| 5:05 | Fase 6, Juruá, neblina |
| 5:37 | Fase 7, Trombetas, chuva |
| 6:13 | Fase 8, Juruena, tempestade à noite |
| 6:41 | Fase 9, Tumucumaque, fim de tarde |

## Repetir depois das mudanças

Na pasta do jogo (`incursao/incursao`), no Git Bash:

    bash tests/filme.sh <commit> ../marcos/<data>/bruto
    python tests/filme_monta.py ../marcos/<data>/bruto cortes.py ../marcos/<data>/video.mp4 ../marcos/<data>/tmp
    <godot> --path . res://tests/clima.tscn -- depois foto

As cenas e a semente são as mesmas, mas a partida não sai idêntica: confira os tempos de `cortes.py` antes de montar. As fotos, sim, comparam lugar a lugar.
