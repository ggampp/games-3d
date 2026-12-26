"""Tampa o vão da caixa da culatra do M16 (saiu aberto do Meshy) e o põe em escala para o jogo.
Uso, a partir da pasta do jogo: python models/fontes/cenario/m16.py malha.bin   (malha.bin vem de ../inimigo/reduzir.gd)"""
import struct,numpy as np,subprocess,sys,os
A=os.path.dirname(os.path.abspath(__file__)); W=sys.argv[1]; src='../originais/armas/m16_meshy.glb'
b=open(W,'rb').read(); n,m=struct.unpack('<II',b[:8]); o=8
v=np.frombuffer(b,'<f4',n*3,o).reshape(-1,3); o+=n*12; nr=np.frombuffer(b,'<f4',n*3,o).reshape(-1,3); o+=n*12; uv=np.frombuffer(b,'<f4',n*2,o).reshape(-1,2); o+=n*8; ix=np.frombuffer(b,'<i4',m,o).reshape(-1,3)
# coordenadas lidas em uma foto lateral de 1000 px (tests/olhar.tscn -- lado=1000)
lo,hi=v.min(0),v.max(0); c=(lo+hi)/2; s=(hi-lo).max()*1.08/1000; X=lambda px:c[0]+(px-500)*s; Y=lambda py:c[1]+(500-py)*s
f=v[ix].mean(1); k=np.flatnonzero((f[:,0]>X(560))&(f[:,0]<X(640))&(f[:,1]<Y(520))&(f[:,1]>Y(630)))[0]; cor=uv[ix[k]].mean(0) # um ponto do carregador, preto liso
def bloco(x0,x1,y0,y1,z):
    P=[];N=[];F=[]; q=np.array([[X(x0),Y(y1),c[2]-z],[X(x1),Y(y0),c[2]+z]])
    for a in range(3):
        for sg in(0,1):
            u,w=[(1,2),(2,0),(0,1)][a]; k=len(P)
            for i,j in((0,0),(1,0),(1,1),(0,1)):
                p=np.zeros(3); p[a]=q[sg][a]; p[u]=q[i][u]; p[w]=q[j][w]; P.append(p); nn=np.zeros(3); nn[a]=1 if sg else -1; N.append(nn)
            F+=[[k,k+1,k+2],[k,k+2,k+3]] if sg else [[k,k+2,k+1],[k,k+3,k+2]]
    return np.array(P),np.array(N),np.array(F)
g=np.einsum('ij,ij->i',np.cross(v[ix[:,1]]-v[ix[:,0]],v[ix[:,2]]-v[ix[:,0]]),nr[ix].sum(1)).mean()
for a in((588,744,438,486,.0135),(692,742,470,508,.0115)):
    P,N,F=bloco(*a)
    if g<0: F=F[:,::-1]
    ix=np.vstack([ix,F+len(v)]); v=np.vstack([v,P]); nr=np.vstack([nr,N]); uv=np.vstack([uv,np.tile(cor,(len(P),1))])
T=W+'.cheio'; open(T,'wb').write(struct.pack('<II',len(v),ix.size)+v.astype('<f4').tobytes()+nr.astype('<f4').tobytes()+uv.astype('<f4').tobytes()+ix.astype('<i4').tobytes())
k=.99/(hi-lo)[0]; r=subprocess.run([sys.executable,A+'/objeto.py',src,T,'models/m16.glb',f'arma:{k}:{X(718)}:{Y(485)}','1024','-90'],capture_output=True,text=True,errors='replace'); print(r.stdout.strip(),r.stderr[-400:]); z=(v[:,0]-X(718))*k; print('cano %.3f fundo %.3f'%(z.min(),z.max()))
