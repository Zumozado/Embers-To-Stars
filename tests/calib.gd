extends SceneTree
var main
var frame := 0
func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	frame += 1
	if frame == 10:
		for h in main.tiles:
			main.tiles[h].explored = true
		var b = main.player.hearth()
		for kind in ["settlement", "camp"]:
			var raws := []
			var t0 := Time.get_ticks_msec()
			var sc = main._settle_scan(main.player, kind, b)
			for h in sc.ratings:
				raws.append(sc.ratings[h].raw)
			raws.sort()
			var n := raws.size()
			print(kind, " n=", n, " ms=", Time.get_ticks_msec() - t0, " p10 ", snapped(raws[n/10],0.1), " p50 ", snapped(raws[n/2],0.1), " p75 ", snapped(raws[n*3/4],0.1), " p90 ", snapped(raws[n*9/10],0.1), " p97 ", snapped(raws[n*97/100],0.1), " max ", snapped(raws[-1],0.1), " picks ", sc.picks.size())
		return true
	return false
