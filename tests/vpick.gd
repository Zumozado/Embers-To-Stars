extends SceneTree
var main
var frame := 0
func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	frame += 1
	if frame == 15:
		var t = main.player
		var h = t.hearth()
		main.selected = h
		main.multi = [h]
		for id in GameData.PALEO_TECHS:
			main._tech_gain(t, id, 100.0, "Cheat")
		main._make_camp(h)
		h.population = 12
		t.camp_turns = 3
		main._on_action("found")
		print("picker ", main.camp_pick, " kind ", main.pick_kind, " valid here ", main.pick_ratings.has(h.pos), " why ", main._can_found_now(h))
		main._on_action("found")
		print("spot ", main._camp_spot_block(h.pos, h))
		print(main.log_lines.slice(-4))
		print("founded ", t.founded, " age ", t.age)
		return true
	return false
