extends Node
## Entwickler-Werkzeug: misst, wie schnell ein Saal mit viel Popcorn läuft.
##   godot --headless res://tests/perf_check.tscn -- [saal-index]

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Locations := preload("res://scripts/locations.gd")


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var index := int(args[0]) if args.size() > 0 else _Locations.HALLS.size() - 1
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	var t0 := Time.get_ticks_msec()
	main.travel(main.player, index)
	await get_tree().process_frame
	print("Aufbau Saal %d: %d ms, Popcorn: %d" % [index, Time.get_ticks_msec() - t0, main.hall.popcorn_count()])
	await get_tree().create_timer(0.5).timeout
	var t1 := Time.get_ticks_usec()
	for i in 120:
		await get_tree().physics_frame
	print("120 Frames: %.1f ms pro Frame" % ((Time.get_ticks_usec() - t1) / 120000.0))
	get_tree().quit()
