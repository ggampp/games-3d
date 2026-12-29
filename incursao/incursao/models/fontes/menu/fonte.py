"""A fonte dos menus (fontes/incursao.ttf): a Staatliches, livre pela OFL, com curvas em faceta, cantos lascados e um talho por letra.

Precisa de fontTools e shapely. A origem: github.com/google/fonts/tree/main/ofl/staatliches
python fonte.py Staatliches-Regular.ttf ../../../fontes/incursao.ttf
"""
import random,math,sys
from fontTools.ttLib import TTFont
from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib.tables._g_l_y_f import Glyph
from shapely.geometry import Polygon
from shapely.geometry.polygon import orient
from shapely.ops import unary_union
from shapely import affinity

def contours(gs,name,n=7):
    p=DecomposingRecordingPen(gs);gs[name].draw(p);out=[];cur=[]
    for op,a in p.value:
        if op=="moveTo":cur=[a[0]]
        elif op=="lineTo":cur.append(a[0])
        elif op=="qCurveTo":
            pts=list(a)
            if pts[-1] is None:
                pts=pts[:-1];s=((pts[-1][0]+pts[0][0])/2,(pts[-1][1]+pts[0][1])/2);cur=[s];pts.append(s)
            for i,c in enumerate(pts[:-1]):
                e=pts[-1] if i==len(pts)-2 else ((c[0]+pts[i+1][0])/2,(c[1]+pts[i+1][1])/2)
                s=cur[-1]
                for k in range(1,n+1):
                    t=k/n;cur.append(((1-t)**2*s[0]+2*t*(1-t)*c[0]+t*t*e[0],(1-t)**2*s[1]+2*t*(1-t)*c[1]+t*t*e[1]))
        elif op in("closePath","endPath"):
            if len(cur)>2:out.append(cur)
            cur=[]
    return out
def area(c):return sum(a[0]*b[1]-b[0]*a[1] for a,b in zip(c,c[1:]+c[:1]))/2
def shape(cs):
    if not cs:return None
    ok=[(c,area(c)) for c in cs if abs(area(c))>1]
    if not ok:return None
    main=max(ok,key=lambda t:abs(t[1]))[1]
    solid=unary_union([Polygon(c).buffer(0) for c,a in ok if a*main>0])
    holes=[Polygon(c).buffer(0) for c,a in ok if a*main<0]
    return solid.difference(unary_union(holes)) if holes else solid
def polys(g):return [p for p in getattr(g,"geoms",[g]) if isinstance(p,Polygon) and p.area>60]

def facao(g,r,em): # golpes retos: curvas viram facetas, cantos lascados, um talho fino na diagonal
    g=g.simplify(em*.013);x0,y0,x1,y1=g.bounds;w,h=x1-x0,y1-y0
    cut=[]
    for p in polys(g):
        pts=list(p.exterior.coords)[:-1]
        for a,b,c in zip(pts[-1:]+pts[:-1],pts,pts[1:]+pts[:1]):
            la,lc=math.dist(a,b),math.dist(b,c)
            if min(la,lc)>em*.07 and r.random()<.42:
                k=em*r.uniform(.016,.042);j=em*r.uniform(.016,.042)
                cut.append(Polygon([b,(b[0]+(a[0]-b[0])/la*k,b[1]+(a[1]-b[1])/la*k),(b[0]+(c[0]-b[0])/lc*j,b[1]+(c[1]-b[1])/lc*j)]).buffer(.6))
    if h>em*.45 and w>em*.12:
        y=y0+h*r.uniform(.30,.66);s=r.uniform(.20,.34);e=em*.013
        side=r.choice([0,1]);reach=w*r.uniform(.5,.8) # o talho entra por um lado e afina
        if side:cut.append(Polygon([(x1+9,y+s*reach+e*1.5),(x1+9,y+s*reach-e*1.5),(x1-reach,y)]))
        else:cut.append(Polygon([(x0-9,y-s*reach+e*1.5),(x0-9,y-s*reach-e*1.5),(x0+reach,y)]))
    return g.difference(unary_union(cut)) if cut else g

def make(src,out,fam,fn):
    f=TTFont(src);gs=f.getGlyphSet();em=f["head"].unitsPerEm;glyf=f["glyf"]
    cm=f.getBestCmap();keep={n for c,n in cm.items() if c<0x250 or 0x2010<=c<=0x2030 or c in(0x2190,0x2192)}
    new={};grow=0
    for n in f.getGlyphOrder():
        s=shape(contours(gs,n)) if n in keep else None
        pen=TTGlyphPen(None)
        if s is not None and not s.is_empty:
            if n==cm.get(49): # o 1 da fonte de origem é igual ao I
                x0,y0,x1,y1=s.bounds;w=x1-x0;h=y1-y0
                s=affinity.translate(s.union(Polygon([(x0+3,y1),(x0-w*.85,y1-h*.20),(x0-w*.85,y1-h*.36),(x0+3,y1-h*.23)])),w*.85,0);grow=round(w*.8)
            s=fn(s,random.Random(n+"Incursao Facao"),em)
            for p in polys(s):
                p=orient(p,-1)
                for ring in [p.exterior,*p.interiors]:
                    c=[(round(x),round(y)) for x,y in ring.coords[:-1]]
                    pen.moveTo(c[0]);[pen.lineTo(q) for q in c[1:]];pen.closePath()
        new[n]=pen.glyph()
    for n,g in new.items():
        if n in keep or n==".notdef":glyf[n]=g
        else:glyf[n]=TTGlyphPen(None).glyph()
        aw,_=f["hmtx"][n];aw+=grow if n==cm.get(49) else 0;g=glyf[n];g.recalcBounds(glyf)
        f["hmtx"][n]=(aw,getattr(g,"xMin",0) if g.numberOfContours else 0)
    for t in["fpgm","prep","cvt ","gasp","hdmx","VDMX","DSIG","GSUB","LTSH"]:
        if t in f:del f[t]
    for r in f["name"].names:
        if r.nameID in(1,4,16):r.string=fam
        elif r.nameID==6:r.string=fam.replace(" ","")
        elif r.nameID==3:r.string=fam+" 1.0"
    f["name"].names=[r for r in f["name"].names if r.nameID!=7]
    f.save(out);print(out)
if __name__=="__main__":
    make(sys.argv[1],sys.argv[2],"Incursao",facao)
