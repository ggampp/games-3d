"""Ajusta uma cópia do projeto para o celular: para_celular.py <pasta do projeto> <android|ios> [teste]. Nunca no projeto de todo dia.

O que muda: texturas no formato dos celulares e com metade do tamanho, filtros que o Metal e muitas placas de celular
aceitam e, no iPhone, o nome sem acento. Com "teste", o aplicativo abre no teste de toque: o Godot dos aparelhos não aceita outra
cena pela linha de comando."""
import pathlib
import re
import shutil
import sys

from PIL import Image

pasta, onde = pathlib.Path(sys.argv[1]), sys.argv[2]
Image.MAX_IMAGE_PIXELS = None
MAIOR = 1024 # lado da maior textura de objeto; a memória de um celular é pouca, e a tela é pequena


def troca(arquivo: pathlib.Path, de: str, para: str, ao_menos=1) -> int:
    s = arquivo.read_bytes().decode("utf8")
    n = s.count(de)
    if n < ao_menos:
        sys.exit(f"{arquivo}: não achei {de!r}")
    arquivo.write_bytes(s.replace(de, para).encode("utf8"))
    return n


projeto = pasta / "project.godot"
if "import_etc2_astc" not in projeto.read_text("utf8"): # o formato do PC não serve lá: só ocuparia espaço
    troca(projeto, 'renderer/rendering_method="mobile"', 'renderer/rendering_method="mobile"\ntextures/vram_compression/import_etc2_astc=true\ntextures/vram_compression/import_s3tc_bptc=false')
# o Metal e as placas Adreno mais comuns só aceitam 16 filtros por efeito, e o anisotrópico é o de número 17
n = sum(troca(f, "filter_linear_mipmap_anisotropic", "filter_linear_mipmap", 0) for f in (pasta / "shaders").iterdir() if f.suffix in (".gdshader", ".gdshaderinc"))
n += sum(troca(f, "TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC", "TEXTURE_FILTER_LINEAR_WITH_MIPMAPS", 0) for f in (pasta / "scripts").glob("*.gd")) # os materiais feitos no código: barcos e acampamentos
if sobrou := [str(f) for d in ("scripts", "shaders", "scenes", "temas") for f in (pasta / d).rglob("*") if f.suffix in (".gd", ".gdshader", ".gdshaderinc", ".tres", ".tscn") and "anisotropic" in f.read_text("utf8").lower()]:
    sys.exit(f"filtro que o iPhone não aceita em {sobrou}")
# as variantes de clima que o jogo escreve na hora (Terrain.shade), já em arquivo: assim saem compiladas, e o aparelho não espera
usa = "".join(f.read_text("utf8") for f in (pasta / "scripts").glob("*.gd"))
(pasta / "shaders/pronto").mkdir(exist_ok=True)
for nome in sorted(set(re.findall(r'shade\("([a-z_]+)"\)', usa))):
    for clima in ("CHUVA",):
        s = (pasta / f"shaders/{nome}.gdshader").read_text("utf8")
        (pasta / f"shaders/pronto/{clima.lower()}_{nome}.gdshader").write_text(s.replace("shader_type spatial;", "shader_type spatial;\n#define " + clima), "utf8")
menores = 0
for f in pasta.rglob("*.import"):
    s = f.read_bytes().decode("utf8")
    fonte = f.with_suffix("")
    if ".godot" in f.parts or fonte.suffix not in (".png", ".jpg", ".webp") or not fonte.exists() or 'importer="texture"' not in s:
        continue
    novo = s
    if f.relative_to(pasta).parts[0] == "models": # no PC, corpos e veículos vão sem compressão: 22 MB de memória cada
        novo = novo.replace("compress/mode=0", "compress/mode=2").replace("mipmaps/generate=false", "mipmaps/generate=true")
    w, h = Image.open(fonte).size
    limite = max(w, h) // 2 if max(w, h) > 4096 else MAIOR # a folha de texturas dos acampamentos é comprida: vai pela metade
    if max(w, h) > limite and "compress/mode=2" in novo:
        novo = novo.replace("process/size_limit=0", f"process/size_limit={limite}")
    if novo != s:
        f.write_bytes(novo.encode("utf8"))
        menores += 1
# a capa desde o primeiro instante: montar a base leva alguns segundos
shutil.copy(pasta / "versao/celular/abertura.png", pasta / "art/abertura.png")
troca(projeto, "boot_splash/show_image=false", 'boot_splash/show_image=true\nboot_splash/image="res://art/abertura.png"\nboot_splash/stretch_mode=4')
if "teste" in sys.argv[3:]:
    troca(projeto, "res://scenes/main.tscn", "res://tests/toque.tscn")
    with projeto.open("a", encoding="utf8", newline="") as f: # no iPhone, o que o jogo escreve só vai para o registro do sistema: aqui fica também em user://logs
        f.write("\n[debug]\n\nfile_logging/enable_file_logging=true\n")
if onde == "ios": # o nome do projeto vira nome de arquivo no Xcode; o que aparece embaixo do ícone continua com acento
    troca(projeto, 'config/name="Incursão"', 'config/name="Incursao"')
print(f"projeto ajustado para {onde}: {n} filtros trocados, {menores} texturas encolhidas ou comprimidas")
