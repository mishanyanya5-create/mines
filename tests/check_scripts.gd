extends Node
## Загружает каждый скрипт и каждую сцену проекта и печатает, что не открылось:
##   godot --headless --path . res://tests/check_scripts.tscn
func _ready() -> void:
	var bad := 0
	var n := 0
	for dir: String in ["res://scripts", "res://scenes", "res://tools", "res://tests"]:
		for f in _walk(dir):
			n += 1
			var r: Resource = load(f)
			var ok := r != null
			if r is GDScript: ok = (r as GDScript).can_instantiate()
			if not ok:
				bad += 1
				print("ПЛОХО: ", f)
	print("Проверено файлов: %d, с ошибками: %d" % [n, bad])
	get_tree().quit(1 if bad > 0 else 0)
func _walk(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd") or f.ends_with(".tscn"): out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir): out.append_array(_walk(dir + "/" + d))
	return out
