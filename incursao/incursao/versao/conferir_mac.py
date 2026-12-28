"""Põe as instruções no ZIP de Mac e confere o que dá para conferir sem um Mac: conferir_mac.py <zip> <versão> <créditos>"""
import hashlib
import pathlib
import plistlib
import struct
import sys
import zipfile

sys.stdout.reconfigure(encoding="utf8")

alvo, versao, creditos = pathlib.Path(sys.argv[1]), sys.argv[2], pathlib.Path(sys.argv[3])
aqui = pathlib.Path(__file__).parent
falhas = 0


def confere(o_que, certo, extra=""):
    global falhas
    print("ok   " if certo else "FALHA", o_que, extra)
    falhas += not certo


with zipfile.ZipFile(alvo, "a", zipfile.ZIP_DEFLATED) as z:
    if "LEIA-ME.txt" not in z.namelist():
        texto = (aqui / "LEIA-ME-MAC.txt").read_text("utf8").replace("VERSAO", versao)
        for nome, dados in (("LEIA-ME.txt", texto.encode("utf-8-sig")), ("CREDITOS.txt", creditos.read_bytes())):
            i = zipfile.ZipInfo(nome, (2026, 1, 1, 0, 0, 0))
            i.create_system, i.external_attr, i.compress_type = 3, 0o100644 << 16, zipfile.ZIP_DEFLATED
            z.writestr(i, dados)

with zipfile.ZipFile(alvo) as z:
    nomes = z.namelist()
    app = next(n.split("/")[0] for n in nomes if ".app/" in n)
    confere("ZIP inteiro", z.testzip() is None)
    info = plistlib.loads(z.read(f"{app}/Contents/Info.plist"))
    confere("nome e versão", info["CFBundleShortVersionString"] == versao, f'{app}, {info["CFBundleIdentifier"]}, {info["CFBundleShortVersionString"]}')
    prog = f'{app}/Contents/MacOS/{info["CFBundleExecutable"]}'
    modo = z.getinfo(prog).external_attr >> 16
    confere("programa marcado como executável", modo & 0o111 == 0o111, oct(modo))
    d = z.read(prog)
    magica, quantos = struct.unpack(">II", d[:8])
    partes = [struct.unpack(">IIIII", d[8 + i * 20:28 + i * 20]) for i in range(quantos)] if magica == 0xCAFEBABE else []
    tipos = {0x01000007: "Intel", 0x0100000C: "Apple"}
    confere("roda em Intel e em Apple", sorted(tipos.get(p[0], "?") for p in partes) == ["Apple", "Intel"])
    for cpu, _, onde, tamanho, _ in partes:  # LC_CODE_SIGNATURE (0x1d) em cada metade
        m = d[onde:onde + tamanho]
        n, pos, assinado = struct.unpack("<I", m[16:20])[0], 32, False
        for _ in range(n):
            cmd, cabe = struct.unpack("<II", m[pos:pos + 8])
            if cmd == 0x1D:
                o = struct.unpack("<I", m[pos + 8:pos + 12])[0]
                assinado = m[o:o + 4] == b"\xfa\xde\x0c\xc0"
            pos += cabe
        confere(f"metade {tipos.get(cpu)} assinada", assinado)
    confere("assinatura do pacote", f"{app}/Contents/_CodeSignature/CodeResources" in nomes)
    # com acento em nome de arquivo, o Mac diz que o programa está danificado (versao/para_mac.py)
    confere("nomes sem acento", all(n.isascii() for n in nomes), ", ".join(n for n in nomes if not n.isascii()))
    selo = {k: v["hash2"] if isinstance(v, dict) else v for k, v in plistlib.loads(z.read(f"{app}/Contents/_CodeSignature/CodeResources"))["files2"].items()}
    confere("arquivos iguais aos da assinatura", all(f"{app}/Contents/{k}" in nomes and hashlib.sha256(z.read(f"{app}/Contents/{k}")).digest() == v for k, v in selo.items()), f"{len(selo)} arquivos")
    recursos = {n.split("/Contents/")[1] for n in nomes if "/Contents/Resources/" in n and not n.endswith("/")}
    confere("nenhum arquivo fora da assinatura", recursos <= set(selo) | {n for n in recursos if n.endswith(".lproj/locversion.plist")}, str(sorted(recursos - set(selo))))
    confere("ícone", any(n.endswith(".icns") for n in nomes))
    pck = z.read(next(n for n in nomes if n.endswith(".pck")))
    confere("código e fases dentro, sem Rokoko nem testes", all(x in pck for x in (b"dados/cmu.json", b"dados/servidor.json", b"01_rio_negro")) and
            not any(x in pck for x in (b"dados/fuzil.json", b"tests/playtest.", b"02_tapajos.")))
    # o modelo único do Godot 4.7 leva só S3TC/BPTC, que os chips da Apple também leem; quem prova é o teste em um Mac (.github/workflows/incursao-mac.yml)
    confere("texturas comprimidas dentro", pck.count(b".s3tc.ctex") > 100 and pck.count(b".bptc.ctex") > 0)
    confere("instruções dentro", {"LEIA-ME.txt", "CREDITOS.txt"} <= set(nomes))
print(f"{alvo}: {alvo.stat().st_size / 1e6:.0f} MB")
print(f"RESULTADO: {falhas} falha(s)")
sys.exit(1 if falhas else 0)
