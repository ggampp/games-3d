"""Transforma uma árvore esculpida (milhões de triângulos) em peças leves para o jogo.
Uso: arvore.py volume original.glb trabalho/ nome [matiz_da_folha=60] [corte_do_pé=0] [preencher_até=1.15]
     (Godot) reduzir_tronco.gd -- trabalho/nome.vol trabalho/nome.red 3600 700
     arvore.py montar trabalho/ nome saida_modelos/ saida_texturas/
Sai: arvore_nome.glb com casca, casca_leve, folhas e folhas_leve (altura 1, pé na origem),
nome_copa.png (tufos recortados da copa original), nome_casca.png e nome_casca_n.png."""
import sys,json,io,os,struct
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import cKDTree
from scipy.cluster.vq import kmeans2
Image.MAX_IMAGE_PIXELS=None
VOX=1/290; TUFOS=98; LADO=14; ATLAS=2048

def abrir(src):
    b=np.memmap(src,np.uint8,'r'); jl=int(b[12:16].view('<u4')[0]); j=json.loads(b[20:20+jl].tobytes()); bo=28+jl
    def acc(i):
        a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
        t={5126:'<f4',5125:'<u4',5123:'<u2'}[a['componentType']]; o=bo+v.get('byteOffset',0)+a.get('byteOffset',0)
        r=np.frombuffer(b[o:o+a['count']*n*np.dtype(t).itemsize].tobytes(),t); return r.reshape(-1,n) if n>1 else r
    p=j['meshes'][0]['primitives'][0]; V=acc(p['attributes']['POSITION']); T=acc(p['attributes']['TEXCOORD_0']); I=acc(p['indices']).reshape(-1,3).astype(np.int64)
    t=j['materials'][0]['pbrMetallicRoughness']['baseColorTexture']['index']; v=j['bufferViews'][j['images'][j['textures'][t]['source']]['bufferView']]; o=bo+v.get('byteOffset',0)
    im=np.asarray(Image.open(io.BytesIO(b[o:o+v['byteLength']].tobytes())).convert('RGB')); H,W=im.shape[:2]
    C=V[I].mean(1); uv=T[I].mean(1); col=im[(uv[:,1]%1*H).astype(int).clip(0,H-1),(uv[:,0]%1*W).astype(int).clip(0,W-1)]
    n=np.cross(V[I[:,1]]-V[I[:,0]],V[I[:,2]]-V[I[:,0]]); n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-12)
    return C.astype('f4'),col,n.astype('f4')

def redes(f):
    """Surface nets: superfície do volume em 0,5, um vértice por célula que ela cruza."""
    s=f>0.5; c=np.zeros(np.array(f.shape)-1,'u1')
    for d in np.ndindex(2,2,2): c+=s[d[0]:f.shape[0]-1+d[0],d[1]:f.shape[1]-1+d[1],d[2]:f.shape[2]-1+d[2]]
    cel=np.argwhere((c>0)&(c<8)); idx=-np.ones(c.shape,'i4'); idx[tuple(cel.T)]=np.arange(len(cel)); P=np.zeros((len(cel),3)); k=np.zeros(len(cel))
    for ax in range(3):
        for u,w in np.ndindex(2,2):
            a=np.insert(np.array([u,w]),ax,0); b=np.insert(np.array([u,w]),ax,1); fa=f[tuple((cel+a).T)]; fb=f[tuple((cel+b).T)]; m=(fa>0.5)!=(fb>0.5)
            t=np.where(m,(0.5-fa)/np.where(m,fb-fa,1),0); P+=np.where(m[:,None],a+(b-a)*t[:,None],0); k+=m
    P=cel+P/k[:,None]; F=[]
    for ax in range(3):
        o=[i for i in range(3) if i!=ax]; a=np.moveaxis(s,ax,0); m=np.moveaxis(a[:-1]!=a[1:],0,ax); e=np.argwhere(m); e=e[(e[:,o[0]]>0)&(e[:,o[1]]>0)&(e[:,o[0]]<c.shape[o[0]])&(e[:,o[1]]<c.shape[o[1]])]
        d0=np.eye(3,dtype=int)[o[0]]; d1=np.eye(3,dtype=int)[o[1]]; q=np.stack([idx[tuple((e-x).T)] for x in (d0+d1,d1,0*d0,d0)],1); out=s[tuple(e.T)]^(ax==1)
        q[~out]=q[~out][:,::-1]; F+=[q[:,[0,1,2]],q[:,[0,2,3]]]
    return P,np.concatenate(F)

def volume(src,trab,nome,corte=60.,pe=0.,sobe=1.15): # sobe: até onde o tronco é preenchido, em alturas do começo da copa
    C,col,n=abrir(src); lo=C[:,1].min(); C=C.copy(); C[:,1]-=lo; alt=C[:,1].max(); C/=alt
    f=col.astype('f4'); hue=np.degrees(np.arctan2(np.sqrt(3)*(f[:,1]-f[:,2]),2*f[:,0]-f[:,1]-f[:,2])); folha=(hue>corte) if corte>0 else (hue<15)
    # vizinhança decide: mancha verde no tronco continua casca, risco pardo na folha continua folha
    g=np.floor(C/0.012).astype(int); g-=g.min(0); D=g.max(0)+1; key=np.ravel_multi_index(g.T,D); tot=np.bincount(key,minlength=D.prod()).reshape(D).astype('f4'); fo=np.bincount(key,folha,minlength=D.prod()).reshape(D).astype('f4')
    r=(nd.uniform_filter(fo,3)/np.maximum(nd.uniform_filter(tot,3),1e-6)).ravel()[key]; folha=r>0.5; folha&=C[:,1]>0.10
    fica=C[:,1]>pe; C,col,n,folha=C[fica],col[fica],n[fica],folha[fica]
    k=(~folha)&(C[:,1]>pe+0.03)&(C[:,1]<pe+0.09); C[:,[0,2]]-=np.median(C[k][:,[0,2]],0); C[:,1]-=pe
    # volume da madeira: casca marcada na grade e preenchida fatia a fatia nos três eixos
    B=C[~folha]; o=B.min(0)-VOX*5; g=np.floor((B-o)/VOX).astype(int); D=g.max(0)+6; s=np.zeros(D,bool); s[tuple(g.T)]=True; s=nd.binary_closing(s,np.ones((3,3,3))); cheio=s.copy()
    for ax in range(3):
        a=np.moveaxis(s,ax,0); c=np.moveaxis(cheio,ax,0)
        for i in range(len(a)):
            if a[i].any(): c[i]|=nd.binary_fill_holes(a[i])
    # tronco: a casca tem frestas, então cada fatia é fechada com folga antes de preencher
    topo=int((np.percentile(C[folha][:,1],3)*sobe-o[1])/VOX); bola=np.hypot(*np.mgrid[-7:8,-7:8])<=7.2; largo=max(60,int(0.2/VOX)); cx,cz=[int(-o[k]/VOX) for k in (0,2)]
    perto=np.hypot(*np.meshgrid(np.arange(D[0])-cx,np.arange(D[2])-cz,indexing='ij'))<largo
    miolo=np.stack([nd.binary_erosion(nd.binary_fill_holes(nd.binary_dilation(np.pad(s[:,max(0,i-2):i+3,:].any(1)&perto,8),bola)),bola)[8:-8,8:-8] for i in range(topo)],1); cheio[:,:topo]|=miolo
    grosso=nd.binary_opening(cheio,nd.generate_binary_structure(3,1),iterations=1); lab,q=nd.label(grosso,np.ones((3,3,3))); tam=np.bincount(lab.ravel()); tam[0]=0; bom=tam>=max(400,tam.max()*0.004); grosso=bom[lab]
    P,F=redes(nd.gaussian_filter(grosso.astype('f4'),0.75)); P=(P+0.5)*VOX+o
    # casca que não entrou no volume são galhinhos: vão junto com as folhas
    gord=nd.binary_dilation(grosso,iterations=2); dentro=np.zeros(len(C),bool); dentro[~folha]=gord[tuple(g.T)]
    np.savez(f'{trab}/{nome}.npz',C=C,col=col,n=n,folha=folha,dentro=dentro)
    with open(f'{trab}/{nome}.vol','wb') as h: h.write(struct.pack('<II',len(P),len(F)*3)); h.write(P.astype('<f4').tobytes()); h.write(F.astype('<i4').tobytes())
    print(f'{nome}: folhas {folha.mean():.0%}, galhinhos {((~folha)&~dentro).mean():.0%}, volume {len(F)} faces, largura/altura {np.ptp(C[:,0])/C[:,1].max():.2f}')

def preencher(rgb,ok):
    i=nd.distance_transform_edt(~ok,return_distances=False,return_indices=True); return rgb[tuple(i)]

def montar(trab,nome,modelos,texturas):
    z=np.load(f'{trab}/{nome}.npz'); C,col,n,folha,dentro=[z[k] for k in ('C','col','n','folha','dentro')]; rng=np.random.default_rng(3)
    hc=float(np.percentile(C[folha][:,1],3)) # onde a copa começa
    # casca desenrolada em volta do tronco
    t=dentro&(C[:,1]<hc); B=C[t]; y=(B[:,1]/hc*1024).astype(int).clip(0,1023); eixo=np.array([[np.median(B[(y>=i)&(y<i+64)][:,k]) if ((y>=i)&(y<i+64)).any() else 0 for k in (0,2)] for i in range(0,1024,64)]); eixo=nd.gaussian_filter1d(eixo,1.2,axis=0,mode='nearest')
    centro=lambda h:np.stack([np.interp(h/hc*16-0.5,np.arange(16),eixo[:,k]) for k in (0,1)],1)
    d=B[:,[0,2]]-centro(B[:,1]); raio=np.hypot(d[:,0],d[:,1]); u=((np.arctan2(d[:,1],d[:,0])/(2*np.pi))%1*512).astype(int)%512; perfil=np.array([np.percentile(raio[(y>=i)&(y<i+64)],60) for i in range(0,1024,64)])
    fora=raio>0.6*np.interp(B[:,1]/hc*16-0.5,np.arange(16),perfil); q=np.argsort(raio); q=q[fora[q]]; pele=np.zeros((1024,512,3),'u1'); ok=np.zeros((1024,512),bool); pele[y[q],u[q]]=col[t][q]; ok[y[q],u[q]]=True
    tri=np.tile(pele,(1,3,1)); pele=preencher(tri,np.tile(ok,(1,3)))[:,512:1024]; pele=np.stack([nd.median_filter(pele[...,k],5,mode='wrap') for k in range(3)],2); pele=pele[::-1]; Image.fromarray(pele).save(f'{texturas}/{nome}_casca.png')
    l=pele.astype('f4').mean(2); h=l-nd.gaussian_filter(l,24,mode='wrap'); h=nd.gaussian_filter(h,0.8,mode='wrap'); h=(h/(h.std()*7)+0.5).clip(0,1); gy,gx=np.gradient(nd.gaussian_filter(h,0.7,mode='wrap')); Image.fromarray((np.stack([0.5-gx*2.6,0.5+gy*2.6,h],2).clip(0,1)*255).astype('u1')).save(f'{texturas}/{nome}_casca_n.png')
    volta=2*np.pi*float(np.median(perfil[4:]))
    pecas={}
    b=open(f'{trab}/{nome}.red','rb').read(); nv,=struct.unpack('<I',b[:4]); P=np.frombuffer(b,'<f4',nv*3,4).reshape(-1,3).astype(float); o=4+nv*12
    for peca in ('casca','casca_leve'):
        ni,=struct.unpack('<I',b[o:o+4]); F=np.frombuffer(b,'<i4',ni,o+4).reshape(-1,3); o+=4+ni*4
        fn=np.cross(P[F[:,1]]-P[F[:,0]],P[F[:,2]]-P[F[:,0]]); vn=np.zeros_like(P)
        for k in range(3): np.add.at(vn,F[:,k],fn)
        vn/=np.maximum(np.linalg.norm(vn,axis=1,keepdims=True),1e-12); X=P[F]; N=vn[F]; UV=np.zeros((len(F),3,2)); baixo=X[:,:,1].max(1)<hc*1.02
        d=X[baixo][:,:,[0,2]]-centro(X[baixo][:,:,1].ravel()).reshape(-1,3,2); a=(np.arctan2(d[:,:,1],d[:,:,0])/(2*np.pi))%1; a=np.where((a.max(1)-a.min(1)>0.5)[:,None]&(a<0.5),a+1,a); UV[baixo]=np.stack([a,1-X[baixo][:,:,1]/hc],2)
        g=~baixo; m=np.abs(fn[g]).argmax(1); Xg=X[g]; h1=np.where((m==0)[:,None],Xg[:,:,2],Xg[:,:,0]); v1=np.where((m==1)[:,None],Xg[:,:,2],Xg[:,:,1]); w=np.abs((v1/hc*1.0)%1.3-0.65)/0.65*0.6+0.02; UV[g]=np.stack([h1/volta,w],2)
        R=np.hstack([X.reshape(-1,3),N.reshape(-1,3),UV.reshape(-1,2)]).astype('<f4'); U,inv=np.unique(np.round(R,5),axis=0,return_inverse=True); pecas[peca]=(U[:,:3],U[:,3:6],U[:,6:],None,None,inv.ravel())
    # copa: cada tufo vira dois cartões cruzados, pintados com os pontos do próprio original
    k=(folha|~dentro)&(C[:,1]>hc*0.8); L=C[k]; lc=col[k].astype('f4'); ln=n[k]; sub=L[rng.choice(len(L),24000)]; cen,_=kmeans2(sub,TUFOS,minit='++',seed=4,iter=25); quem=cKDTree(cen).query(L,workers=2)[1]; ordem=np.argsort(quem,kind='stable'); ini=np.searchsorted(quem[ordem],np.arange(TUFOS+1))
    px=ATLAS//LADO; ss=px*2; atlas=np.zeros((ATLAS,ATLAS,4),'u1'); meio=np.array([0,hc+(1-hc)*0.35,0]); meio[[0,2]]=np.median(L[:,[0,2]],0); largo=np.percentile(np.hypot(L[:,0]-meio[0],L[:,2]-meio[2]),95)
    copa={'folhas':[],'folhas_leve':[]}; tile=0
    for c in range(TUFOS):
        e=ordem[ini[c]:ini[c+1]]
        if len(e)<50: continue
        X=L[e]; m=X.mean(0); val,vec=np.linalg.eigh(np.cov((X-m).T)); ax=vec[:,::-1].T
        giro=np.radians(62 if c%2 else -62) # o segundo cartão cruza o primeiro inclinado: de perfil seria só uma lâmina
        for lado,(ei,ej,ez) in enumerate([(ax[0],ax[1],ax[2]),(ax[0],ax[1]*np.cos(giro)+ax[2]*np.sin(giro),ax[2]*np.cos(giro)-ax[1]*np.sin(giro))]):
            x,yy,zz=(X-m)@ei,(X-m)@ej,(X-m)@ez
            if ez[1]<0: zz=-zz # o lado de cima fica à vista
            x0,x1=np.percentile(x,[0.4,99.6]); y0,y1=np.percentile(yy,[0.4,99.6]); fx=(x1-x0)*0.04; x0-=fx; x1+=fx; fy=(y1-y0)*0.04; y0-=fy; y1+=fy
            q=np.argsort(zz); pi=((x-x0)/(x1-x0)*ss).astype(int)[q]; pj=((yy-y0)/(y1-y0)*ss).astype(int)[q]; rk=np.linspace(0,1,len(q)); luz=(0.62+0.38*rk)*(0.80+0.28*np.abs(ln[e][q]@ez)); cor=(lc[e][q]*luz[:,None]).clip(0,255).astype('u1')
            rgb=np.zeros((ss,ss,3),'u1'); al=np.zeros((ss,ss),bool); prof=-np.ones((ss,ss),'f4')
            for di in range(2):
                for dj in range(2):
                    a,b_=pi+di,pj+dj; ok=(a>=3)&(a<ss-3)&(b_>=3)&(b_<ss-3); r2=np.full((ss,ss),-1.,'f4'); r2[b_[ok],a[ok]]=rk[ok]; c2=np.zeros((ss,ss,3),'u1'); c2[b_[ok],a[ok]]=cor[ok]; m2=r2>prof; rgb[m2]=c2[m2]; prof[m2]=r2[m2]; al|=r2>=0
            rgb=preencher(rgb,al) if al.any() else rgb; img=np.dstack([rgb,al*255]).astype('f4').reshape(px,2,px,2,4).mean((1,3)); ty,tx=divmod(tile,LADO); atlas[ty*px:ty*px+px,tx*px:tx*px+px]=img; tile+=1
            for alvo,esc in (('folhas',1.0),('folhas_leve',1.22)):
                if alvo=='folhas_leve' and lado: continue
                cx,cy=(x0+x1)/2,(y0+y1)/2; p4=[]; 
                for sx,sy in ((0,0),(1,0),(1,1),(0,1)): p4.append(m+ei*(cx+(sx-0.5)*(x1-x0)*esc)+ej*(cy+(sy-0.5)*(y1-y0)*esc))
                p4=np.array(p4); nn=(p4-meio)/[largo,(1-hc)*0.6,largo]; nn/=np.maximum(np.linalg.norm(nn,axis=1,keepdims=True),1e-6); nn=nn*0.8+[0,0.45,0]; nn/=np.linalg.norm(nn,axis=1,keepdims=True)
                uv2=(np.array([[0,0],[1,0],[1,1],[0,1]])*(px-1.0)+0.5+[tx*px,ty*px])/ATLAS; dist=np.hypot(p4[:,0]-meio[0],p4[:,2]-meio[2])/largo; tom=np.clip(0.72+0.36*np.linalg.norm((p4-meio)/[largo,(1-hc)*0.7,largo],axis=1),0.7,1.08)
                copa[alvo].append((p4,nn,np.stack([0*dist+0.5,0.25+0.55*dist.clip(0,1)],1),uv2,np.stack([tom]*3+[np.ones(4)],1)))
    a=atlas[...,3]>0; cheio=preencher(atlas[...,:3],a); Image.fromarray(np.dstack([cheio,atlas[...,3]])).save(f'{texturas}/{nome}_copa.png')
    for alvo,l in copa.items():
        q=len(l); ix=(np.arange(q)[:,None]*4+np.array([0,1,2,0,2,3])).ravel(); pecas[alvo]=tuple(np.concatenate([x[w] for x in l]) for w in range(5))+(ix,)
    buf=bytearray(); views=[]; acs=[]; mes=[]; nos=[]
    def add(a,ct,ty,mm=False):
        views.append({'buffer':0,'byteOffset':len(buf),'byteLength':a.nbytes}); buf.extend(a.tobytes()); buf.extend(b'\0'*(-len(buf)%4)); acs.append({'bufferView':len(views)-1,'componentType':ct,'count':len(a),'type':ty,**({'min':a.min(0).tolist(),'max':a.max(0).tolist()} if mm else {})}); return len(acs)-1
    for peca,(p,nn,uv,uv2,cor,ix) in pecas.items():
        at={'POSITION':add(p.astype('<f4'),5126,'VEC3',True),'NORMAL':add(nn.astype('<f4'),5126,'VEC3'),'TEXCOORD_0':add(uv.astype('<f4'),5126,'VEC2')}
        if uv2 is not None: at['TEXCOORD_1']=add(uv2.astype('<f4'),5126,'VEC2'); at['COLOR_0']=add(cor.astype('<f4'),5126,'VEC4')
        mes.append({'name':peca,'primitives':[{'attributes':at,'indices':add(ix.astype('<u4'),5125,'SCALAR')}]}); nos.append({'name':peca,'mesh':len(mes)-1})
    g={'asset':{'version':'2.0','generator':'incursao'},'scene':0,'scenes':[{'nodes':list(range(len(nos)))}],'nodes':nos,'meshes':mes,'accessors':acs,'bufferViews':views,'buffers':[{'byteLength':len(buf)}]}
    js=json.dumps(g).encode(); js+=b' '*(-len(js)%4); open(f'{modelos}/arvore_{nome}.glb','wb').write(struct.pack('<4sII',b'glTF',2,28+len(js)+len(buf))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(buf),b'BIN\0')+buf)
    print(f"{nome}: casca {len(pecas['casca'][5])//3} e {len(pecas['casca_leve'][5])//3} faces, cartões {len(copa['folhas'])} e {len(copa['folhas_leve'])}; copa começa em {hc:.2f}, raio da copa {largo:.2f}, raio do tronco {np.interp(1.4,np.arange(16),perfil):.4f}, ")
    ys=[0,1,2,4,8,13]; print('    "profile":',str([[round(ys[i]/16*hc,3),round(float(perfil[ys[i]]),4)] for i in range(6)]+[[0.75,0.02],[1.0,0.004]])+', "r":',round(float(np.interp(1.4,np.arange(16),perfil)),4))

if sys.argv[1]=='volume': volume(*sys.argv[2:5],*[float(x) for x in sys.argv[5:8]])
else: montar(*sys.argv[2:6])
