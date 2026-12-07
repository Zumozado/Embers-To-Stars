extends SceneTree
var main
var frame := 0
func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	frame += 1
	if frame == 10:
		var p = main.player
		p.hearth().camped = false
		for i in 90:
			main._end_turn()
			main.event_open = false
			main.game_over = false
			if (i + 1) % 15 == 0:
				for t in main.tribes:
					if t.minor:
						continue
					var row := []
					for id in GameData.PALEO_TECHS:
						row.append("%s %d" % [id.substr(0, 4), int(t.tech.get(id, 0.0))])
					print("T%d %-14s pop %2d found %s | %s" % [i + 1, t.tribe_name.substr(0, 14), t.population(), str(t.founded_turn) if t.founded else "-", ", ".join(row)])
		return true
	return false
