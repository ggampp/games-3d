"""Prepara um objeto baixado para o jogo: malha reduzida, sombreado refeito, textura menor.
Uso: objeto.py original.glb malha.bin saida.glb altura_m lado_textura [giro_graus]
Para armas, no lugar da altura: arma:escala:x:y, com o ponto do punho no modelo original.
A malha.bin vem de ../inimigo/reduzir.gd. Origem no centro da base; frente em -Z."""
import sys,os,json,struct,io; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','inimigo'))
import numpy as np
from PIL import Image
from ler import ler
src,binf,out,alt,S=sys.argv[1],sys.argv[2],sys.argv[3],sys.argv[4],int(sys.argv[5]); giro=np.radians(float(sys.argv[6]) if len(sys.argv)>6 else 0)
v,nr,uv,ix,_=ler(binf)
arma=alt.startswith("arma:")
if arma: k,ox,oy=map(float,alt.split(":")[1:]); v=(v-[ox,oy,(v[:,2].min()+v[:,2].max())/2])*k
c,s=np.cos(giro),np.sin(giro); R=np.array([[c,0,s],[0,1,0],[-s,0,c]]); v=v@R.T; nr=nr@R.T
lo,hi=v.min(0),v.max(0)
if not arma: k=float(alt)/(hi[1]-lo[1]); v=(v-[(lo[0]+hi[0])/2,lo[1],(lo[2]+hi[2])/2])*k
if np.einsum('ij,ij->i',np.cross(v[ix[:,1]]-v[ix[:,0]],v[ix[:,2]]-v[ix[:,0]]),nr[ix].sum(1)).mean()<0: ix=ix[:,::-1].copy()
n=os.path.splitext(os.path.basename(out))[0]
DUPLAS=('tenda_camuflada','tenda_lona','pavilhao','toldo','alojamento','barraca_domo','barraca_pau','barraca_remendada','cama_rede','barraca_campanha','barraca_arco','barraca_aberta','barraca_medica') # lona vista também por dentro
if n.startswith('ponte'):
    import pontes; v=pontes.ajustar(n,v)
# normais: suaves entre faces parecidas (até 45 graus), duras nas quinas
fn=np.cross(v[ix[:,1]]-v[ix[:,0]],v[ix[:,2]]-v[ix[:,0]]); ar=np.linalg.norm(fn,axis=1,keepdims=True); fu=fn/np.maximum(ar,1e-12)
_,w=np.unique(np.round(v,4),axis=0,return_inverse=True); w=w.ravel()[ix].ravel(); face=np.repeat(np.arange(len(ix)),3); o=np.argsort(w,kind='stable'); b=np.flatnonzero(np.diff(w[o]))+1
cn=np.zeros((len(ix)*3,3))
for g in np.split(o,b):
    f=face[g]; m=(fu[f]@fu[f].T)>np.cos(np.radians(45)); cn[g]=m@fn[f]
cn/=np.maximum(np.linalg.norm(cn,axis=1,keepdims=True),1e-12)
P=np.hstack([v[ix.ravel()],cn,uv[ix.ravel()]]).astype('<f4'); U,inv=np.unique(np.round(P,5),axis=0,return_inverse=True); ix=inv.ravel().reshape(-1,3)
b=open(src,'rb').read(); jl=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+jl]); bo=20+jl+8; mt=j['materials'][0]
def img(t): bv=j['bufferViews'][j['images'][j['textures'][t]['source']]['bufferView']]; o=bo+bv.get('byteOffset',0); return Image.open(io.BytesIO(b[o:o+bv['byteLength']])).convert('RGB').resize((S,S),Image.LANCZOS)
col=np.asarray(img(mt['pbrMetallicRoughness']['baseColorTexture']['index'])).astype(float)/255
if 'normalTexture' in mt: # o relevo original vira sombra na cor
    d=np.asarray(img(mt['normalTexture']['index'])).astype(float)[...,2:]/255; col=col*np.clip(1-(1-d)*1.1,.55,1)
if n=='moto_carga': # as cruzes do tanque somem debaixo de um remendo da própria pintura
    for x,y in ((25,552),(474,856)): e=S/1024; a,b_,w=int(x*e),int(y*e),int(13*e); col[b_-w:b_+w,a-w:a+w]=col[b_-w-int(26*e):b_+w-int(26*e),a-w:a+w]
o=io.BytesIO(); Image.fromarray((col.clip(0,1)*255).astype('uint8')).save(o,'JPEG',quality=90); jb=o.getvalue()
buf=b'';views=[];acc=[]
def add(a,ct,ty,tg,mm=False):
    global buf; d=a.tobytes(); views.append({'buffer':0,'byteOffset':len(buf),'byteLength':len(d),'target':tg}); buf+=d+b'\0'*(-len(d)%4)
    acc.append({'bufferView':len(views)-1,'componentType':ct,'count':len(a),'type':ty,**({'min':a.min(0).tolist(),'max':a.max(0).tolist()} if mm else {})}); return len(acc)-1
# partes que se mexem (rodas, hélices)
parts=[('corpo',np.arange(len(ix)),[0,0,0])]
if n.startswith(('helicoptero','moto','quadri')):
    import veiculos; m=U[ix][:,:,6:].mean(1); parts=veiculos.separar(n,U[:,:3],ix,col[(m[:,1]%1*S).astype(int).clip(0,S-1),(m[:,0]%1*S).astype(int).clip(0,S-1)])
nodes=[];meshes=[]
for nome,f,eixo in parts: # cada peça com vértices próprios e origem no seu eixo de giro
    q,loc=np.unique(ix[f],return_inverse=True); L=U[q].copy(); L[:,:3]-=eixo
    ap={'POSITION':add(L[:,:3].astype('<f4'),5126,'VEC3',34962,True),'NORMAL':add(L[:,3:6].astype('<f4'),5126,'VEC3',34962),'TEXCOORD_0':add(L[:,6:].astype('<f4'),5126,'VEC2',34962)}
    meshes.append({'primitives':[{'attributes':ap,'indices':add(loc.astype('<u4').ravel(),5125,'SCALAR',34963),'material':0}]}); nodes.append({'name':nome,'mesh':len(meshes)-1,'translation':[float(e) for e in eixo]})
views.append({'buffer':0,'byteOffset':len(buf),'byteLength':len(jb)}); buf+=jb+b'\0'*(-len(jb)%4)
g={'asset':{'version':'2.0','generator':'incursao','copyright':'Comunidade do Meshy, CC0'},'scene':0,'scenes':[{'nodes':list(range(len(nodes)))}],'nodes':nodes,'meshes':meshes,'materials':[{'name':n,'pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicFactor':.25 if arma else 0,'roughnessFactor':.5 if arma else .88},**({'doubleSided':True} if n in DUPLAS else {})}],'textures':[{'source':0}],'images':[{'bufferView':len(views)-1,'mimeType':'image/jpeg','name':'cor'}],'accessors':acc,'bufferViews':views,'buffers':[{'byteLength':len(buf)}]}
js=json.dumps(g).encode(); js+=b' '*(-len(js)%4)
open(out,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(js)+len(buf))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(buf),b'BIN\0')+buf)
sz=U[:,:3].max(0)-U[:,:3].min(0); print(f'{n:14s} {len(ix)} faces  {sz[0]:.2f} x {sz[1]:.2f} x {sz[2]:.2f} m  {os.path.getsize(out)//1024} KB  partes {[p[0] for p in parts]}')
