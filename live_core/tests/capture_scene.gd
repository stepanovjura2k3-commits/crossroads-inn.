extends SceneTree

const LiveTavern = preload("res://scripts/live_tavern.gd")

func _initialize() -> void:
    call_deferred("_capture")

func _capture() -> void:
    var game = LiveTavern.new()
    root.add_child(game)
    await process_frame
    game.tavern_open = true
    game._spawn_guest()
    game._spawn_guest()
    game._spawn_guest()
    for i in range(210):
        await process_frame
    var image := root.get_texture().get_image()
    if image == null or image.is_empty():
        printerr("LIVE_TAVERN_PREVIEW: could not read viewport")
        quit(1)
        return
    var error: Error = image.save_png("res://live_tavern_preview.png")
    if error != OK:
        printerr("LIVE_TAVERN_PREVIEW: could not save image: ", error)
        quit(1)
        return
    print("LIVE_TAVERN_PREVIEW: PASS ", image.get_width(), "x", image.get_height())
    quit(0)
