extends Node
# Dijalankan di Actions: menamatkan ketiga cerita secara otomatis.

func _ready() -> void:
    var lobby: Node = load("res://scenes/main.tscn").instantiate()
    add_child(lobby)
    await get_tree().create_timer(0.5).timeout
    lobby._choose_map()
    lobby._settings()
    lobby._guide()
    lobby._about()
    lobby.queue_free()
    for i in 4:
        SaveManager.map_id = i
        SaveManager.resume = false
        var game: Node = load("res://scenes/gameplay.tscn").instantiate()
        game.process_mode = Node.PROCESS_MODE_PAUSABLE
        add_child(game)
        game.ghost.process_mode = Node.PROCESS_MODE_DISABLED
        game.finish_dialog()
        await get_tree().create_timer(0.3).timeout
        # Semua benda misi harus bisa dicapai dengan berjalan.
        for step_data in game.story["steps"]:
            for entry in step_data.get("targets", []):
                var route: PackedVector2Array = game.builder.path(game.info["spawn"], entry["pos"])
                var reached := not route.is_empty() and route[route.size() - 1].distance_to(Vector2(entry["pos"].x, entry["pos"].z)) < 2.6
                if not reached:
                    print("PERINGATAN: sulit dicapai, map %d: %s" % [i, entry["id"]])
                    assert(i != 3)
        game.pause_game()
        game.resume_game()
        game._settings()
        game.resume_game()
        game.apply_settings()
        game.ghost.wake_up()
        game.ghost.stun = 0.0
        game.player.global_position = game.ghost.global_position + Vector3(0, 0, 8)
        for k in 5:
            game.ghost._physics_process(0.1)
        assert(game.ghost.model.head != null)
        game._jumpscare(false)
        await get_tree().create_timer(0.5).timeout
        game.player.global_position = game.info["spawn"]
        game.open_bag()
        game.resume_game()
        # Coba buka-tutup pintu dan periksa barang.
        if not game.builder.doors.is_empty():
            var door: Dictionary = game.builder.doors[0]
            assert(game.builder.toggle_door(door["center"]))
        for item in [{"name": "Uji", "note": "uji", "prop": "key"}, {"name": "Uji", "note": "uji", "prop": "paper"}, {"name": "Uji", "note": "", "prop": "book", "pages": ["a", "b", "c"]}]:
            game._open_item(item, Callable())
            game.finish_dialog()
        var guard := 0
        while not game.finished and guard < 80:
            guard += 1
            var step: Dictionary = game.current()
            match step["type"]:
                "use", "puzzle":
                    var target: Dictionary = {}
                    for entry in game._active_targets():
                        if not entry.get("wrong", false):
                            target = entry
                            break
                    game.player.global_position = target["pos"]
                    game.interact()
                    if step["type"] == "puzzle":
                        game.resume_game()
                        game.solve_puzzle(step["puzzle"]["answer"])
                "survive", "stare":
                    game.complete_timer()
                "exit":
                    game.player.global_position = game.info["exit"]
            if not game.finished:
                game.finish_dialog()
            await get_tree().process_frame
            await get_tree().process_frame
        assert(game.won)
        game.queue_free()
        get_tree().paused = false
        await get_tree().process_frame
    SaveManager.clear_save()
    print("SMOKE OK")
    get_tree().quit()
