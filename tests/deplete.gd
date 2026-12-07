extends SceneTree
var main
var frame := 0
func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
func _land_food(b) -> float:
	var plan = main._land_plan(b, b.population)
	var f := 0.0
	for x in plan:
		for w in plan[x]:
			f += w[2]
	return f
func _process(_d: float) -> bool:
	frame += 1
	if frame == 5:
		var p = main.player
		var b = p.hearth()
		for h in main.tiles:
			main.tiles[h].explored = true
		var sc = main._settle_scan(p, "camp", b)
		if OS.get_cmdline_user_args().has("good") and not sc.picks.is_empty():
			b.pos = sc.picks[0].hex
		for n in [2, 5, 8, 10]:
			main._make_camp(b)
			# fresh land
			for h in main._camp_area(b.pos):
				main.tiles[h].food = main.tiles[h].food_max
			var line := "pop %2d:" % n
			var under := -1
			for i in 40:
				b.population = n
				var f := _land_food(b)
				if i % 4 == 0:
					var stock := 0.0
					for h in main._camp_area(b.pos):
						stock += main.tiles[h].food
					line += " t%d=%.1f(%d)" % [i, f, int(stock)]
				if under < 0 and f < n:
					under = i
				main._end_turn()
				main.event_open = false
				main.game_over = false
				if not b.camped:
					main._make_camp(b)
			print(line, "  | first turn with land food < people: ", under)
		var t = 0.0
		for h in main._camp_area(b.pos):
			t += main.tiles[h].food_max
		print("land max game+plants in 7 hexes: ", t, " terrain ", main.tiles[b.pos].terrain, " river ", main.tiles[b.pos].river)
		return true
	return false
