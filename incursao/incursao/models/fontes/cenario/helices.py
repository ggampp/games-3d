import numpy as np
def separar(v, ix):
    """Separa o rotor principal do helicóptero: o que está no alto, à frente da cauda."""
    alt = v[:, 1].max(); k = alt / .66
    alto = (v[ix][:, :, 1] > .745 * alt).all(1) & (v[ix][:, :, 2] < .47 * k).all(1)
    f = ix[alto]; a = np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1)
    c = (v[f].mean(1) * a[:, None]).sum(0) / a.sum()
    print('centro do rotor', np.round(c, 3), 'faces', alto.sum())
    return [('corpo', np.flatnonzero(~alto)), ('rotor', np.flatnonzero(alto))]
