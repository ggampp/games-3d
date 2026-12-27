"""Prepara os animais do Meshy para o jogo: frente em -Z, pés em y=0, tamanho em metros, textura menor
e as partes que se mexem marcadas na cor de cada vértice, para shaders/bicho.gdshader.
Uso: python bichos.py pasta_dos_glb [nome ...]     Escreve models/bicho_*.glb, art/fauna/*.png e models/bichos.json.
Quadrúpede: R = pata (0 a 3: frente esq., frente dir., trás esq., trás dir.), G = quanto a pata puxa, B = cauda, A = cabeça.
Ave pousada: B = cauda, A = cabeça. Ave voando: R = lado da asa, G = distância do ombro à ponta."""
import sys,os,json,struct,io
import numpy as np
from PIL import Image
from scipy import ndimage as nd
AQUI=os.path.dirname(os.path.abspath(__file__)); JOGO=os.path.join(AQUI,'..','..','..')
# nome: tipo, para onde olha no original, comprimento/altura/envergadura em m, lado da textura, cauda (fração do comprimento a partir de trás), pescoço (fração a partir da frente)
B={'sapo':('sapo','+z',0.10,512,0,0.26),'esquilo':('quatro','+z',0.42,512,0.25,0.22),'sagui':('quatro','+z',0.62,512,None,0.20),
 'jaguatirica':('quatro','+z',1.25,1024,None,0.22),'quati':('quatro','+z',0.95,1024,0.17,0.30),'tatu':('quatro','+z',0.80,1024,None,0.20),'paca':('quatro','+z',0.75,1024,0,0.26),
 'mico':('quatro','+x',0.62,512,None,0.20),'prego':('quatro','+z',0.95,1024,None,0.14),'cheiro':('quatro','+z',0.72,512,None,0.14),'bugio':('quatro','+z',1.25,1024,None,0.14),
 'queixada':('quatro','+z',1.05,1024,0,0.30),'aranha':('quatro','-x',1.15,1024,None,0.18),'veado':('quatro','+z',1.12,1024,0,0.26),'onca':('quatro','+z',1.85,1024,None,0.20),
 'saira':('ave','+z',0.17,512,0,0),'arara':('ave','+z',0.80,1024,0,0),'tucano':('ave','+x',0.44,1024,0,0),'galo':('ave','+z',0.36,512,0,0),'harpia':('ave','+x',0.98,1024,0,0),
 'saira_voo':('voo','+z',0.28,512,0,0),'arara_voo':('voo','+z',1.10,1024,0,0),'tucano_voo':('voo','+z',0.95,1024,0,0),'galo_voo':('voo','+z',0.56,512,0,0),'harpia_voo':('voo','+z',2.05,1024,0,0)}
def abre(p):
    b=open(p,'rb').read(); jl=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+jl]); bo=28+jl
    def acc(i):
        a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]; t={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']]; w=np.dtype(t).itemsize*n; o=bo+v.get('byteOffset',0)+a.get('byteOffset',0); s=v.get('byteStride',w)
        if s!=w: return np.stack([np.frombuffer(b,t,n,o+k*s) for k in range(a['count'])])
        r=np.frombuffer(b,t,a['count']*n,o); return r.reshape(-1,n) if n>1 else r
    V,N,T,I=[],[],[],[]; base=0
    for m in j['meshes']:
        for p_ in m['primitives']:
            a=p_['attributes']; v=acc(a['POSITION']).astype(float); V.append(v); N.append(acc(a['NORMAL']).astype(float)); T.append(acc(a['TEXCOORD_0']).astype(float)); I.append(acc(p_['indices']).astype(int).reshape(-1,3)+base); base+=len(v)
    M=np.eye(4)
    for n in j['nodes']:
        if 'mesh' in n and 'matrix' in n: M=np.array(n['matrix']).reshape(4,4).T
    V=np.concatenate(V)@M[:3,:3].T+M[:3,3]; N=np.concatenate(N)@M[:3,:3].T
    im=j['images'][j['textures'][j['materials'][0]['pbrMetallicRoughness']['baseColorTexture']['index']]['source']]; v=j['bufferViews'][im['bufferView']]; o=bo+v.get('byteOffset',0)
    return V,N,np.concatenate(T),np.concatenate(I),Image.open(io.BytesIO(b[o:o+v['byteLength']])).convert('RGB')
S=lambda a,b,x: (lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
def faz(nome,pasta):
    tipo,olha,tam,lado,cauda,cab=B[nome]; V,N,T,I,im=abre(f'{pasta}/{nome}.glb')
    R=np.array([[-1,0,0],[0,1,0],[0,0,-1.]]) if olha=='+z' else np.array([[0,0,-1],[0,1,0],[1.,0,0]]) if olha=='-x' else np.array([[0,0,1],[0,1,0],[-1.,0,0]]); V=V@R.T; N=N@R.T
    L=np.ptp(V,0); V*=tam/{'voo':L[0],'ave':L[1]}.get(tipo,L[2]); V[:,1]-=V[:,1].min(); V[:,[0,2]]-=(V[:,[0,2]].max(0)+V[:,[0,2]].min(0))/2
    x,y,z=V.T; C=np.zeros((len(V),4)); info={'tipo':tipo,'alt':round(float(y.max()),4),'comp':round(float(np.ptp(z)),4)}; zf,zt=z.min(),z.max(); comp=zt-zf
    if tipo=='voo':
        corpo=np.abs(x)<tam*0.10; ym=float(np.median(y[np.abs(x)<tam*0.12])); V[:,1]-=ym; y=V[:,1]; om=tam*0.075
        C[:,0]=np.where(x<0,0.25,0.75); C[:,1]=S(0,1,(np.abs(x)-om)/(tam*0.5-om)*1.0)*0+np.clip((np.abs(x)-om)/(tam*0.5-om),0,1); C[:,2]=S(zf+comp*0.62,zt,z)*(np.abs(x)<tam*0.14); ys=float(np.median(y[(np.abs(x)>om)&(np.abs(x)<om*1.7)])); info.update(ombro=[round(om,4),round(ys,4)])
    elif tipo=='ave':
        h=y.max(); C[:,3]=S(h*0.60,h*0.76,y); zc=float(np.median(z[y>h*0.7])); C[:,2]=S(0,comp*0.45,z-np.median(z))*(1-C[:,3]); pes=float(np.median(z[y<h*0.05])) if (y<h*0.05).any() else 0.
        # quem tem a cauda abaixo dos pés (arara) pousa pelos pés, não pela cauda
        if nome=='arara':
            pe=h*0.245; V[:,1]-=pe; info['alt']=round(float(h-pe),4); pes=float(np.median(z[(np.abs(y-h*0.26)<h*0.03)&(np.abs(x)>0.02)]))
        V[:,2]-=pes; info.update(pescoco=[round(float(h*0.66 - (h*0.245 if nome=='arara' else 0)),4),round(zc-pes,4)])
    else:
        if cauda is None: # de trás para a frente, a cauda acaba onde o corpo engrossa
            bz=np.linspace(zf,zt,61); g=np.array([np.ptp(x[(z>=a)&(z<b)]) if ((z>=a)&(z<b)).sum()>3 else 0 for a,b in zip(bz[:-1],bz[1:])]); k=59
            while k>30 and g[k]<g.max()*0.42: k-=1
            zc=bz[k+1]
        else: zc=zt-comp*cauda
        corpo=z<=zc; h=y[corpo].max(); pes=corpo&(y<h*0.10); zz=np.sort(z[pes]); gaps=np.diff(zz); lim=len(zz)//8; k=lim+np.argmax(gaps[lim:-lim]); meio=(zz[k]+zz[k+1])/2; fz,tz=float(np.mean(z[pes&(z<meio)])),float(np.mean(z[pes&(z>=meio)]))
        cx=np.abs(x)<np.ptp(x[corpo])*0.10; m=corpo&cx&(np.abs(z-(fz+tz)/2)<(tz-fz)*0.25); barriga=float(y[m].min()) if m.any() else h*0.4; quadril=barriga+(h-barriga)*0.38
        if tipo=='sapo': quadril=h*0.45
        frente=z<meio; pata=np.where(frente,np.where(x<0,0,1),np.where(x<0,2,3)); perto=1-S(0.30,0.52,np.abs(z-np.where(frente,fz,tz))/(tz-fz)); g=(1-S(barriga*0.55,quadril,y))*perto*corpo
        if tipo=='sapo': g=S(0.16,0.34,np.abs(x)/np.ptp(x))*np.where(frente,1,S(-0.1,0.25,(z-meio)/comp)); g=np.maximum(g,(y<h*0.12)*1.)
        C[:,0]=(pata+0.5)/4; C[:,1]=g; C[:,2]=S(zc-comp*0.03,zt,z)*(z>zc-comp*0.03) if zt-zc>comp*0.04 else 0
        if nome=='esquilo': C[:,2]=S(0,0.55,(z-zc)/(zt-zc)*0.5+np.clip((y-h*0.5)/h,0,1)*0.6)*(z>zc)
        if nome=='quati': C[:,2]=np.clip((y-0.30)/(y.max()-0.30),0,1)*S(zc-0.02,zc+0.06,z) # cauda em pé: cresce com a altura
        if nome in ('sapo','onca','aranha'): # dedos colados uns nos outros viram fios quando a perna estica
            q=C[I]; longe=(np.ptp(np.floor(q[...,0]*4),axis=1)>0)&(q[...,1].max(1)>0.3)&(np.ptp(V[I],axis=1).max(1)>(0.004 if nome=='sapo' else 0.0)); I=I[~longe]
        pz=zf+comp*cab; C[:,3]=(1-S(pz-comp*0.05,pz+comp*0.06,z))*(1-g); py=float(np.median(y[(np.abs(z-pz)<comp*0.05)&(y>barriga)]))
        ty=float(np.median(y[np.abs(z-zc)<comp*0.03])) if zt-zc>comp*0.04 else h*0.7
        info.update(quadril=[round(quadril,4),round(fz,4),round(tz,4)],rabo=[round(ty,4),round(float(zc),4)],pescoco=[round(py,4),round(float(pz),4)],barriga=round(barriga,4))
    if tipo in ('quatro','sapo'): # gira em torno do meio das patas, não do meio do corpo com a cauda
        d=(info['quadril'][1]+info['quadril'][2])/2; V[:,2]-=d; info['quadril']=[float(info['quadril'][0]),round(info['quadril'][1]-d,4),round(info['quadril'][2]-d,4)]
        for q in ('rabo','pescoco'): info[q]=[float(info[q][0]),round(info[q][1]-d,4)]
    a=np.asarray(im.resize((lado,lado),Image.LANCZOS)).astype(float)
    if nome=='esquilo': # a ponta da cauda saiu com o cinza do fundo
        mx,mn=a.max(2),a.min(2); s=(mx-mn)/np.maximum(mx,1); k=nd.gaussian_filter(((s<0.34)&(mx>105)&(mx<215)).astype(float),1.5)
        # só onde a textura cobre a cauda
        cau=np.zeros((lado,lado),bool); uv=(np.clip(T%1.0001,0,1)*(lado-1)).astype(int)
        from PIL import ImageDraw
        q=Image.new('L',(lado,lado)); d=ImageDraw.Draw(q)
        for t in I[(C[I,2]>0.05).any(1)]: d.polygon([tuple(p) for p in uv[t]],fill=255)
        cau=nd.binary_dilation(np.asarray(q)>0,iterations=2); k=np.clip(k*1.6,0,1)*cau; lum=mx/200; a=a*(1-k[...,None])+np.stack([lum*188,lum*88,lum*34],2)*k[...,None]
    claro={'saira_voo':0.22,'galo_voo':0.30,'tucano_voo':0.35}.get(nome)
    if claro: # penas da asa: o gerador clareou o que na ficha é quase preto
        mx,mn=a.max(2),a.min(2); k=((mx-mn)/np.maximum(mx,1)<0.22)&(mx>70)
        if nome=='tucano_voo': k&=mx<175
        a=a*(1-nd.gaussian_filter(k.astype(float),1.2)*(1-claro))[...,None]
    Image.fromarray(a.clip(0,255).astype('u1')).save(f'{JOGO}/art/fauna/{nome}.png')
    p=f'{JOGO}/art/fauna/{nome}.png.import'
    if not os.path.exists(p): open(p,'w',newline='\n').write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=2\ncompress/high_quality=false\nmipmaps/generate=true\nprocess/fix_alpha_border=true\ndetect_3d/compress_to=0\n')
    buf=bytearray(); vi=[]; ac=[]
    def add(q,ct,ty,mm=False):
        vi.append({'buffer':0,'byteOffset':len(buf),'byteLength':q.nbytes}); buf.extend(q.tobytes()); buf.extend(b'\0'*(-len(buf)%4)); ac.append({'bufferView':len(vi)-1,'componentType':ct,'count':len(q),'type':ty,**({'min':q.min(0).tolist(),'max':q.max(0).tolist()} if mm else {})}); return len(ac)-1
    N/=np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-9)
    at={'POSITION':add(V.astype('<f4'),5126,'VEC3',True),'NORMAL':add(N.astype('<f4'),5126,'VEC3'),'TEXCOORD_0':add(T.astype('<f4'),5126,'VEC2'),'COLOR_0':add(C.astype('<f4'),5126,'VEC4')}
    g={'asset':{'version':'2.0','generator':'incursao'},'scene':0,'scenes':[{'nodes':[0]}],'nodes':[{'name':nome,'mesh':0}],'meshes':[{'name':nome,'primitives':[{'attributes':at,'indices':add(I.astype('<u4').ravel(),5125,'SCALAR')}]}],'accessors':ac,'bufferViews':vi,'buffers':[{'byteLength':len(buf)}]}
    js=json.dumps(g).encode(); js+=b' '*(-len(js)%4); open(f'{JOGO}/models/bicho_{nome}.glb','wb').write(struct.pack('<4sII',b'glTF',2,28+len(js)+len(buf))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(buf),b'BIN\0')+buf)
    return info
P=f'{JOGO}/models/bichos.json'; d=json.load(open(P)) if os.path.exists(P) else {}
for n in (sys.argv[2:] or B): d[n]=faz(n,sys.argv[1]); print(n,d[n])
json.dump(d,open(P,'w'),indent=1,sort_keys=True)
