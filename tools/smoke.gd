extends SceneTree

var failures := 0
var view: SubViewport
var game: Node2D

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	view.push_input(e, true)

func click(cell: Vector2i, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.pressed = true
	e.button_index = button
	e.position = game.center(cell)
	view.push_input(e, true)

func route(cells: Array) -> void:
	for cell: Vector2i in cells:
		click(cell)

func rest(index: int) -> void:
	for i in range(500):
		if game.units[index].orders.is_empty():
			return
		await process_frame
	check(false, "Die was still moving after the frame budget")

func run() -> void:
	view = SubViewport.new()
	view.size = Vector2i(1100, 690)
	root.add_child(view)
	game = (load("res://main.tscn") as PackedScene).instantiate()
	view.add_child(game)
	await process_frame
	var a := Vector2i(3, 2)
	var b := Vector2i(6, 2)
	check(game.remaining == 46.0 and not game.started, "Planning doesn't run the timer")
	click(Vector2i(3,4))
	check(game.units[0].draft.is_empty(), "Reject nonadjacent cells")
	route([Vector2i(2,2), a])
	check(game.preview(0).face == 6 and game.preview(0).end == a, "EE predicts six on the relay")
	var pointer := InputEventMouseMotion.new()
	pointer.position = Vector2(20, 20)
	view.push_input(pointer, true)
	check("Arrival 6" in game.route_line(0) and "Relay needs 6" in game.route_line(0), "Preview stays visible away from the board")
	key(KEY_BACKSPACE)
	check(game.preview(0).face == 5 and game.units[0].draft.size() == 1, "Undo recomputes the preview")
	key(KEY_ESCAPE)
	check(game.units[0].draft.is_empty(), "Escape clears the current draft")
	route([Vector2i(1,1), Vector2i(2,1), Vector2i(3,1), a])
	check(game.preview(0).face == 1 and game.preview(0).end == a, "NEES reaches the same relay with one")
	key(KEY_ENTER)
	key(KEY_2)
	route([Vector2i(6,3), b])
	check(game.preview(1).face == 6, "B's NN route predicts six")
	click(b, MOUSE_BUTTON_RIGHT)
	check(game.units[0].orders.size() == 4 and game.units[1].orders.size() == 2, "Two independent committed orders coexist")
	await rest(1)
	check(game.energized[1] and game.units[1].faces[0] == 6 and not game.units[0].orders.is_empty(), "B finishes while A is rolling")
	await rest(0)
	check(not game.energized[0] and game.units[0].faces[0] == 1 and "rejected top 1" in game.feedback, "Wrong face does not lock the relay")
	key(KEY_1)
	route([Vector2i(3,1), Vector2i(2,1), Vector2i(1,1), Vector2i(1,2), Vector2i(2,2), a])
	check(game.preview(0).face == 6 and game.preview(0).end == a, "Reverse the detour and recover on the same attempt")
	key(KEY_ENTER)
	await rest(0)
	check(game.result == "SIGNAL RESTORED" and game.energized == [true, true], "Two matching arrivals win")
	key(KEY_R)
	check(game.units[0].faces == game.BASE and game.units[1].faces == game.BASE and game.remaining == 46.0 and game.energized == [false,false], "Restart resets both dice and the clock")
	route([Vector2i(2,2), a])
	key(KEY_ENTER)
	game._process(46.0)
	check(game.result == "SIGNAL LOST" and game.energized == [true,false], "Window expires if just one relay is locked")
	key(KEY_R)
	check(game.result.is_empty() and not game.started, "Loss is restartable")
	print("SIGNAL_SMOKE_%s failures=%d" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
