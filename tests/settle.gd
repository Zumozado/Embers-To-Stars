extends SceneTree
var main
var frame := 0
var mode := "camp"
func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	for a in OS.get_cmdline_user_args():
		mode = a
func _process(_d: float) -> bool:
	frame += 1
	if frame == 15:
		for c in main.get_children():
			if c is CanvasLayer and c.layer == 20:
				c.queue_free()
		var h = main.player.hearth()
		for x in Hex.in_range(h.pos, 9):
			if main.tiles.has(x):
				main.tiles[x].explored = true
		main.selected = h
		main.multi = [h]
		main._focus(h.pos)
		main._on_action("camp" if mode == "camp" else "found")
		print(mode, " picks ", main.camp_sugs.size(), " rated ", main.pick_ratings.size())
		for r in main.camp_sugs.slice(0, 3):
			print(r.hex, " ", r.stars, "* raw ", snapped(r.raw, 0.1), " F", snapped(r.food,0.1), " P", r.production, " S", snapped(r.science,0.1), " Fa", r.faith, " D", r.defence, " ", r.water, " ", r.harbour, " ", r.pros)
		if main.camp_sugs.size() > 0:
			main.hover = main.camp_sugs[0].hex
			main._update_preview()
			main._update_tile_info()
	if frame == 40:
		root.get_viewport().get_texture().get_image().save_png("res://tests/settle_%s.png" % mode)
		return true
	return false
