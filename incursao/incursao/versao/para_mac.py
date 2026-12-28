"""Ajusta uma cópia do projeto para o Mac: para_mac.py <pasta do projeto>. Nunca no projeto de todo dia."""
import pathlib
import sys

pasta = pathlib.Path(sys.argv[1])


def troca(arquivo: pathlib.Path, de: str, para: str, ao_menos=1) -> int:
    s = arquivo.read_bytes().decode("utf8")
    n = s.count(de)
    if n < ao_menos:
        sys.exit(f"{arquivo}: não achei {de!r}")
    arquivo.write_bytes(s.replace(de, para).encode("utf8"))
    return n


# o Godot só exporta para chip da Apple com as texturas também importadas em ETC2 e ASTC
if "import_etc2_astc" not in (pasta / "project.godot").read_text("utf8"):
    troca(pasta / "project.godot", 'renderer/rendering_method="mobile"', 'renderer/rendering_method="mobile"\ntextures/vram_compression/import_etc2_astc=true')
# o Metal só aceita 16 filtros por efeito, e o anisotrópico é o de número 17: com ele, chão e corpos não aparecem
n = sum(troca(f, "filter_linear_mipmap_anisotropic", "filter_linear_mipmap", 0) for f in (pasta / "shaders").iterdir() if f.suffix in (".gdshader", ".gdshaderinc"))
# lá, Control com clique é o botão direito, então só C agacha (scripts/controls.gd)
troca(pasta / "scripts/pause_menu.gd", '"C / Ctrl"', '"C"')
# o nome do projeto vira nome de arquivo dentro do pacote. O Mac grava o "ã" de outro jeito ao abrir o ZIP, a assinatura deixa de conferir
# e ele diz que o programa está danificado. O progresso continua na pasta de antes, com acento
troca(pasta / "project.godot", 'config/name="Incursão"', 'config/name="Incursao"\nconfig/use_custom_user_dir=true\nconfig/custom_user_dir_name="Godot/app_userdata/Incursão"')
print(f"projeto ajustado para o Mac: {n} filtros trocados")
