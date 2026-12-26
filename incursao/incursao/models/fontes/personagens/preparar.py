"""Do GLB com esqueleto do Meshy para models/corpo_<id>.glb.
Uso: preparar.py com_esqueleto.glb saida.glb [--relevo original.glb] [--bracadeira] [--cor 2048] [--n 1024]
Ossos sem rotação própria, nomes Mixamo, até 4 pesos por vértice, cor e relevo menores. Mostra as medidas para scripts/rig.gd."""
import sys,os,json,struct,io,argparse
import numpy as np
from PIL import Image
ap=argparse.ArgumentParser(); ap.add_argument('src'); ap.add_argument('out'); ap.add_argument('--relevo'); ap.add_argument('--bracadeira',action='store_true'); ap.add_argument('--cor',type=int,default=2048); ap.add_argument('--n',type=int,default=1024); ap.add_argument('--ombro',type=float,default=0,help='sobe a junta do ombro, em metros'); ap.add_argument('--tom',help='saturação,R,G,B: puxa a cor da roupa inteira'); ap.add_argument('--emblema',help='x0,x1,y0,y1 no peito, em frações da altura: pinta a bandeira do Brasil ali'); ap.add_argument('--apaga',help='mesma medida: cobre o que houver ali com a cor do tecido em volta'); A=ap.parse_args()
T={5120:'i1',5121:'u1',5122:'<i2',5123:'<u2',5125:'<u4',5126:'<f4'}; N={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
class G:
    def __init__(s,p):
        b=open(p,'rb').read(); L=struct.unpack('<I',b[12:16])[0]; s.j=json.loads(b[20:20+L]); s.b=b; s.o=28+L
    def acc(s,i):
        a=s.j['accessors'][i]; v=s.j['bufferViews'][a['bufferView']]; n=N[a['type']]; t=np.dtype(T[a['componentType']]); o=s.o+v.get('byteOffset',0)+a.get('byteOffset',0); st=v.get('byteStride',0) or t.itemsize*n
        r=np.lib.stride_tricks.as_strided(np.frombuffer(s.b,'u1',st*(a['count']-1)+t.itemsize*n,o),(a['count'],t.itemsize*n),(st,1)).copy().view(t).reshape(a['count'],n)
        if a.get('normalized'): r=r.astype(float)/np.iinfo(t).max
        return r
    def img(s,t):
        v=s.j['bufferViews'][s.j['images'][s.j['textures'][t]['source']]['bufferView']]; o=s.o+v.get('byteOffset',0); return Image.open(io.BytesIO(s.b[o:o+v['byteLength']])).convert('RGB')
g=G(A.src); q=g.j['meshes'][0]['primitives'][0]; at=q['attributes']
v=g.acc(at['POSITION']).astype(float); nr=g.acc(at['NORMAL']).astype(float); uv=g.acc(at['TEXCOORD_0']).astype(float); ix=g.acc(q['indices']).astype(int).reshape(-1,3); J=g.acc(at['JOINTS_0']).astype(int); W=g.acc(at['WEIGHTS_0']).astype(float)
sk=g.j['skins'][0]; jo=sk['joints']; nodes=g.j['nodes']; nome=[nodes[i]['name'].split(':')[-1] for i in jo]; pai={c:i for i,n in enumerate(nodes) for c in n.get('children',[])}
ib=g.acc(sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1); pos=np.linalg.inv(ib)[:,:3,3]
bom=[n for n in nome if n in('Hips','Spine','Spine1','Spine2','Neck','Head') or (n.startswith(('Left','Right')) and not n.endswith(('4','_End','End')))]
def dono(k): # osso extra: o peso sobe para o primeiro osso conhecido
    n=jo[k]
    while nodes[n]['name'].split(':')[-1] not in bom: n=pai[n]
    return bom.index(nodes[n]['name'].split(':')[-1])
mapa=np.array([dono(k) for k in range(len(jo))]); P=np.array([pos[nome.index(n)] for n in bom]); I={n:i for i,n in enumerate(bom)}
D=np.zeros((len(v),len(bom))); np.add.at(D,(np.arange(len(v))[:,None],mapa[J]),W); D/=np.maximum(D.sum(1,keepdims=True),1e-9)
lo,hi=v.min(0),v.max(0); mv=np.array([(P[I['LeftUpLeg']][0]+P[I['RightUpLeg']][0])/2,lo[1],0]); v-=mv; P-=mv
for k in('LeftArm','RightArm'): P[I[k]][1]+=A.ombro
# de quem cada osso é filho, só entre os que ficaram
def sobe(n):
    k=pai.get(jo[nome.index(n)])
    while k is not None and nodes[k].get('name','').split(':')[-1] not in bom: k=pai.get(k)
    return None if k is None else nodes[k]['name'].split(':')[-1]
PA={n:sobe(n) for n in bom}
# mão colada na calça no modelo original: cada ponto fica só com um lado, e as faces que ligavam os dois saem
mao=np.array([n.endswith('ForeArm') or 'Hand' in n for n in bom]); resto=np.array([n in('Hips','Spine','Spine1') or n.endswith(('UpLeg','Leg')) for n in bom])
wm,wr=D[:,mao].sum(1),D[:,resto].sum(1); mix=(wm>.02)&(wr>.02); D[np.ix_(mix&(wm>=wr),resto)]=0; D[np.ix_(mix&(wm<wr),mao)]=0; D/=np.maximum(D.sum(1,keepdims=True),1e-9)
wm,wr=D[:,mao].sum(1)>.5,D[:,resto].sum(1)>.5; cola=wm[ix].any(1)&wr[ix].any(1); ponte=ix[cola]; ix=ix[~cola]
# retalhos que sobraram do lado errado: pedaços soltos, pequenos e longe do osso a que se prendem
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
_,sol=np.unique(np.round(v,5),axis=0,return_inverse=True); sol=sol.ravel(); fs=sol[ix]; K=sol.max()+1
_,lab=connected_components(coo_matrix((np.ones(len(fs)*2),(np.r_[fs[:,0],fs[:,1]],np.r_[fs[:,1],fs[:,2]])),(K,K)),directed=False)
lf=lab[fs[:,0]]; cont=np.bincount(lf,minlength=lab.max()+1); fora=np.zeros(len(ix),bool)
if cola.any():
    toca=set(lab[sol[np.unique(g.acc(q['indices']).astype(int).reshape(-1,3)[cola])]])
    for c_ in toca:
        if 0<cont[c_]<400: fora|=lf==c_
    print('separadas',int(cola.sum()),'faces; retalhos',int(fora.sum()),end=' | ')
ix=ix[~fora]
# tampa os furos: cada contorno aberto vira um leque, na cor do tecido em volta
if cola.any():
    im0=g.img(g.j['materials'][0]['pbrMetallicRoughness']['baseColorTexture']['index']).resize((1024,1024)); cor=np.asarray(im0).astype(float)
    _,sol=np.unique(np.round(v,5),axis=0,return_inverse=True); sol=sol.ravel(); perto=set(sol[ponte].ravel()); meia={}
    for t in ix:
        for x,y in((t[0],t[1]),(t[1],t[2]),(t[2],t[0])): meia[(sol[x],sol[y])]=(x,y)
    solta=[(k,e) for k,e in meia.items() if (k[1],k[0]) not in meia and (k[0] in perto or k[1] in perto)]
    if solta:
        ks=np.array([k for k,_ in solta]); K=sol.max()+1; _,gr=connected_components(coo_matrix((np.ones(len(ks)),(ks[:,0],ks[:,1])),(K,K)),directed=False); fu=0
        for c_ in set(gr[ks[:,0]]):
            es=[e for k,e in solta if gr[k[0]]==c_]
            if len(es)<3: continue
            vs_=np.unique(np.array(es)); px=cor[(uv[vs_,1]*1023).astype(int)%1024,(uv[vs_,0]*1023).astype(int)%1024]; u_=uv[vs_[np.argmin(abs(px-np.median(px,0)).sum(1))]]
            base=len(v); n_=len(vs_); de={a:base+i for i,a in enumerate(vs_)}
            v=np.vstack([v,v[vs_],v[vs_].mean(0)]); nr=np.vstack([nr,nr[vs_],nr[vs_].mean(0)]); D=np.vstack([D,D[vs_],D[vs_].mean(0)]); uv=np.vstack([uv,np.tile(u_,(n_+1,1))])
            ix=np.vstack([ix,[[de[y],de[x],base+n_] for x,y in es]]); fu+=1
        print('furos tampados',fu,end=' | ')
top=np.argsort(-D,1)[:,:4]; tw=np.take_along_axis(D,top,1); tw/=tw.sum(1,keepdims=True)
m=g.j['materials'][0]; col=g.img(m['pbrMetallicRoughness']['baseColorTexture']['index']); nor=g.img(m['normalTexture']['index']) if 'normalTexture' in m else None
if A.relevo: o=G(A.relevo); mo=o.j['materials'][0]; nor=o.img(mo['normalTexture']['index']) if 'normalTexture' in mo else nor
col=col.resize((min(A.cor,col.width),)*2,Image.LANCZOS); S=col.width; c=np.asarray(col).astype(float)/255
if A.bracadeira: # faixa vermelha em volta dos dois braços, pintada na textura
    band=np.zeros((S,S)); H=hi[1]-lo[1]
    for k in('Left','Right'):
        a,e=P[I[k+'Arm']],P[I[k+'ForeArm']]; L=np.linalg.norm(e-a); d=(e-a)/L; arm=D[:,I[k+'Arm']]+D[:,I[k+'ForeArm']]
        for tri in ix[(arm[ix].min(1)>.45)]:
            t=((v[tri]-a)@d)/L
            if t.max()<.38 or t.min()>.72: continue
            u=uv[tri]*S; x0,y0=np.floor(u.min(0)).astype(int)-1; x1,y1=np.ceil(u.max(0)).astype(int)+2; X,Y=np.meshgrid(np.arange(x0,x1)+.5,np.arange(y0,y1)+.5)
            den=(u[1,1]-u[2,1])*(u[0,0]-u[2,0])+(u[2,0]-u[1,0])*(u[0,1]-u[2,1])
            if abs(den)<1e-9: continue
            l0=((u[1,1]-u[2,1])*(X-u[2,0])+(u[2,0]-u[1,0])*(Y-u[2,1]))/den; l1=((u[2,1]-u[0,1])*(X-u[2,0])+(u[0,0]-u[2,0])*(Y-u[2,1]))/den; l2=1-l0-l1; ins=(l0>-.2)&(l1>-.2)&(l2>-.2); z=l0*t[0]+l1*t[1]+l2*t[2]; on=ins&(z>.42)&(z<.66)
            band[(Y[on]).astype(int)%S,(X[on]).astype(int)%S]=1
    lum=(c@[.3,.59,.11])[...,None]; r=np.clip(lum*.75+.22,0,1)*np.array([.86,.09,.06]); c=c*(1-band[...,None])+r*band[...,None]; print('braçadeira %.3f'%band.mean(),end=' ')
def peito(faixa): # pontos da textura numa região do peito: (linha, coluna, x de 0 a 1, y de 0 a 1)
    x0,x1,y0,y1=[float(t)*(hi[1]-lo[1]) for t in faixa.split(',')]; out=[]
    f=v[ix]; m=f.mean(1); fn=np.cross(f[:,1]-f[:,0],f[:,2]-f[:,0]); on=(m[:,2]>0)&(f[:,:,0].max(1)>x0)&(f[:,:,0].min(1)<x1)&(f[:,:,1].max(1)>y0)&(f[:,:,1].min(1)<y1)&(np.abs(fn[:,2])>.5*np.linalg.norm(fn,axis=1))
    for tri in ix[on]:
        u=uv[tri]*S; a0,b0=np.floor(u.min(0)).astype(int)-1; a1,b1=np.ceil(u.max(0)).astype(int)+2; X,Y=np.meshgrid(np.arange(a0,a1)+.5,np.arange(b0,b1)+.5); den=(u[1,1]-u[2,1])*(u[0,0]-u[2,0])+(u[2,0]-u[1,0])*(u[0,1]-u[2,1])
        if abs(den)<1e-9: continue
        l0=((u[1,1]-u[2,1])*(X-u[2,0])+(u[2,0]-u[1,0])*(Y-u[2,1]))/den; l1=((u[2,1]-u[0,1])*(X-u[2,0])+(u[0,0]-u[2,0])*(Y-u[2,1]))/den; l2=1-l0-l1; q=l0[...,None]*v[tri[0]]+l1[...,None]*v[tri[1]]+l2[...,None]*v[tri[2]]
        k=(l0>-.1)&(l1>-.1)&(l2>-.1)&(q[...,0]>x0)&(q[...,0]<x1)&(q[...,1]>y0)&(q[...,1]<y1); out.append(np.stack([Y[k].astype(int)%S,X[k].astype(int)%S,(q[...,0][k]-x0)/(x1-x0),(q[...,1][k]-y0)/(y1-y0)],1))
    return np.vstack(out)
if A.tom:
    sat,r_,g_,b_=[float(t) for t in A.tom.split(',')]; lum=(c@[.3,.59,.11])[...,None]; pele=((c[...,0]>c[...,1]*1.22)&(c[...,1]>c[...,2]*1.05)&(c[...,0]>.45)&(c[...,2]>.28))[...,None]; c=np.where(pele,c*.72,(lum+(c-lum)*sat)*np.array([r_,g_,b_])).clip(0,1)
if A.apaga or A.emblema:
    q=peito(A.apaga or A.emblema); i,j=q[:,0].astype(int),q[:,1].astype(int); lum=(c[i,j]@[.3,.59,.11])[:,None]
    if A.emblema: # verde, losango, círculo; a trama do tecido continua por baixo
        x,y=(q[:,2]-.5)*20,(q[:,3]-.5)*14; cor=np.tile([.02,.36,.14],(len(q),1)); cor[np.abs(x)/8.3+np.abs(y)/5.3<1]=[.86,.66,.05]; cor[np.hypot(x,y)<3.5]=[.05,.12,.40]; c[i,j]=cor*(.72+.5*lum)
    else: base=np.median(c[i,j],0); c[i,j]=base*(.85+.3*(lum-lum.mean()))
    print('peito',len(q),'pontos',end=' | ')
def jpg(im,q=92): f=io.BytesIO(); im.save(f,'JPEG',quality=q); return f.getvalue()
ims=[('cor',jpg(Image.fromarray((c.clip(0,1)*255).astype('u1'))))]
if nor: ims.append(('relevo',jpg(nor.resize((A.n,A.n),Image.LANCZOS),94)))
buf=b'';vs=[];ac=[]
def add(a,ct,ty,tg=None,mm=False):
    global buf; d=a.tobytes(); vs.append({'buffer':0,'byteOffset':len(buf),'byteLength':len(d),**({'target':tg} if tg else {})}); buf+=d+b'\0'*(-len(d)%4); ac.append({'bufferView':len(vs)-1,'componentType':ct,'count':len(a),'type':ty,**({'min':a.min(0).tolist(),'max':a.max(0).tolist()} if mm else {})}); return len(ac)-1
nr/=np.maximum(np.linalg.norm(nr,axis=1,keepdims=True),1e-9)
A2={'POSITION':add(v.astype('<f4'),5126,'VEC3',34962,True),'NORMAL':add(nr.astype('<f4'),5126,'VEC3',34962),'TEXCOORD_0':add(uv.astype('<f4'),5126,'VEC2',34962),'JOINTS_0':add(top.astype('u1'),5121,'VEC4',34962),'WEIGHTS_0':add(tw.astype('<f4'),5126,'VEC4',34962)}; ia=add(ix.astype('<u4').ravel(),5125,'SCALAR',34963)
M=np.tile(np.eye(4,dtype='<f4'),(len(bom),1,1)); M[:,3,:3]=-P; im=add(M.astype('<f4').reshape(-1,16),5126,'MAT4'); IM=[]
for n,d in ims: vs.append({'buffer':0,'byteOffset':len(buf),'byteLength':len(d)}); buf+=d+b'\0'*(-len(d)%4); IM.append({'bufferView':len(vs)-1,'mimeType':'image/jpeg','name':n})
ns=[{'name':'mixamorig_'+n,'translation':[float(x) for x in (P[i]-(P[I[PA[n]]] if PA[n] else 0))],**({'children':[I[k] for k in bom if PA[k]==n]} if any(PA[k]==n for k in bom) else {})} for i,n in enumerate(bom)]+[{'name':'corpo','mesh':0,'skin':0}]
mt={'name':'corpo','pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicFactor':0,'roughnessFactor':.85}}
if nor: mt['normalTexture']={'index':1}
j={'asset':{'version':'2.0','generator':'incursao'},'scene':0,'scenes':[{'nodes':[I['Hips'],len(bom)]}],'nodes':ns,'meshes':[{'primitives':[{'attributes':A2,'indices':ia,'material':0}]}],'skins':[{'joints':list(range(len(bom))),'inverseBindMatrices':im,'skeleton':I['Hips']}],'materials':[mt],'textures':[{'source':i} for i in range(len(IM))],'images':IM,'accessors':ac,'bufferViews':vs,'buffers':[{'byteLength':len(buf)}]}
js=json.dumps(j).encode(); js+=b' '*(-len(js)%4); open(A.out,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(js)+len(buf))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(buf),b'BIN\0')+buf)
# medidas em metros para uma pessoa de 1,80 m
k=1.8/(hi[1]-lo[1]); piv=P[I['LeftArm']][1]*k-.5; tr=D[:,[I[n] for n in('Hips','Spine','Spine1','Spine2') if n in I]].sum(1)>.8; w=v*k; y=w[:,1]-piv; ang=np.abs(np.arctan2(w[:,0],w[:,2])); f=tr&(ang<.6)&(y>.08)&(y<.42); bk=tr&(np.abs(np.arctan2(w[:,0],-w[:,2]))<.6)&(y>.05)&(y<.5)
raio=np.hypot(w[:,0],w[:,2]); print(f"{os.path.basename(A.out)} {len(ix)} faces {len(bom)} ossos {os.path.getsize(A.out)//1024} KB | frente {np.percentile(raio[f],99.5):.3f} costas {np.percentile(raio[bk],99.5):.3f} ombro {abs(P[I['RightArm']][0])*k:.3f} braço {np.linalg.norm(P[I['RightArm']]-P[I['RightForeArm']])*k:.3f}+{np.linalg.norm(P[I['RightForeArm']]-P[I['RightHand']])*k:.3f} coxa {np.linalg.norm(P[I['RightUpLeg']]-P[I['RightLeg']])*k:.3f} cabeça(osso) {P[I['Head']][1]/(hi[1]-lo[1]):.3f} pai do peito {PA['LeftShoulder']}")
