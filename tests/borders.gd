extends SceneTree
var main
var frame := 0
func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	frame += 1
	if frame == 5:
		main.player.is_ai = true
		for i in 130:
			main._end_turn()
			main.event_open = false
			if i % 20 == 19:
				var s := "T%d " % main.turn
				for t in main.tribes:
					if t.minor:
						continue
					var n := 0
					for h in main.tiles:
						if main.tiles[h].get("owner", -1) == main.tribes.find(t):
							n += 1
					s += "%s founded=%s land=%d | " % [t.tribe_name.left(10), t.founded, n]
				var j := 0
				for t in main.tribes:
					if t.minor and t.flags.get("joined", false):
						j += 1
				print(s, " minors joined ", j)
		for c in main.cities:
			print(c.owner.tribe_name, " grown ", c.grown, " infl/turn ", main._city_influence(c))
		return true
	return false
