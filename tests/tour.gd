extends SceneTree
## Screenshot tour of the nomad phase: start, camp picker, camp screen (yields on/off), mid-game map, knowledge.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 1600x900 -s res://tests/tour.gd
var main
var frame := 0
func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("res://tests/tour_%s.png" % n)
func _quiet() -> void:
	for c in main.get_children():
		if c is CanvasLayer and c.layer == 20:
			c.queue_free()
	main.event_open = false
	main.historic_queue.clear()
	main.historic_busy = false
	if main.ui_top:
		for c in main.ui_top.get_children():
			if c is PanelContainer and c.offset_top == 120:
				c.queue_free()
func _process(_d: float) -> bool:
	frame += 1
	var t = main.player
	var h = t.hearth() if t else null
	match frame:
		15:
			_quiet()
			main.selected = h
			main._focus(h.pos)
		40:
			_shot("1_start")
			main.multi = [h]
			main._on_action("camp")
			if main.camp_sugs.size() > 0:
				main.hover = main.camp_sugs[0].hex
				main._update_preview()
				main._update_tile_info()
		70:
			_shot("2_camp_picker")
			main.camp_pick = false
			main._hide_camp_suggestions()
			main._make_camp(h)
			for i in 28:
				main._end_turn()
				_quiet()
			main._tech_gain(t, "foraging", 100.0, "Test")
			main._tech_gain(t, "hunting", 100.0, "Test")
			for m in t.materials:
				t.materials[m] = 30
			main._build_structure("baskets")
			main._build_structure("blind")
			main._build_structure("nets")
			for i in 4:
				main._end_turn()
				_quiet()
			_quiet()
			main._open_camp()
		100:
			_quiet()
		115:
			_shot("3_camp_screen")
			main.camp_yields = false
		135:
			_shot("4_camp_yields_off")
			main.camp_yields = true
			main._close_camp()
			for x in Hex.in_range(main.player.hearth().pos, 12):
				if main.tiles.has(x):
					main.tiles[x].explored = true
			main.hover = Vector2i(-9999, -9999)
			main.hex_panel.visible = false
			main.camera.zoom = Vector2(0.8, 0.8)
			main.camera.position = Hex.to_pixel(main.player.hearth().pos)
			main.camera_target = main.camera.position
			_quiet()
		150:
			main.hover = Vector2i(-9999, -9999)
			main.hex_panel.visible = false
		165:
			_shot("5_map")
			main._open_tech()
		195:
			_shot("6_knowledge")
			return true
	return false
