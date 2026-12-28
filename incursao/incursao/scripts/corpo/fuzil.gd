extends RefCounted
# Camada superior independente da fase de passada. Não espelhar a empunhadura.
const DATA := "res://dados/fuzil.json"
static var tracks := {}
var clock := randi() % 4096 ## cada um começa em um ponto da tomada
var speed := 0.0
var take := "Heavy"
static var middle := {} ## postura média do tronco em cada tomada

func _init():
	if tracks: return
	if not FileAccess.file_exists(DATA): return # sem a captura, a arma fica como o Rig já a segurava
	tracks = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	for k in tracks:
		middle[k] = [0.0,0.0,0.0]
		for row in tracks[k].samples:
			for i in 3: middle[k][i] += row[i]/tracks[k].samples.size()

func sample(v: float) -> Dictionary:
	if tracks.is_empty(): return {}
	speed = lerpf(speed,v,0.15)
	var walk := smoothstep(0.15,3.0,speed)
	var run := smoothstep(3.55,5.85,speed)
	take = "Light" if run>0.5 else ("Medium" if walk>0.5 else "Heavy")
	var result := PackedFloat32Array()
	for i in 8:
		var values := []
		for k in ["Heavy","Medium","Light"]:
			var rows: Array = tracks[k].samples
			var j := (clock/2)%rows.size()
			var value: float = lerpf(rows[j][i],rows[(j+1)%rows.size()][i],(clock%2)*0.5)
			# Andando, quem balança o tronco é a passada; o desta tomada tem outro ritmo.
			if i<3: value = lerpf(value,middle[k][i],0.65*walk)
			values.append(value)
		result.append(lerpf(lerpf(values[0],values[1],walk),values[2],run))
	clock += 1
	var r := result
	# Limites da coronha, colete e guarda-mão do modelo local.
	var rot := Vector3(r[2]-0.17,clampf(r[0]*0.58,-0.52,0.12),r[1])
	var gun_rot := Vector3(clampf(r[3]-0.12,-0.83,0.1),clampf(r[4]*0.40+0.08,-0.20,0.85),r[1]*0.6)
	var grip := Vector3(r[5]*0.45-0.035,r[6]*0.68,r[7]*0.8-0.065)
	return {"rot":rot,"gun":gun_rot,"offset":grip}
