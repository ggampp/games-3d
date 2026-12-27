"""Sons de motos, quadriciclos, helicópteros e da descida por corda: gera no ElevenLabs e prepara para o jogo.
Uso: python sons_veiculos.py pasta_de_trabalho [nome ...]   A chave vem de ELEVENLABS_API_KEY.
Nada é gerado de novo se já existe na pasta. "~" no fim do nome = laço contínuo, sem emenda."""
import os,sys,json,subprocess,urllib.request,urllib.error
import numpy as np
from concurrent.futures import ThreadPoolExecutor
AQUI=os.path.dirname(os.path.abspath(__file__)); SONS=os.path.join(AQUI,'..','..','..','sons'); T=sys.argv[1]; SO=sys.argv[2:]; os.makedirs(T,exist_ok=True)
FIM=' Isolated clean recording, no music, no voices, no birds.'
SONS_={
 'moto_liga':(2.2,'Kick starting a single-cylinder dirt bike, engine catches with one short rev and settles to idle'),
 'moto_lenta~':(6.0,'Single-cylinder four-stroke dirt bike engine idling steadily, constant low rpm, close, seamless loop'),
 'moto_acelera~':(6.0,'Single-cylinder four-stroke dirt bike engine held at constant medium-high rpm under load, steady pitch, no gear changes, onboard, seamless loop'),
 'moto_desliga':(2.0,'Dirt bike engine idling loudly, then switched off: engine slows and stops with a last thump'),
 'quadri_liga':(2.2,'ATV quad bike electric starter cranks briefly, engine fires with a deep low rumble and settles to idle'),
 'quadri_lenta~':(6.0,'ATV quad bike big single-cylinder engine idling, deep low steady rumble, constant rpm, close, seamless loop'),
 'quadri_acelera~':(6.0,'ATV quad bike engine held at constant medium rpm under load, deep throaty steady growl, no gear changes, onboard, seamless loop'),
 'quadri_desliga':(1.6,'ATV quad bike engine switched off, deep engine shudders and stops'),
 'heli_liga':(9.0,'Large military transport helicopter starting on the ground, turbine whine rising, rotor blades slowly beginning to turn and speeding up'),
 'heli_voo~':(10.0,'Large military transport helicopter hovering, powerful steady rotor blade thump and turbine, constant speed, heard from outside, seamless loop'),
 'heli_cabine~':(8.0,'Inside the cabin of a military helicopter in flight with open door, muffled deep rotor thump, wind rush, constant, seamless loop'),
 'heli_desliga':(8.0,'Large helicopter shutting down on the ground, turbine whine falling, rotor blades slowing down to a stop'),
 'derrapa':(1.4,'Off-road tires skidding and sliding on wet dirt and leaves, short'),
 'corda_joga':(2.0,'Heavy thick braided rope thrown out of a height, uncoiling through the air with a whoosh and its end slapping down on dirt and leaves'),
 'corda_desce':(2.6,'Soldier sliding fast down a thick braided rope with leather gloves, continuous dry friction hiss, light gear rattle, braking harder at the end, close'),
 'corda_chega':(1.0,'Two heavy combat boots landing together on dirt and dry leaves with a short rattle of military gear, close'),
 'corda_cai':(1.6,'Heavy thick braided rope released from above, falling and piling up in a heap on dirt and leaves, soft heavy thuds'),
 'batida':(1.2,'Motorcycle crashing into a tree trunk at low speed, dull metal and plastic thud'),
}
def corre(args,dado=None): return subprocess.run(args,capture_output=True,input=dado)
def um(chave):
    seg,texto=SONS_[chave]; laco=chave.endswith('~'); nome=chave.rstrip('~'); mp3=f'{T}/{nome}.mp3'; ogg=os.path.join(SONS,f'{nome}_1.ogg')
    if not os.path.exists(mp3):
        corpo={'text':texto+'.'+FIM,'duration_seconds':seg,'prompt_influence':0.6,'model_id':'eleven_text_to_sound_v2'}
        if laco: corpo['loop']=True
        r=urllib.request.Request('https://api.elevenlabs.io/v1/sound-generation?output_format=mp3_44100_128',data=json.dumps(corpo).encode(),headers={'xi-api-key':os.environ['ELEVENLABS_API_KEY'],'Content-Type':'application/json'})
        try: d=urllib.request.urlopen(r,timeout=120).read()
        except urllib.error.HTTPError as e: return f'{nome}: ERRO {e.code} {e.read()[:200]}'
        open(mp3,'wb').write(d)
    x=np.frombuffer(corre(['ffmpeg','-loglevel','error','-i',mp3,'-f','f32le','-ac','1','-ar','44100','-']).stdout,'<f4').copy()
    if laco: # o MP3 deixa um vão nas pontas: funde o fim com o começo; e iguala o volume ao longo do laço
        x=x[3000:-3000]; n=22050; e=np.sqrt(np.convolve(x**2,np.ones(n)/n,'same')+1e-9); x=x*np.clip(np.median(e)/e,.5,2.0)
        k=np.sqrt(np.linspace(0,1,n)); y=x[:-n].copy(); y[:n]=x[:n]*k+x[-n:]*np.sqrt(1-np.linspace(0,1,n)); x=y
    else:
        v=np.flatnonzero(np.abs(x)>.008); x=x[max(0,v[0]-400):v[-1]+1]; n=min(len(x)//4,int(44100*.25)); x[-n:]*=np.linspace(1,0,n)
    rms=np.sqrt((x**2).mean()); x=x*min(.126/rms if laco else 9, .89/np.abs(x).max()) # laços no mesmo volume médio, -18 dB
    corre(['ffmpeg','-y','-loglevel','error','-f','f32le','-ar','44100','-ac','1','-i','-','-c:a','libvorbis','-q:a','4',ogg],x.astype('<f4').tobytes())
    s=np.abs(np.fft.rfft(x*np.hanning(len(x)))); f=np.fft.rfftfreq(len(x),1/44100); b=(f>18)&(f<400); m=x[:len(x)//10*10].reshape(10,-1); m=20*np.log10(np.sqrt((m**2).mean(1))+1e-9)
    return f'{nome:15s} {len(x)/44100:4.1f} s {os.path.getsize(ogg)//1024:4d} KB  pico em {f[b][s[b].argmax()]:.0f} Hz, centro {(f*s).sum()/s.sum():.0f} Hz, volume por trecho {np.round(m).astype(int).tolist()}'
with ThreadPoolExecutor(4) as ex:
    for r in ex.map(um,[k for k in SONS_ if not SO or k.rstrip('~') in SO]): print(r,flush=True)
