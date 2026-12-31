extends Node
# Dijalankan di Actions: buka lobby dan ketiga map untuk menangkap error script.

func _ready() -> void:
    var lobby: Node = load("res://scenes/main.tscn").instantiate()
    add_child(lobby)
    await get_tree().create_timer(0.5).timeout
    lobby._choose_map()
    lobby._settings()
    lobby._guide()
    lobby._about()
    lobby.queue_free()
    for i in 3:
        SaveManager.map_id = i
        SaveManager.resume = false
        var game: Node = load("res://scenes/gameplay.tscn").instantiate()
        game.process_mode = Node.PROCESS_MODE_PAUSABLE
        add_child(game)
        await get_tree().create_timer(0.5).timeout
        game.open_bag()
        game.resume_game()
        game._hurt()
        game.pause_game()
        game.resume_game()
        game.player.global_position = game.info["items"][0]
        game.interact()
        await get_tree().create_timer(0.3).timeout
        assert(game.collected.size() == 1)
        game.queue_free()
        await get_tree().process_frame
    SaveManager.clear_save()
    print("SMOKE OK")
    get_tree().quit()
