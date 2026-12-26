extends SceneTree
## Reduz o volume da madeira para dois tamanhos: -- entrada.vol saida.red faces_perto faces_media
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var f := FileAccess.open(a[0], FileAccess.READ)
	var nv := f.get_32()
	var ni := f.get_32()
	var v := f.get_buffer(nv * 12).to_vector3_array()
	var ix := f.get_buffer(ni * 4).to_int32_array()
	var normals := PackedVector3Array()
	normals.resize(nv)
	for i in range(0, ni, 3):
		var n := (v[ix[i + 1]] - v[ix[i]]).cross(v[ix[i + 2]] - v[ix[i]])
		for k in 3:
			normals[ix[i + k]] += n
	for i in nv:
		normals[i] = normals[i].normalized()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_INDEX] = ix
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(180.0, 180.0, [])
	var out := FileAccess.open(a[1], FileAccess.WRITE)
	out.store_32(nv)
	out.store_buffer(v.to_byte_array())
	var sizes := []
	for want: int in [int(a[2]), int(a[3])]:
		var best := ix
		for i in im.get_surface_lod_count(0):
			var l := im.get_surface_lod_indices(0, i)
			if absi(l.size() / 3 - want) < absi(best.size() / 3 - want):
				best = l
		sizes.append(best.size() / 3)
		out.store_32(best.size())
		out.store_buffer(best.to_byte_array())
	print(a[0].get_file(), " ", ni / 3, " -> ", sizes)
	quit()
