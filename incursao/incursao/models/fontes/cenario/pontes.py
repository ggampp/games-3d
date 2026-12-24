"""Leva as pontes ao tamanho do rio: comprimento em Z e piso na altura em que a equipe anda."""
import numpy as np
PISO={ # altura do piso ao longo do modelo original, medida na malha
 'ponte':([-.95,-.57,-.42,-.27,-.12,.02,.18,.32,.47,.62,.95],[.20,.213,.224,.234,.239,.242,.240,.231,.225,.215,.20]),
 'ponte_corda':([-.95,-.88,-.72,-.57,-.42,-.27,-.12,.02,.18,.32,.47,.62,.77,.95],[.158,.157,.128,.097,.071,.052,.046,.041,.049,.056,.070,.093,.112,.118]),
}
ESCALA={'ponte':(5.75,3.6,5.2),'ponte_corda':(6.5,7.2,7.5)} # comprimento, altura, largura
BARRIGA={'ponte':0.0,'ponte_corda':0.45}
def ajustar(n,v):
    x,y,z=v.T; ex,ey,ez=ESCALA[n]; L=x*ex
    y=(y-np.interp(x,*PISO[n]))*ey+.03-BARRIGA[n]*np.clip(1-(L/5.2)**2,0,1)
    return np.stack([z*ez,y,-L],1)
