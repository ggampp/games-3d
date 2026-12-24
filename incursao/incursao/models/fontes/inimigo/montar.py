"""Monta o inimigo: esqueleto, pesos e textura. Uso: montar.py original.glb saida.glb"""
import sys,json,struct,io; sys.path.insert(0,'.')
import numpy as np
from PIL import Image
from scipy.sparse import coo_matrix
from ler import ler
v,nr,uv,ix,full=ler(); base=full[:,1].min(); v[:,1]-=base; full=full.copy(); full[:,1]-=base
cz=lambda x,y,r=.05:float(np.median(full[(abs(full[:,0]-x)<r)&(abs(full[:,1]-y)<r)][:,2])) # profundidade
mid=lambda x,y,r=.04:(lambda q:float((q.min()+q.max())/2))(full[(abs(full[:,0]-x)<r)&(abs(full[:,1]-y)<r)][:,2])
J={'Hips':(None,(0,.96,-.02)),'Spine':('Hips',(0,1.06,-.03)),'Spine1':('Spine',(0,1.18,-.04)),'Spine2':('Spine1',(0,1.32,-.05)),'Neck':('Spine2',(0,1.53,-.06)),'Head':('Neck',(0,1.62,-.05))}
for s,k in ((1,'Left'),(-1,'Right')):
    P=lambda x,y:(s*x,y,mid(s*x,y))
    sh=(s*.225,1.43,-.06)
    J[k+'Shoulder']=('Spine2',(s*.07,1.49,-.06)); J[k+'Arm']=(k+'Shoulder',sh)
    J[k+'ForeArm']=(k+'Arm',P(.415,1.245)); J[k+'Hand']=(k+'ForeArm',P(.585,1.065))
    a=P(.638,1.0); J[k+'HandMiddle1']=(k+'Hand',a); J[k+'HandMiddle2']=(k+'HandMiddle1',(s*.658,.955,a[2]+.005)); J[k+'HandMiddle3']=(k+'HandMiddle2',(s*.655,.920,a[2]+.008))
    t=P(.575,1.02); J[k+'HandThumb1']=(k+'Hand',t); J[k+'HandThumb2']=(k+'HandThumb1',(s*.565,.985,t[2]+.004))
    J[k+'UpLeg']=('Hips',(s*.115,.90,-.02)); J[k+'Leg']=(k+'UpLeg',(s*.155,.52,-.015)); J[k+'Foot']=(k+'Leg',(s*.18,.13,-.075)); J[k+'ToeBase']=(k+'Foot',(s*.205,.035,.09))
names=list(J); pos=np.array([J[n][1] for n in names]); I={n:i for i,n in enumerate(names)}
for n in ('LeftForeArm','LeftHand','RightForeArm','RightHand','LeftHandMiddle1'): print(n,np.round(J[n][1],3))
ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
W=np.zeros((len(v),len(names)))
x,y,z=v.T; ax=abs(x)
def along(p,q,r): # coordenada ao longo da bissetriz da junta q
    d=(q-p)/np.linalg.norm(q-p)+(r-q)/np.linalg.norm(r-q); return (v-q)@(d/np.linalg.norm(d))
# braço: fora da linha que vai da axila ao ombro
lim=np.interp(y,[0,1.05,1.06,1.26,1.28,1.52,2],[.50,.50,.50,.292,.235,.205,.205])
wid=np.interp(y,[0,1.2,1.30,1.5],[.004,.006,.035,.06])
arm=ss(-1,1,(ax-lim)/wid)*(y<1.56)
arm[y<.87]=0
leg=1-ss(.83,.95,y+ .10*np.clip(ax-.05,0,.1)); leg[(arm>.5)]=0
head=ss(1.555,1.645,y-.25*np.clip(z,0,.1))*(1-arm)
trunk=(1-arm)*(1-leg)*(1-head)
W[:,I['Hips']]=trunk*(1-ss(1.0,1.12,y)); W[:,I['Spine2']]=trunk*ss(1.0,1.12,y); W[:,I['Head']]=head
for s,k in ((1,'Left'),(-1,'Right')):
    side=(x*s>0); g=lambda n:pos[I[k+n]]
    e=ss(-.055,.055,along(g('Arm'),g('ForeArm'),g('Hand'))); h=ss(-.03,.03,along(g('ForeArm'),g('Hand'),g('HandMiddle1')))
    A=arm*side
    W[:,I[k+'Arm']]+=A*(1-e); W[:,I[k+'ForeArm']]+=A*e*(1-h)
    H=A*h; th=((ax<.600)&(y<1.035)|(ax<.585)&(y<1.045))*1.0
    d1=ss(-.015,.015,along(g('Hand'),g('HandMiddle1'),g('HandMiddle2'))); d2=ss(-.012,.012,along(g('HandMiddle1'),g('HandMiddle2'),g('HandMiddle3'))); d3=ss(-.01,.01,(v-g('HandMiddle3'))@np.array([0,-1.,0]))
    F=H*(1-th); W[:,I[k+'Hand']]+=F*(1-d1); W[:,I[k+'HandMiddle1']]+=F*d1*(1-d2); W[:,I[k+'HandMiddle2']]+=F*d1*d2*(1-d3); W[:,I[k+'HandMiddle3']]+=F*d1*d2*d3
    t1=ss(.985-.01,.985+.01,y); W[:,I[k+'HandThumb1']]+=H*th*t1; W[:,I[k+'HandThumb2']]+=H*th*(1-t1)
    # pernas: mistura pequena no meio
    m=ss(-.02,.02,x*s) ; L=leg*m
    kn=ss(-.07,.07,along(g('UpLeg'),g('Leg'),g('Foot'))); an=ss(-.035,.035,.15-y); to=ss(-.03,.03,z-.06)*(y<.12)
    W[:,I[k+'UpLeg']]+=L*(1-kn); W[:,I[k+'Leg']]+=L*kn*(1-an); W[:,I[k+'Foot']]+=L*kn*an*(1-to); W[:,I[k+'ToeBase']]+=L*kn*an*to
W/=np.maximum(W.sum(1,keepdims=True),1e-9)
# suaviza na malha, unindo vértices repetidos nas emendas da textura
_,w=np.unique(np.round(v,5),axis=0,return_inverse=True); w=w.ravel(); n=w.max()+1; f=w[ix]
r=np.concatenate([f[:,a] for a in (0,1,2,1,2,0)]); c=np.concatenate([f[:,a] for a in (1,2,0,0,1,2)])
M=coo_matrix((np.ones(len(r)),(r,c)),(n,n)).tocsr(); M.data[:]=1; D=np.maximum(np.asarray(M.sum(1)).ravel(),1)
U=np.zeros((n,len(names))); cnt=np.zeros(n); np.add.at(U,w,W); np.add.at(cnt,w,1); U/=cnt[:,None]
for _ in range(4): U=.5*U+.5*(M@U)/D[:,None]
W=U[w]; top=np.argsort(-W,1)[:,:4]; tw=np.take_along_axis(W,top,1); tw/=tw.sum(1,keepdims=True)
# texturas
b=open(sys.argv[1],'rb').read(); jl=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+jl]); bo=20+jl+8
def img(t): 
    bv=j['bufferViews'][j['images'][j['textures'][t]['source']]['bufferView']]; o=bo+bv.get('byteOffset',0); return Image.open(io.BytesIO(b[o:o+bv['byteLength']])).convert('RGB')
mt=j['materials'][0]; col=img(mt['pbrMetallicRoughness']['baseColorTexture']['index']); nor=img(mt['normalTexture']['index']); print('textura',col.size)
S=1024; col=np.asarray(col.resize((S,S),Image.LANCZOS)).astype(float)/255; nor=nor.resize((S,S),Image.LANCZOS); dob=np.asarray(nor).astype(float)[...,2:]/255; col=col*np.clip(1-(1-dob)*1.1,.55,1)
# posição 3D de cada ponto da textura, para pintar a braçadeira
band=np.zeros((S,S)); 
for tri in ix:
    p=v[tri]; ok=False
    for s,k in ((1,'Left'),(-1,'Right')):
        a,q=pos[I[k+'Arm']],pos[I[k+'ForeArm']]; d=(q-a)/np.linalg.norm(q-a)
        t=(p-a)@d
        if t.max()<.085 or t.min()>.165 or (p[:,0]*s).min()<.24 or W[tri][:,I[k+'Arm']].min()<.3: continue
        u=uv[tri]*S; x0,y0=np.floor(u.min(0)).astype(int)-1; x1,y1=np.ceil(u.max(0)).astype(int)+2
        X,Y=np.meshgrid(np.arange(x0,x1)+.5,np.arange(y0,y1)+.5)
        den=(u[1,1]-u[2,1])*(u[0,0]-u[2,0])+(u[2,0]-u[1,0])*(u[0,1]-u[2,1])
        if abs(den)<1e-9: continue
        l0=((u[1,1]-u[2,1])*(X-u[2,0])+(u[2,0]-u[1,0])*(Y-u[2,1]))/den; l1=((u[2,1]-u[0,1])*(X-u[2,0])+(u[0,0]-u[2,0])*(Y-u[2,1]))/den; l2=1-l0-l1
        ins=(l0>-.35)&(l1>-.35)&(l2>-.35); T=l0*t[0]+l1*t[1]+l2*t[2]; on=ins&(T>.09)&(T<.16)
        yy=(Y[on]).astype(int)%S; xx=(X[on]).astype(int)%S; band[yy,xx]=1
lum=(col@[.3,.59,.11])[...,None]; g=(lum*.75+col*.25)*np.array([.62,.65,.70])
red=np.clip(lum*1.5+.12,0,1)*np.array([.80,.10,.07]); out=g*(1-band[...,None])+red*band[...,None]
print('braçadeira',band.mean().round(4))
def jpg(a,q=92): o=io.BytesIO(); a.save(o,'JPEG',quality=q); return o.getvalue()
cb=jpg(Image.fromarray((out.clip(0,1)*255).astype('uint8'))); nb=jpg(nor)
# grava o GLB
buf=b''; views=[]; acc=[]
def add(a,ct,ty,tgt=None,mm=False):
    global buf; d=a.tobytes(); views.append({'buffer':0,'byteOffset':len(buf),'byteLength':len(d),**({'target':tgt} if tgt else {})}); buf+=d+b'\0'*(-len(d)%4)
    acc.append({'bufferView':len(views)-1,'componentType':ct,'count':len(a),'type':ty,**({'min':a.min(0).tolist(),'max':a.max(0).tolist()} if mm else {})}); return len(acc)-1
fn=np.cross(v[ix[:,1]]-v[ix[:,0]],v[ix[:,2]]-v[ix[:,0]])
if (fn*nr[ix].sum(1)).sum(1).mean()<0: fn=-fn # sentido das faces do Godot é horário
    
sm=np.zeros((n,3)); [np.add.at(sm,f[:,i],fn) for i in range(3)]; nrn=sm[w]
nrn=nrn/np.maximum(np.linalg.norm(nrn,axis=1,keepdims=True),1e-9)
if np.einsum('ij,ij->i',np.cross(v[ix[:,1]]-v[ix[:,0]],v[ix[:,2]]-v[ix[:,0]]),nr[ix].sum(1)).mean()<0: ix=ix[:,::-1].copy(); print('faces viradas para o padrão glTF')
at={'POSITION':add(v.astype('<f4'),5126,'VEC3',34962,True),'NORMAL':add(nrn.astype('<f4'),5126,'VEC3',34962),'TEXCOORD_0':add(uv.astype('<f4'),5126,'VEC2',34962),'JOINTS_0':add(top.astype('u1'),5121,'VEC4',34962),'WEIGHTS_0':add(tw.astype('<f4'),5126,'VEC4',34962)}
ia=add(ix.astype('<u4').ravel(),5125,'SCALAR',34963)
ib=np.tile(np.eye(4,dtype='<f4'),(len(names),1,1)); ib[:,3,:3]=-pos; ibm=add(ib.astype('<f4').reshape(-1,16),5126,'MAT4')
im=[]
for d in (cb,): views.append({'buffer':0,'byteOffset':len(buf),'byteLength':len(d)}); buf+=d+b'\0'*(-len(d)%4); im.append({'bufferView':len(views)-1,'mimeType':'image/jpeg','name':['cor','normal'][len(im)]})
nodes=[]
for n in names:
    p=J[n][0]; t=np.array(J[n][1])-(np.array(J[p][1]) if p else 0); ch=[I[m] for m in names if J[m][0]==n]
    nodes.append({'name':'mixamorig_'+n,'translation':[float(a) for a in t],**({'children':ch} if ch else {})})
nodes.append({'name':'corpo','mesh':0,'skin':0}); 
g={'asset':{'version':'2.0','generator':'incursao','copyright':'Tactical Operator, de bitstyler (Meshy Community, CC0)'},'scene':0,'scenes':[{'nodes':[0,len(names)]}],'nodes':nodes,'meshes':[{'primitives':[{'attributes':at,'indices':ia,'material':0}]}],'skins':[{'joints':list(range(len(names))),'inverseBindMatrices':ibm,'skeleton':0}],
'materials':[{'name':'inimigo','pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicFactor':0,'roughnessFactor':.85}}],'textures':[{'source':0}],'images':im,'accessors':acc,'bufferViews':views,'buffers':[{'byteLength':len(buf)}]}
js=json.dumps(g).encode(); js+=b' '*(-len(js)%4)
open(sys.argv[2],'wb').write(struct.pack('<4sII',b'glTF',2,28+len(js)+len(buf))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(buf),b'BIN\0')+buf)
Image.fromarray((out.clip(0,1)*255).astype('uint8')).save('cor.png')
