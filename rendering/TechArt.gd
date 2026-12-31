extends RefCounted
## Opt-in device previews only. Normal exports retain the reviewed production set.
static func resolve(source: String, icon := false) -> String:
	if OS.has_feature("tech_preview"):
		var name := source.get_file().get_basename()
		var path := "res://art/candidates/tech/%s%s.png" % [name, "_icon" if icon else ""]
		if ResourceLoader.exists(path):
			return path
	return source
