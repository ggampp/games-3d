"""Gera os sons dos animais no ElevenLabs e os prepara para o jogo (mono, sem silêncio nas pontas, mesmo pico).
Uso: python sons.py pasta_de_trabalho [nome ...]     A chave vem de ELEVENLABS_API_KEY; nada é gerado de novo se já existe."""
import os,sys,json,subprocess,urllib.request,urllib.error
from concurrent.futures import ThreadPoolExecutor
AQUI=os.path.dirname(os.path.abspath(__file__)); SONS=os.path.join(AQUI,'..','..','..','sons'); T=sys.argv[1]; SO=sys.argv[2:]; os.makedirs(T,exist_ok=True)
AGUA=' Isolated close field recording, dry, no music, no voice, no background.'
LIMPO=' Isolated close field recording, single animal, no background noise, no music, no human voice.'
# nome: [(segundos, o que gravar), ...]; "~" no fim do nome = fundo contínuo, sem emenda
SONS_={
 'sapo':[(2.0,'Small poison dart frog calling, short high buzzy trill chirps'),(1.6,'Tiny tropical tree frog, three quick metallic peeps')],
 'esquilo':[(2.0,'Squirrel alarm chatter, fast dry kuk kuk barks and squeaks'),(1.5,'Small squirrel, quick nervous chirping and tooth clicks')],
 'saira':[(2.5,'Small colorful tanager songbird, bright sweet rapid chirping song'),(2.0,'Tanager bird, thin high twittering notes'),(1.5,'Tiny songbird, two sharp alarm chips')],
 'sagui':[(2.5,'Tamarin monkey, long descending high-pitched whistle calls'),(1.8,'Marmoset, excited fast high chirps and trills')],
 'jaguatirica':[(2.2,'Ocelot small wild cat, low throaty growl and hiss'),(2.0,'Ocelot, short raspy meow-like yowl in the distance')],
 'quati':[(2.0,'Coati group, soft grunts, snuffling and chittering while searching for food'),(1.5,'Coati alarm, sharp barking woof and chirps')],
 'tatu':[(3.0,'Armadillo digging, claws scratching dry soil and leaves, soft snuffling'),(1.5,'Small pig-like animal sniffing and snorting softly, three short breathy grunts')],
 'paca':[(1.8,'Paca large rodent, deep rumbling bark growl'),(1.4,'Large rodent, short hoarse grunts, startled')],
 'arara':[(2.4,'Pair of macaws flying, loud raucous harsh squawks raaak raaak'),(2.0,'Blue and yellow macaw, two loud guttural screams'),(2.0,'Macaw, soft low croaky chatter')],
 'tucano':[(2.5,'Toco toucan, deep repeated hoarse croaking grunts'),(1.6,'Toucan, wooden bill clacking and rattling')],
 'galo':[(2.2,'Cock-of-the-rock bird at a lek, loud nasal squawks and grunting display calls'),(1.6,'Tropical bird, harsh popping kwok calls with bill snaps')],
 'harpia':[(2.5,'Harpy eagle, long thin wailing whistle wheeeee'),(2.0,'Large eagle, series of penetrating high whistles')],
 'mico':[(2.2,'Golden lion tamarin, high whining long call, clear whistles'),(1.5,'Small primate, quick chirpy clucks')],
 'prego':[(2.0,'Capuchin monkey, sharp chattering squeaks and trills'),(1.6,'Capuchin monkey cracking a nut with a stone, two knocks and a soft coo')],
 'cheiro':[(2.0,'Squirrel monkeys troop, many quick high peeps and chirps moving through trees'),(1.6,'Squirrel monkey, sharp cackling chuck calls')],
 'bugio':[(7.0,'Howler monkey, enormous deep roaring howl, guttural, rising and falling, echoing through the rainforest'),(6.0,'Two howler monkeys, long low rumbling roars at dawn')],
 # estes quatro saíram do modelo eleven_text_to_sound_v3, pelo conector; os originais estão em ../originais/sons_bichos
 'onca':[(6.0,'Jaguar sawing call, deep hoarse rhythmic grunting roar repeated five times')]*2,
 'queixada':[(3.0,'White-lipped peccary herd, low guttural pig grunts and loud sharp teeth clacking')]*2,
 'aranha':[(3.0,'Black spider monkey long call, high-pitched whinny like a small horse neighing, rising and falling')]*2,
 'veado':[(1.5,'Small forest deer alarm snort, one short sharp explosive nasal blow followed by a hoof stamp on leaf litter')]*2,
 'asas':[(1.0,'Small bird taking off, quick light wing flutter'),(1.2,'Several small birds bursting out of a tree, fluttering wings'),(1.0,'Medium bird taking flight, soft feather flapping')],
 'asas_grandes':[(2.0,'Four slow heavy wing flaps of a huge bird, feathery whoosh, whoosh, whoosh, whoosh'),(1.6,'Pigeon-sized bird flapping its wings hard while flying past, feathers beating the air, five beats')],
 'folhagem':[(1.0,'Small animal running through dry leaves, quick rustle'),(1.2,'Branches shaking and leaves rustling as a monkey jumps between trees'),(0.9,'Bush leaves brushed aside, short rustle')],
 'agua':[(1.1,'One slow step of a person wading in knee-deep river water, soft slosh'),(1.1,'Leg pushing through waist-deep water, single gentle swoosh and drip'),(1.2,'Person wading in a stream, one step, water swirling')],
 'mergulho':[(1.4,'Person jumping from a low bank into waist-deep water, one splash'),(1.3,'Heavy boot stepping hard into a river, big splash with droplets')],
 'mata~':[(22.0,'Amazon rainforest daytime ambience, dense insects and cicadas, distant birds, light wind in the canopy, no water, no thunder, immersive, seamless loop')],
 'rio~':[(12.0,'Calm jungle river flowing gently between rocks, soft water burble, seamless loop')],
}
def um(nome,i,seg,texto):
    laco=nome.endswith('~'); nome=nome.rstrip('~'); mp3=f'{T}/{nome}_{i}.mp3'; ogg=os.path.join(SONS,f'{nome}_{i}.ogg')
    if not os.path.exists(mp3):
        corpo={'text':texto+('' if laco else AGUA if nome in ('agua','mergulho') else LIMPO),'duration_seconds':seg,'prompt_influence':0.55,'model_id':'eleven_text_to_sound_v2'}
        if laco: corpo['loop']=True
        r=urllib.request.Request('https://api.elevenlabs.io/v1/sound-generation?output_format=mp3_44100_128',data=json.dumps(corpo).encode(),headers={'xi-api-key':os.environ['ELEVENLABS_API_KEY'],'Content-Type':'application/json'})
        try: d=urllib.request.urlopen(r,timeout=120).read()
        except urllib.error.HTTPError as e: return f'{nome}_{i}: ERRO {e.code} {e.read()[:200]}'
        open(mp3,'wb').write(d)
    f='' if laco else 'silenceremove=start_periods=1:start_threshold=-42dB,areverse,silenceremove=start_periods=1:start_threshold=-42dB,afade=t=in:d=0.04,areverse,'
    p=subprocess.run(['ffmpeg','-hide_banner','-i',mp3,'-af',f+'volumedetect','-f','null','-'],capture_output=True,text=True).stderr; pico=float(p.split('max_volume:')[1].split('dB')[0])
    subprocess.run(['ffmpeg','-y','-loglevel','error','-i',mp3,'-af',f+f'volume={-3-pico:.2f}dB','-ac','1','-ar','44100','-c:a','libvorbis','-q:a','4',ogg],check=True)
    if laco: # o MP3 deixa um vão nas pontas: funde o fim com o começo
        import numpy as np
        x=np.frombuffer(subprocess.run(['ffmpeg','-loglevel','error','-i',ogg,'-f','f32le','-ac','1','-ar','44100','-'],capture_output=True).stdout,'<f4')[3000:-3000].copy(); n=44100; k=np.sqrt(np.linspace(0,1,n)); y=x[:-n].copy(); y[:n]=x[:n]*k+x[-n:]*np.sqrt(1-np.linspace(0,1,n))
        subprocess.run(['ffmpeg','-y','-loglevel','error','-f','f32le','-ar','44100','-ac','1','-i','-','-c:a','libvorbis','-q:a','4',ogg],input=(y*0.9).astype('<f4').tobytes(),check=True)
    d=subprocess.run(['ffprobe','-v','error','-show_entries','format=duration','-of','csv=p=0',ogg],capture_output=True,text=True).stdout.strip(); m=p.split('mean_volume:')[1].split('dB')[0].strip()
    return f'{nome}_{i}: {float(d):.1f} s, {os.path.getsize(ogg)//1024} KB, média {float(m)-3-pico:.0f} dB'
with ThreadPoolExecutor(4) as ex:
    for r in ex.map(lambda a:um(*a),[(n,i+1,s,t) for n,l in SONS_.items() if not SO or n.rstrip('~') in SO for i,(s,t) in enumerate(l)]): print(r,flush=True)
