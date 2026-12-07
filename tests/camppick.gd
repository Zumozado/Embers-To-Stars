extends SceneTree
var main
var frame := 0
var target
func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	frame += 1
	if frame == 15:
		var h = main.player.hearth()
		main.selected = h
		main.multi = [h]
		main._on_action("camp")
		print("pick mode ", main.camp_pick)
		# choose a hex 2 away that's passable
		for c in Hex.in_range(h.pos, 7):
			if main.tiles.has(c):
				main.tiles[c].explored = true
		for c in Hex.in_range(h.pos, 7):
			if Hex.distance(c, h.pos) >= 4 and main.tiles.has(c) and main._find_path(h, c).size() >= 4 and main._passable(c) and main._camp_spot_block(c, h) == "" and main._animal_at(c) < 0:
				target = c
				break
		print("target ", target)
		main.hover = target
		main._update_preview()
		main._update_tile_info()
		main._focus(target)
	if frame == 40:
		root.get_viewport().get_texture().get_image().save_png("res://tests/camppick.png")
		var h = main.player.hearth()
		print("path ", main._find_path(h, target).size(), " block ", main._camp_spot_block(target, h))
		main._on_left_click(target)
		print("after click: camped ", h.camped, " pos ", h.pos, " target ", target, " camp_at ", h.camp_at, " pick ", main.camp_pick)
		for i in 6:
			if h.camped:
				break
			main._end_turn()
			main.event_open = false
		print("later: camped ", h.camped, " pos ", h.pos)
		return true
	return false
