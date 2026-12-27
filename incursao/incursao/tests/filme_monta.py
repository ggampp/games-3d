# Corta, legenda, junta e acerta o volume do filme gravado por filme.sh.
# python filme_monta.py pasta_bruta cortes.py saida.mp4 pasta_tmp [cenas a refazer; sem nada, todas]
import sys,subprocess,os,runpy
from concurrent.futures import ThreadPoolExecutor
raw,cuts,out,tmp=sys.argv[1:5]; os.makedirs(tmp,exist_ok=True)
only=sys.argv[5:]
CORTES=runpy.run_path(cuts)["CORTES"]
# placa Intel; sem ela: ["-c:v","libx264","-preset","fast","-crf","20","-maxrate","28M","-bufsize","56M"]
CODEC=["-c:v","h264_qsv","-preset","slow","-b:v","22M","-maxrate","28M","-bufsize","56M","-g","120"]
def esc(t): return t.replace("\\","\\\\").replace(":","\\:").replace("'","\u2019").replace(",","\\,")
FONT="C\\:/Windows/Fonts/bahnschrift.ttf"
def one(a):
    i,(clip,t0,t1,big,small,hard_in,hard_out)=a
    if only and clip not in only: return f"{tmp}/s{i:02d}.mov"
    d=t1-t0; o=f"{tmp}/s{i:02d}.mp4"
    fi=0.0 if hard_in else 0.35; fo=0.0 if hard_out else 0.35
    v=[]
    if big:
        al=f"alpha='if(lt(t\\,0.5)\\,0\\,if(lt(t\\,1)\\,(t-0.5)*2\\,if(lt(t\\,4.5)\\,1\\,max(0\\,1-(t-4.5)*2))))'"
        sh="shadowcolor=black@0.7:shadowx=2:shadowy=2"
        v+= [f"drawtext=fontfile='{FONT}':text='{esc(big)}':fontsize=58:fontcolor=white:x=(w-tw)/2:y=h*0.17:{sh}:{al}",
             f"drawtext=fontfile='{FONT}':text='{esc(small)}':fontsize=30:fontcolor=0xF2C14E:x=(w-tw)/2:y=h*0.17+72:{sh}:{al}"]
    if fi: v.append(f"fade=in:st=0:d={fi}")
    if fo: v.append(f"fade=out:st={d-fo}:d={fo}")
    v.append("scale=in_range=pc:out_range=tv,format=nv12")
    af=f"afade=in:d={max(fi,0.03)},afade=out:st={d-max(fo,0.03)}:d={max(fo,0.03)}"
    subprocess.run(["ffmpeg","-v","error","-y","-ss",str(t0),"-t",str(d),"-i",f"{raw}/{clip}.avi","-vf",",".join(v),"-af",af,
      *CODEC,"-r","60","-c:a","pcm_s16le",o.replace(".mp4",".mov")],check=True)
    return o.replace(".mp4",".mov")
with ThreadPoolExecutor(3) as p: parts=list(p.map(one,enumerate(CORTES)))
if out=="-": sys.exit()
open(f"{tmp}/l.txt","w").write("".join(f"file '{os.path.abspath(p)}'\n".replace("\\","/") for p in parts))
subprocess.run(["ffmpeg","-v","error","-y","-f","concat","-safe","0","-i",f"{tmp}/l.txt","-c:v","copy","-af","loudnorm=I=-16:TP=-1.5:LRA=14","-ar","48000","-c:a","aac","-b:a","192k","-movflags","+faststart",out],check=True)
print(sum(c[2]-c[1] for c in CORTES),"s")
