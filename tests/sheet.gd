extends SceneTree
## Склеивает картинки в один лист: -s tests/sheet.gd -- out.png ячейка столбцы a.png b.png ...
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var cell := int(a[1]); var cols := int(a[2]); var files := a.slice(3)
	var rows := ceili(files.size() / float(cols))
	var out := Image.create(cell * cols, cell * rows, false, Image.FORMAT_RGB8)
	out.fill(Color(0.35, 0.35, 0.4))
	for i in files.size():
		var im := Image.load_from_file(files[i])
		if im == null: continue
		im.convert(Image.FORMAT_RGBA8)
		var k := minf(float(cell - 6) / im.get_width(), float(cell - 6) / im.get_height())
		im.resize(maxi(1, int(im.get_width() * k)), maxi(1, int(im.get_height() * k)), Image.INTERPOLATE_LANCZOS)
		out.convert(Image.FORMAT_RGBA8)
		out.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i((i % cols) * cell + 3, (i / cols) * cell + 3))
	out.save_png(a[0])
	quit()
