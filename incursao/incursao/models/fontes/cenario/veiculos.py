"""Separa o que se mexe em motos, quadriciclos e helicóptero: rodas e hélices viram peças próprias.
Usado por objeto.py. Aqui a frente já está em -Z e as medidas são metros."""
import numpy as np

def eixos(v, frente):
    """Centro (z, y) e raio de uma roda: procura o círculo, apoiado no chão, com mais vértices na borda."""
    meio = v[:, 2].mean(); w = v[v[:, 2] < meio] if frente else v[v[:, 2] > meio]
    melhor = (0,)
    for r in np.arange(.20, .42, .005):
        base = w[w[:, 1] < .05]
        for z in np.arange(base[:, 2].min(), base[:, 2].max(), .01):
            d = np.hypot(w[:, 2] - z, w[:, 1] - r); a = np.arctan2(w[:, 1] - r, w[:, 2] - z)
            borda = np.abs(d - r) < .012
            n = len(np.unique(np.round(a[borda], 1))) * 1000 + borda.sum() # a borda inteira, não só um pedaço
            if n > melhor[0]: melhor = (n, z, r)
    return melhor[1], melhor[2]

def separar(nome, v, ix, cor):
    if nome.startswith('helicoptero'): return helices(v, ix, cor)
    if nome == 'quadri_areia': return [('corpo', np.arange(len(ix)), [0, 0, 0])] # veio sem rodas: o jogo põe as do outro quadriciclo
    partes = []; livre = np.ones(len(ix), bool); lados = [-1, 1] if nome.startswith('quadri') else [0]
    for frente in (True, False):
        z, r = eixos(v, frente)
        d = np.hypot(v[:, 2] - z, v[:, 1] - r); borda = np.abs(d - r) < .02
        for lado in lados:
            x = v[borda & ((v[:, 0] * lado > .15) if lado else (np.abs(v[:, 0]) < .12)), 0]
            a, b = np.percentile(x, [1.5, 98.5])
            if lado: a, b = sorted([lado * .27, lado * .54]) # no quadriciclo, o para-lama não passa por dentro do pneu
            dentro = (d < r + .025) & (v[:, 0] > a - .008) & (v[:, 0] < b + .008)
            f = dentro[ix].all(1) & livre; livre &= ~f
            n = 'roda_' + ('f' if frente else 't') + {-1: 'e', 0: '', 1: 'd'}[lado]
            print(f'   {n}: eixo z {z:.3f} y {r:.3f} x {(a+b)/2:.3f}, largura {b-a:.3f}, {f.sum()} faces'); partes.append((n, np.flatnonzero(f), [(a + b) / 2, r, z]))
    return [('corpo', np.flatnonzero(livre), [0, 0, 0])] + partes

def helices(v, ix, cor):
    """Rotor principal: acima das turbinas. Rotor de cauda: as pás cinza e amarelas em volta da ponta."""
    alt = v[:, 1].max(); t = v[ix]; alto = (t[:, :, 1] > .742 * alt).all(1) & (t[:, :, 2] < v[:, 2].max() * .60).all(1)
    mastro = v[np.unique(ix[alto])]; mastro = mastro[mastro[:, 1] > alt * .95]; c = [mastro[:, 0].mean(), alt * .80, mastro[:, 2].mean()]
    m = t.mean(1); ponta = (m[:, 2] > v[:, 2].max() * .74) & (m[:, 1] > alt * .72) & ~alto
    cinza = np.ptp(cor, axis=1) < .075; amarela = (cor[:, 0] > .55) & (cor[:, 2] < .45)
    pas = ponta & (cinza | amarela); e = (t[pas].reshape(-1, 3).max(0) + t[pas].reshape(-1, 3).min(0)) / 2
    sobra = ponta & (np.abs(m[:, 0]) > .22) # duas pás a mais, atravessadas, que o modelo trouxe
    pas &= ~sobra; print('   rotor em', np.round(c, 3), alto.sum(), 'faces; cauda em', np.round(e, 3), pas.sum(), 'faces, fora', sobra.sum())
    return [('corpo', np.flatnonzero(~alto & ~pas & ~sobra), [0, 0, 0]), ('rotor', np.flatnonzero(alto), c), ('cauda', np.flatnonzero(pas), e.tolist())]
