extends RefCounted
## v1 shared records belong to Free Trace. Do not overwrite the previous native
## app's directory; import its profile once if the new location is empty.
const FILE := "user://vector_arcade.cfg"
const MODES := ["wake", "trace"]
var mode := "wake"
var muted := false
var chase := false
var best := {"wake": 0, "trace": 0}
var records := {"wake": [], "trace": []}

func restore(destination: String = FILE, legacy_path: String = "") -> void:
	var f := ConfigFile.new()
	var source := destination
	if not FileAccess.file_exists(source) and legacy_path != "": source = legacy_path
	if not FileAccess.file_exists(source) or f.load(source) != OK: return
	chase = f.get_value("cabinet", "chase", false) == true
	muted = bool(f.get_value("cabinet", "muted", false))
	var selected := str(f.get_value("cabinet", "mode", "wake"))
	mode = selected if selected in MODES else "wake"
	var old_format := not f.has_section_key("cabinet", "version")
	for game_mode in MODES:
		var section: String = "cabinet" if old_format and game_mode == "trace" else game_mode
		best[game_mode] = maxi(0, int(f.get_value(section, "best", 0)))
		records[game_mode] = []
		var entries = f.get_value(section, "records", [])
		if not entries is Array: continue
		for entry in entries:
			if entry is Dictionary and entry.has_all(["score", "level", "seconds", "date"]):
				records[game_mode].append(entry)
			if records[game_mode].size() == 5: break
	if old_format or source != destination: save(destination)

func add_run(points: int, level: int, seconds: int, banks: int) -> void:
	best[mode] = maxi(best[mode], points)
	var list: Array = records[mode]
	list.append({"score":points, "level":level, "seconds":seconds, "banks":banks, "date":Time.get_date_string_from_system()})
	list.sort_custom(func(a, b): return a.score > b.score if a.score != b.score else a.seconds < b.seconds)
	if list.size() > 5: list.resize(5)

func save(destination: String = FILE) -> void:
	var f := ConfigFile.new()
	f.set_value("cabinet", "version", 2)
	f.set_value("cabinet", "muted", muted)
	f.set_value("cabinet", "chase", chase)
	f.set_value("cabinet", "mode", mode)
	for game_mode in MODES:
		f.set_value(game_mode, "best", best[game_mode])
		f.set_value(game_mode, "records", records[game_mode])
	if f.save(destination) != OK: push_warning("The local profile could not be saved.")
	elif OS.has_feature("web"): JavaScriptBridge.force_fs_sync()
