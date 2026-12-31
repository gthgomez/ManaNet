extends SceneTree
## Run with Godot --headless -s tools/tech_preview.gd to rebuild the candidate PNGs.
func _initialize() -> void:
	var root := "res://art/candidates/tech/"
	var count := 0
	for file in DirAccess.get_files_at(root):
		if not file.ends_with(".svg"):
			continue
		var image := Image.new()
		if image.load_svg_from_string(FileAccess.get_file_as_string(root + file), 4.) != OK:
			quit(1)
			return
		image.convert(Image.FORMAT_RGBA8)
		for size in [256, 64]:
			var raster := image.duplicate() as Image
			if size == 64:
				raster = image.get_region(Rect2i(24, 0, 336, 336))
			raster.resize(size, size, Image.INTERPOLATE_LANCZOS)
			var suffix := "_icon.png" if size == 64 else ".png"
			if raster.save_png(root + file.get_basename() + suffix) != OK:
				quit(1)
				return
			count += 1
	print("Tech previews rendered: ", count)
	quit(0 if count == 12 else 1)
