extends SceneTree
## Macht aus den Rohdaten von tools/models/build.py die Modelle des Spiels: assets/models/*.tsm
## Vereinfachte Fassungen für die Ferne rechnet Godot selbst (meshoptimizer).
## godot --headless --path . -s tools/bake_models.gd

const FROM := "/tmp/ts_models"


func _initialize() -> void:
	var total := 0
	for file in DirAccess.get_files_at(FROM):
		if file.ends_with(".raw"):
			total += _bake(file.get_basename())
	print("Modelle fertig, %d KB" % (total / 1024))
	quit()


func _bake(title: String) -> int:
	var f := FileAccess.open(FROM + "/" + title + ".raw", FileAccess.READ)
	var out := StreamPeerBuffer.new()
	var parts := f.get_32()
	out.put_32(parts)
	for p in parts:
		var kind := f.get_buffer(f.get_32()).get_string_from_utf8()
		var n := f.get_32()
		var m := f.get_32()
		var pos := f.get_buffer(n * 12)
		var nrm := f.get_buffer(n * 12)
		var uv := f.get_buffer(n * 8)
		var col := f.get_buffer(n * 16)
		var extra := f.get_buffer(n * 4)
		var idx := f.get_buffer(m * 4)
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = pos.to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = nrm.to_vector3_array()
		a[Mesh.ARRAY_INDEX] = idx.to_int32_array()
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
		if kind != "leaf":
			im.generate_lods(60.0, 25.0, [])
		out.put_utf8_string(kind)
		out.put_32(n)
		for b: PackedByteArray in [pos, nrm, uv, col, extra]:
			out.put_data(b)
		out.put_32(m)
		out.put_data(idx)
		var lods := im.get_surface_lod_count(0)
		out.put_32(lods)
		for l in lods:
			var li := im.get_surface_lod_indices(0, l)
			out.put_float(im.get_surface_lod_size(0, l))
			out.put_32(li.size())
			out.put_data(li.to_byte_array())
	var w := FileAccess.open_compressed("res://assets/models/%s.tsm" % title, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	w.store_buffer(out.data_array)
	w.close()
	return FileAccess.open("res://assets/models/%s.tsm" % title, FileAccess.READ).get_length()
