"""Fotografa as árvores no próprio Three.js do jogo (ACES, sol da tarde, corte 0,4), de lado, a 35 graus e de cima. python foto_arvores.py pasta"""
import sys, os, json, base64, threading, functools
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from playwright.sync_api import sync_playwright
R = os.path.abspath(os.path.dirname(os.path.abspath(__file__)) + '/../../..'); sai = sys.argv[1]; K = ['mata', 'ipe', 'araucaria', 'palmeira', 'arbusto']
PAG = '''<!doctype html><script type="importmap">{"imports":{"three":"/node_modules/three/build/three.module.js","three/addons/":"/node_modules/three/examples/jsm/"}}</script><script type="module">
import * as T from 'three'; import {GLTFLoader} from 'three/addons/loaders/GLTFLoader.js';
const Q=560, r=new T.WebGLRenderer({antialias:true,preserveDrawingBuffer:true}); r.setSize(Q,Q); r.toneMapping=T.ACESFilmicToneMapping; r.shadowMap.enabled=true; r.shadowMap.type=T.PCFShadowMap; document.body.append(r.domElement);
window.foto=async(n,views)=>{const s=new T.Scene(); s.background=new T.Color(0xbfd3de); const g=(await new GLTFLoader().loadAsync('/public/models/mundo/'+n+'.glb')).scene; s.add(g);
 let mats=[]; g.traverse(o=>{if(o.isMesh){o.castShadow=o.receiveShadow=true; mats.push([o.material.alphaTest,o.material.side,o.material.transparent,o.material.vertexColors]); o.material.map.anisotropy=8;}});
 const b=new T.Box3().setFromObject(g), z=b.getSize(new T.Vector3()); const c=new T.Mesh(new T.CircleGeometry(200,40),new T.MeshStandardMaterial({color:0x6f8a42,roughness:1})); c.rotation.x=-Math.PI/2; c.receiveShadow=true; s.add(c);
 s.add(new T.HemisphereLight(0xcfe0f0,0x7d7448,1.5)); const l=new T.DirectionalLight(0xffdcae,3.4); l.position.set(30,34,24); l.castShadow=true; l.shadow.mapSize.set(2048,2048); Object.assign(l.shadow.camera,{left:-14,right:14,top:20,bottom:-14,far:120}); l.shadow.normalBias=.15; s.add(l);
 const out=[]; for(const e of views){const a=e*Math.PI/180, h=(e>80?Math.max(z.x,z.z)*1.2:Math.max(z.y,z.x,z.z)*1.1)/2, m=new T.OrthographicCamera(-h,h,h,-h,.1,300); m.position.set(0,z.y/2+Math.sin(a)*70,Math.cos(a)*70); if(e>80)m.up.set(0,0,-1); m.lookAt(0,z.y/2,0); r.render(s,m); out.push(r.domElement.toDataURL('image/jpeg',.93));} return {out,mats,tri:r.info.render.triangles};};
window.pronto=1;</script>'''


class H(SimpleHTTPRequestHandler):
    def log_message(s, *a): pass
    def do_GET(s):
        if s.path == '/': b = PAG.encode(); s.send_response(200); s.send_header('Content-Type', 'text/html'); s.end_headers(); s.wfile.write(b)
        else: super().do_GET()


srv = ThreadingHTTPServer(('127.0.0.1', 0), functools.partial(H, directory=R)); threading.Thread(target=srv.serve_forever, daemon=True).start()
with sync_playwright() as p:
    b = p.chromium.launch(args=['--use-angle=d3d11', '--mute-audio']); g = b.new_page(); g.on('console', lambda m: print(m.text) if m.type == 'error' else None); g.on('pageerror', lambda e: print(e)); g.goto(f'http://127.0.0.1:{srv.server_port}/'); g.wait_for_function('window.pronto', timeout=60000)
    for k in K:
        o = g.evaluate('([n,v])=>foto(n,v)', ['arvore_' + k, [3, 35, 90]]); print(k, o['mats'])
        for v, u in zip(('lado', '35', 'cima'), o['out']): open(f'{sai}/arvore_{k}_{v}.jpg', 'wb').write(base64.b64decode(u.split(',')[1]))
    b.close()
srv.shutdown()
