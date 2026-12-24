extends SceneTree
## Reduz as faces com o simplificador do Godot e grava a malha crua para o Python.
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	print(error_string(doc.append_from_file(a[0], st)))
	var im: ImporterMesh = st.meshes[0].mesh
	im.generate_lods(60.0, 60.0, [])
	var arr := im.get_surface_arrays(0)
	var best: PackedInt32Array = arr[Mesh.ARRAY_INDEX] # sem nível que sirva, fica a malha inteira
	for i in im.get_surface_lod_count(0):
		var ix := im.get_surface_lod_indices(0, i)
		print("  nível %d: %d faces" % [i, ix.size() / 3])
		if ix.size() / 3 >= int(a[2]): best = ix
	var f := FileAccess.open(a[1], FileAccess.WRITE)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	f.store_32(v.size()); f.store_32(best.size())
	f.store_buffer(v.to_byte_array())
	f.store_buffer((arr[Mesh.ARRAY_NORMAL] as PackedVector3Array).to_byte_array())
	f.store_buffer((arr[Mesh.ARRAY_TEX_UV] as PackedVector2Array).to_byte_array())
	f.store_buffer(best.to_byte_array())
	quit()
