"""Junta a malha reduzida (../inimigo/reduzir.gd) e a cor original em um GLB pequeno, para receber esqueleto no Meshy.
Uso: empacotar.py original.glb malha.bin saida.glb"""
import sys,os,json,struct,io; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','inimigo'))
import numpy as np
from PIL import Image
from ler import ler
v,n,uv,ix,_=ler(sys.argv[2]); v-=[(v[:,0].min()+v[:,0].max())/2,v[:,1].min(),0]
if np.einsum('ij,ij->i',np.cross(v[ix[:,1]]-v[ix[:,0]],v[ix[:,2]]-v[ix[:,0]]),n[ix].sum(1)).mean()<0: ix=ix[:,::-1].copy()
b=open(sys.argv[1],'rb').read(); L=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+L]); bo=28+L
t=j['materials'][0]['pbrMetallicRoughness']['baseColorTexture']['index']; bv=j['bufferViews'][j['images'][j['textures'][t]['source']]['bufferView']]; o=bo+bv.get('byteOffset',0)
im=Image.open(io.BytesIO(b[o:o+bv['byteLength']])).convert('RGB'); im.thumbnail((2048,2048),Image.LANCZOS); f=io.BytesIO(); im.save(f,'JPEG',quality=92)
buf=b'';vs=[];ac=[]
def add(a,ct,ty,mm=False):
    global buf; d=a.tobytes(); vs.append({'buffer':0,'byteOffset':len(buf),'byteLength':len(d)}); buf+=d+b'\0'*(-len(d)%4); ac.append({'bufferView':len(vs)-1,'componentType':ct,'count':len(a),'type':ty,**({'min':a.min(0).tolist(),'max':a.max(0).tolist()} if mm else {})}); return len(ac)-1
at={'POSITION':add(v.astype('<f4'),5126,'VEC3',True),'NORMAL':add(n.astype('<f4'),5126,'VEC3'),'TEXCOORD_0':add(uv.astype('<f4'),5126,'VEC2')}; ia=add(ix.astype('<u4').ravel(),5125,'SCALAR')
d=f.getvalue(); vs.append({'buffer':0,'byteOffset':len(buf),'byteLength':len(d)}); buf+=d+b'\0'*(-len(d)%4)
g={'asset':{'version':'2.0'},'scene':0,'scenes':[{'nodes':[0]}],'nodes':[{'mesh':0}],'meshes':[{'primitives':[{'attributes':at,'indices':ia,'material':0}]}],'materials':[{'pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicFactor':0,'roughnessFactor':.85}}],'textures':[{'source':0}],'images':[{'bufferView':len(vs)-1,'mimeType':'image/jpeg'}],'accessors':ac,'bufferViews':vs,'buffers':[{'byteLength':len(buf)}]}
js=json.dumps(g).encode(); js+=b' '*(-len(js)%4); open(sys.argv[3],'wb').write(struct.pack('<4sII',b'glTF',2,28+len(js)+len(buf))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(buf),b'BIN\0')+buf)
print(os.path.basename(sys.argv[3]),len(ix),'faces',len(v),'vértices',im.size,os.path.getsize(sys.argv[3]),'bytes')
