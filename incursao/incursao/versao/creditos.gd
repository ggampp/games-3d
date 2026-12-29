extends SceneTree
## Escreve os créditos e as licenças que acompanham o jogo: godot --headless --script res://versao/creditos.gd -- <arquivo>

const OURS := """INCURSÃO: CRÉDITOS

Movimentos: captura de movimento do banco da Carnegie Mellon University (mocap.cs.cmu.edu).
The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.
Modelos 3D: feitos para o jogo no Meshy e no Sculta, e modelos da comunidade do Meshy (CC0). Autores dos que foram anotados:
bitstyler, dividebytube, oatsananjinda.065, meishancui, Artisan, inepsa, kevg411, admin, jumpylion87, theanh75, Kava,
RaBBiT_Studios, rezasotodeh2025, talebianreza103, Kezoran, PixelLarch, MKHORIZON, Basil, -X-ScornGames, Black_Ops_Research.
Sons: gerados no ElevenLabs.
Bandeiras dos estados: Wikimedia Commons, domínio público.
Relevo da carta da região: adaptado de Mapzen Terrain Tiles (Registry of Open Data on AWS). SRTM and GMTED2010 data courtesy
of the U.S. Geological Survey. ETOPO1: NOAA National Centers for Environmental Information. Recorte, suavização, rios, cores
e curvas feitos para o jogo. Não serve para navegação.
Rios e nomes da carta da região: © OpenStreetMap contributors (openstreetmap.org/copyright), pelo OpenFreeMap.
Letras: a dos títulos é nossa, a partir da Staatliches (© 2018 The Staatliches Authors); a dos textos é a Barlow Condensed
(© 2017 The Barlow Project Authors). As duas pela SIL Open Font License 1.1, copiada abaixo.
Motor: Godot Engine. As licenças dele estão abaixo.

"""


func _initialize() -> void:
	var letters := ""
	for id: String in ["incursao", "texto"]:
		letters += "=== LETRAS: %s.ttf ===\n\n%s\n\n" % [id, FileAccess.get_file_as_string("res://fontes/OFL_%s.txt" % id).strip_edges()]
	var out := OURS + letters + "=== GODOT ENGINE ===\n\n" + Engine.get_license_text() + "\n\n=== COMPONENTES DO GODOT ===\n"
	for c: Dictionary in Engine.get_copyright_info():
		out += "\n%s\n" % c.name
		for p: Dictionary in c.parts:
			for line: String in p.copyright:
				out += "  (c) %s\n" % line
			out += "  Licença: %s\n" % p.license
	var texts := Engine.get_license_info()
	for id: String in texts:
		out += "\n=== %s ===\n\n%s\n" % [id, texts[id]]
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_string("\ufeff" + out.replace("\r", "").replace("\n", "\r\n"))
	f.close()
	quit()
