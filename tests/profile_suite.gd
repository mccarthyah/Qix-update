extends RefCounted
## Exercise both the existing web profile and relocation from the old native
## app directory. Only unique, disposable test files are touched.
const Profile = preload("res://game/profile.gd")

func run_all(check: Callable) -> void:
	var base := OS.get_cache_dir().path_join("wakewright-test-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	var old := base + "-v1.cfg"
	var dest := base + "-v2.cfg"
	var record := {"score": 128, "level": 1, "seconds": 21, "date": "2026-12-10"}
	var f := ConfigFile.new()
	f.set_value("cabinet", "best", 150)
	f.set_value("cabinet", "muted", true)
	f.set_value("cabinet", "records", [record])
	check.call(f.save(old) == OK, "create a v1 profile fixture")
	var p := Profile.new()
	p.restore(dest, old)
	check.call(p.mode == "wake" and p.muted and p.best == {"trace": 150, "wake": 0}, "import v1 mute preference and classic high score without giving Wake Run points")
	check.call(p.records.trace == [record] and p.records.wake.is_empty() and not p.chase, "classic records stay in Free Trace; existing profiles default to overhead")
	f.load(old)
	check.call(not f.has_section_key("cabinet", "version") and FileAccess.file_exists(dest), "native migration does not change the old profile")
	for i in 7: p.add_run(60 + i, 1, 18, i)
	p.mode = "trace"
	p.chase = true
	p.save(dest)
	var again := Profile.new()
	again.restore(dest, old)
	again.restore(dest, old)
	check.call(again.best == {"trace": 150, "wake": 66} and again.mode == "trace" and again.muted, "mode-specific high scores and selected mode round-trip")
	check.call(again.chase, "camera preference round-trips independently of the mode or its ledger")
	check.call(again.records.trace == [record] and again.records.wake.size() == 5 and again.records.wake[0].banks == 6 and again.records.wake[4].score == 62, "keep separate top fives, no duplicates on reload")
	var web := Profile.new()
	web.restore(old) # Existing user:// mount: update the schema in place.
	f.load(old)
	check.call(f.get_value("cabinet", "version", 0) == 2 and web.records.trace == [record], "migrate an existing same-path web profile without resetting its records")
	DirAccess.remove_absolute(old)
	DirAccess.remove_absolute(dest)
