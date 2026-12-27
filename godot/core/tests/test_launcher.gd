extends GdUnitTestSuite
## The launcher opens with every registered game, and settings round-trip through the config file.


func test_launcher_lists_the_games() -> void:
	var runner := scene_runner("res://core/ui/launcher.tscn")
	await runner.simulate_frames(10, 50)
	var launcher = runner.scene()
	assert_int(launcher._cards.size()).is_equal(GameRegistry.GAMES.size())
	# the launcher comes back on the game played last
	assert_str(GameRegistry.GAMES[launcher._selected]["id"]).is_equal(Settings.last_game if Settings.last_game != "" else GameRegistry.GAMES[0]["id"])


func test_every_playable_game_scene_exists() -> void:
	for g in GameRegistry.GAMES:
		if g["scene"] != "":
			assert_bool(ResourceLoader.exists(g["scene"])).is_true()


func test_settings_save_and_load() -> void:
	var before: float = Settings.volume["Music"]
	Settings.volume["Music"] = 0.35
	Settings.save_settings()
	Settings.volume["Music"] = 1.0
	Settings.load_settings()
	assert_float(Settings.volume["Music"]).is_equal_approx(0.35, 0.001)
	Settings.volume["Music"] = before
	Settings.save_settings()


func test_pause_menu_is_on_screen() -> void:
	var host := Node.new()
	add_child(host)
	var pause := PauseMenu.new()
	host.add_child(pause)
	await get_tree().process_frame
	pause._open()
	await get_tree().process_frame
	await get_tree().process_frame
	var panel: Control = pause._buttons[0].get_parent().get_parent()
	var screen := Rect2(Vector2.ZERO, pause.get_viewport().get_visible_rect().size)
	assert_bool(screen.encloses(panel.get_global_rect())).is_true()
	pause._resume()
	host.queue_free()


func test_in_game_credits_match_credits_md() -> void:
	var root := ProjectSettings.globalize_path("res://").path_join("../CREDITS.md").simplify_path()
	if not FileAccess.file_exists(root):
		return
	assert_str(FileAccess.get_file_as_string("res://core/ui/credits.md")).is_equal(FileAccess.get_file_as_string(root))


func test_games_loaded_by_the_loading_screen_stop_when_paused() -> void:
	# the loading screen runs while the tree is paused; the game it hosts must not, or the pause menu leaks input
	var screen := LoadingScreen.new()
	LoadingScreen.target = "res://games/glimmerdeep/scenes/cave_player.tscn"
	add_child(screen)
	for i in 600:
		if screen._game != null:
			break
		await get_tree().process_frame
	assert_object(screen._game).is_not_null()
	get_tree().paused = true
	assert_bool(screen._game.can_process()).is_false()
	get_tree().paused = false
	LoadingScreen.target = ""
	screen.queue_free()


func test_styles_filter_the_cards() -> void:
	var runner := scene_runner("res://core/ui/launcher.tscn")
	await runner.simulate_frames(5, 30)
	var launcher = runner.scene()
	launcher._set_style("Sports")
	var vis: Array = launcher._visible_games()
	assert_int(vis.size()).is_equal(GameRegistry.GAMES.filter(func(g): return g.get("style", "") == "Sports").size())
	assert_str(GameRegistry.GAMES[launcher._selected]["style"]).is_equal("Sports")
	launcher._set_style("")
	assert_int(launcher._visible_games().size()).is_equal(GameRegistry.GAMES.size())


## Every floating object exists (a renamed model leaves a hole), and every game's dresser can dress.
func test_floating_objects_exist() -> void:
	for g in GameRegistry.GAMES:
		for prop in g.get("props", []):
			assert_bool(ResourceLoader.exists(prop[0])).override_failure_message("%s: %s is missing" % [g["id"], prop[0]]).is_true()
		if g.has("dress"):
			var script := load(g["dress"]) as GDScript
			assert_bool(script.get_script_method_list().any(func(m): return m["name"] == "dress")).is_true()


## Leaving the menu while a thread is still loading surfaces must not freeze it.
func test_leaving_while_the_objects_are_dressed() -> void:
	var was: String = Settings.last_game
	var menu := (load("res://core/ui/launcher.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(menu)
	menu._select_game(GameRegistry.GAMES.find(GameRegistry.find("brassflow")), false)
	await get_tree().process_frame
	await get_tree().process_frame
	var t := Time.get_ticks_msec()
	menu.free()
	assert_int(Time.get_ticks_msec() - t).is_less(20000)
	Settings.last_game = was
	Settings.save_settings()
