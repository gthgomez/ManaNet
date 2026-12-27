extends Control
## The angular ManaNet logotype scales independently of the scenery.
const GLYPHS := {
	"M": [[0,94],[10,5],[33,5],[69,48],[111,5],[134,5],[127,94],[101,94],[105,44],[67,83],[32,44],[26,94]],
	"A": [[0,94],[61,0],[119,94],[36,94],[49,74],[78,74],[60,42],[29,94]],
	"N": [[0,94],[3,0],[80,55],[80,5],[105,5],[105,99],[26,44],[26,94]],
	"E": [[0,94],[0,5],[93,5],[78,25],[25,25],[25,40],[84,40],[70,58],[25,58],[25,74],[93,74],[78,94]],
	"T": [[0,25],[14,5],[117,5],[104,25],[71,25],[71,94],[46,94],[46,25]],
}
const OFFSETS := [0,131,252,362,482,596,683]

static func glyph_at(i: int) -> Array:
	if i == 3:
		return [[0,94],[61,0],[119,94],[90,94],[60,42],[29,94]]
	return GLYPHS[BrandCopy.PRODUCT_NAME[i]]

func _draw() -> void:
	var scale_factor := minf(size.x/800., size.y/100.)
	if scale_factor <= 0:
		return
	var offset := (size-Vector2(800,100)*scale_factor)*.5
	for i in BrandCopy.PRODUCT_NAME.length():
		var glyph := glyph_at(i)
		var points := PackedVector2Array()
		var colors := PackedColorArray()
		for p in glyph:
			points.append(offset+Vector2(OFFSETS[i]+p[0],p[1])*scale_factor)
			colors.append(Color.WHITE.lerp(Color("bed6ef"),float(p[1])/100.))
		draw_polygon(points,colors)
		points.append(points[0])
		draw_polyline(points,Color("d3e8ff"),.8,true)
	draw_colored_polygon(PackedVector2Array([offset+Vector2(423,60)*scale_factor,
		offset+Vector2(403,94)*scale_factor,offset+Vector2(443,94)*scale_factor]), Color("ffcf68"))
