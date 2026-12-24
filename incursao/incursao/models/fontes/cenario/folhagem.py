"""Prepara uma planta baixada: junta vértices próximos numa grade e grava a cor neles.
Serve para malhas feitas de folhas soltas, que o simplificador comum não consegue reduzir.
Uso: folhagem.py original.glb saida.glb largura_m celula_m"""
import sys,os,json,struct,io
import numpy as np
from PIL import Image
src,out,larg,cel=sys.argv[1],sys.argv[2],float(sys.argv[3]),float(sys.argv[4])
b=open(src,'rb').read(); jl=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+jl]); bo=20+jl+8
def ler(i):
    a=j['accessors'][i]; bv=j['bufferViews'][a['bufferView']]; dt={5126:'<f4',5125:'<u4',5123:'<u2'}[a['componentType']]; n={'SCALAR':1,'VEC2':2,'VEC3':3}[a['type']]
    return np.frombuffer(b,dt,a['count']*n,bo+bv.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,n)
p=j['meshes'][0]['primitives'][0]; v=ler(p['attributes']['POSITION']).astype(float); uv=ler(p['attributes']['TEXCOORD_0']); f=ler(p['indices']).reshape(-1,3).astype(int)
m=j['materials'][0]; bv=j['bufferViews'][j['images'][j['textures'][m['pbrMetallicRoughness']['baseColorTexture']['index']]['source']]['bufferView']]; o=bo+bv.get('byteOffset',0)
im=np.asarray(Image.open(io.BytesIO(b[o:o+bv['byteLength']])).convert('RGB').resize((1024,1024),Image.LANCZOS)).astype(float)/255
c=im[(uv[:,1]%1*1023).astype(int),(uv[:,0]%1*1023).astype(int)]**2.2*[.9,.6,1.2] # vértice usa cor linear; verde puxado para o da mata
lo,hi=v.min(0),v.max(0); k=larg/max(hi[0]-lo[0],hi[2]-lo[2]); v=(v-[(lo[0]+hi[0])/2,lo[1],(lo[2]+hi[2])/2])*k
_,g=np.unique(np.floor(v/cel).astype(int),axis=0,return_inverse=True); g=g.ravel(); q=np.bincount(g)[:,None]
def media(a): return np.stack([np.bincount(g,a[:,i]) for i in range(3)],1)/q
V,C=media(v),media(c); F=g[f]; F=F[(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,2]!=F[:,0])]
_,u=np.unique(np.sort(F,1),axis=0,return_index=True); F=F[u] # folha fina vira uma face só; o material mostra os dois lados
n=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); n*=np.where(n[:,1:2]<0,-1,1); N=np.zeros_like(V)
for i in range(3): np.add.at(N,F[:,i],n)
N+=[0,1e-9,0]; N/=np.linalg.norm(N,axis=1,keepdims=True); N=N*.6+[0,.6,0]; N/=np.linalg.norm(N,axis=1,keepdims=True)
us,ix=np.unique(F,return_inverse=True); V,N,C=V[us],N[us],C[us]; F=ix.reshape(-1,3)
B=np.stack([np.zeros(len(V)),np.minimum(np.hypot(V[:,0],V[:,2])/(larg/2),1)],1) # UV.y: quanto a parte balança no vento
buf=b'';vs=[];ac=[]
for a,ct,ty,tg in ((V.astype('<f4'),5126,'VEC3',34962),(N.astype('<f4'),5126,'VEC3',34962),(C.astype('<f4'),5126,'VEC3',34962),(B.astype('<f4'),5126,'VEC2',34962),(F.astype('<u4').ravel(),5125,'SCALAR',34963)):
    d=a.tobytes(); vs.append({'buffer':0,'byteOffset':len(buf),'byteLength':len(d),'target':tg}); buf+=d
    ac.append({'bufferView':len(vs)-1,'componentType':ct,'count':len(a),'type':ty}|({'min':a.min(0).tolist(),'max':a.max(0).tolist()} if len(ac)==0 else {}))
nm=os.path.splitext(os.path.basename(out))[0]
g={'asset':{'version':'2.0','generator':'incursao','copyright':'Comunidade do Meshy, CC0'},'scene':0,'scenes':[{'nodes':[0]}],'nodes':[{'name':nm,'mesh':0}],'meshes':[{'primitives':[{'attributes':{'POSITION':0,'NORMAL':1,'COLOR_0':2,'TEXCOORD_0':3},'indices':4,'material':0}]}],'materials':[{'name':nm,'doubleSided':True,'pbrMetallicRoughness':{'metallicFactor':0,'roughnessFactor':.9}}],'accessors':ac,'bufferViews':vs,'buffers':[{'byteLength':len(buf)}]}
js=json.dumps(g).encode(); js+=b' '*(-len(js)%4)
open(out,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(js)+len(buf))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(buf),b'BIN\0')+buf)
print(nm,len(F),'faces',len(V),'vértices',np.round(V.max(0)-V.min(0),2),os.path.getsize(out)//1024,'KB cor',np.round(C.mean(0),3))
