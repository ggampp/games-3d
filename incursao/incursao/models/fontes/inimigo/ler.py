import numpy as np,struct
def ler(p='malha.bin'):
    b=open(p,'rb').read(); n,m=struct.unpack('<II',b[:8]); o=8
    v=np.frombuffer(b,'<f4',n*3,o).reshape(-1,3); o+=n*12
    nr=np.frombuffer(b,'<f4',n*3,o).reshape(-1,3); o+=n*12
    uv=np.frombuffer(b,'<f4',n*2,o).reshape(-1,2); o+=n*8
    ix=np.frombuffer(b,'<i4',m,o).reshape(-1,3)
    used,inv=np.unique(ix,return_inverse=True)
    return v[used].copy(),nr[used].copy(),uv[used].copy(),inv.reshape(-1,3),v
