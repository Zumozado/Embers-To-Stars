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
		main._make_camp(h)
		for i in 25:
			main._end_turn()
			main.event_open = false
		main._tech_gain(t, "foraging", 100.0, "Test")
		main._tech_gain(t, "hunting", 100.0, "Test")
		for m in t.materials:
			t.materials[m] = 30
		main._build_structure("baskets")
		main._build_structure("blind")
		for i in 6:
			main._end_turn()
			main.event_open = false
		main.selected = h
		for c in main.get_children():
			if c is CanvasLayer and c.layer == 20:
				c.queue_free()
		main.event_open = false
		main._open_tech()
	if frame == 45:
		root.get_viewport().get_texture().get_image().save_png("res://tests/pk1.png")
		main._close_popup()
		for c in main.get_children():
			if c is CanvasLayer and c.layer == 20:
				c.queue_free()
		main.event_open = false
		main._open_camp()
	if frame == 75:
		root.get_viewport().get_texture().get_image().save_png("res://tests/pk2.png")
		main._close_camp()
		main._toggle_drawer()
		var tabs = main.crafts_box.get_parent().get_parent()
		tabs.current_tab = tabs.get_tab_idx_from_control(main.crafts_box.get_parent())
		main._refresh()
	if frame == 105:
		root.get_viewport().get_texture().get_image().save_png("res://tests/pk3.png")
		return true
	return false
