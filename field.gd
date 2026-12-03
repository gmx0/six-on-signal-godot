extends Node2D

const INK := Color("#0e1824")
const CARD := Color("#182a3b")
const GRID := Color("#21384c")
const DIM := Color("#9bb2c5")
const PAPER := Color("#eef7fd")
const LIME := Color("#bfe98a")
const RUBY := Color("#ff9b93")
const DYE := [Color("#66d8ec"), Color("#f9bf6c")]
const CELL := 78.0
const ORIGIN := Vector2(55, 134)
const RELAYS := [Vector2i(3, 2), Vector2i(6, 2)]
const STARTS := [Vector2i(1, 2), Vector2i(6, 4)]
const NEED := 6
const STEP := 0.72
const LIMIT := 46.0
const MAX_PATH := 16
const BASE := [1, 6, 3, 4, 2, 5] # top, bottom, north, south, east, west
var units: Array[Dictionary] = []
var selected := 0
var energized := [false, false]
var remaining := LIMIT
var started := false
var result := ""
var feedback := ""
var font := ThemeDB.fallback_font

func _ready() -> void:
	reset()

func reset() -> void:
	units.clear()
	for cell: Vector2i in STARTS:
		units.append({"cell":cell, "faces":BASE.duplicate(), "draft":[], "orders":[], "elapsed":0.0})
	energized = [false, false]
	selected = 0
	remaining = LIMIT
	started = false
	result = ""
	feedback = "Ready. Roll each die onto its relay with a six on top."
	queue_redraw()

func roll(f: Array, d: Vector2i) -> Array:
	match d:
		Vector2i.UP: return [f[3], f[2], f[0], f[1], f[4], f[5]]
		Vector2i.DOWN: return [f[2], f[3], f[1], f[0], f[4], f[5]]
		Vector2i.RIGHT: return [f[5], f[4], f[2], f[3], f[0], f[1]]
		Vector2i.LEFT: return [f[4], f[5], f[2], f[3], f[1], f[0]]
	return f.duplicate()

func valid(cell: Vector2i, index: int) -> bool:
	return cell.y >= 0 and cell.y < 5 and ((cell.x >= 0 and cell.x <= 3) if index == 0 else (cell.x >= 5 and cell.x <= 8))

func center(cell: Vector2i) -> Vector2:
	return ORIGIN + Vector2(cell) * CELL + Vector2.ONE * CELL * 0.5

func die_position(u: Dictionary) -> Vector2:
	var p := center(u.cell)
	if not u.orders.is_empty():
		p = p.lerp(center(u.orders[0]), clampf(u.elapsed / STEP, 0.0, 1.0))
	return p

func preview(index: int) -> Dictionary:
	var u := units[index]
	var f: Array = u.faces
	var c: Vector2i = u.cell
	var path: Array = u.orders if not u.orders.is_empty() else u.draft
	for next: Vector2i in path:
		f = roll(f, next - c)
		c = next
	return {"face":f[0], "end":c, "legs":path.size(), "eta":path.size() * STEP - u.elapsed}

func route_line(index: int) -> String:
	var u := units[index]
	var p := preview(index)
	if p.legs == 0:
		return "Top %d  |  Relay needs %d" % [u.faces[0], NEED]
	return "Arrival %d  |  Relay needs %d  |  %.1fs" % [p.face, NEED, p.eta]

func add_step(cell: Vector2i) -> void:
	var u := units[selected]
	if not u.orders.is_empty():
		feedback = "That die is rolling. Select the other die to plan its route."
		return
	if u.draft.size() >= MAX_PATH:
		feedback = "Route is full. Commit it or undo a step."
		return
	var end: Vector2i = u.cell if u.draft.is_empty() else u.draft.back()
	if not valid(cell, selected) or absi(cell.x - end.x) + absi(cell.y - end.y) != 1:
		feedback = "Choose a neighboring square in this die’s lane."
		return
	u.draft.append(cell)
	var p := preview(selected)
	if p.end == RELAYS[selected]:
		feedback = "Relay match. Press Enter to roll." if p.face == NEED else "Wrong arrival face. Undo or extend the route before committing."
	else:
		feedback = "Route planned. Keep adding steps or press Enter to roll."

func commit() -> void:
	var u := units[selected]
	if not u.orders.is_empty() or u.draft.is_empty():
		return
	u.orders = u.draft.duplicate()
	u.draft.clear()
	started = true
	feedback = "Rolling. You can plan and start the other die now."

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_R:
			reset()
			return
		if not result.is_empty():
			return
		match e.keycode:
			KEY_1: selected = 0
			KEY_2: selected = 1
			KEY_ENTER, KEY_KP_ENTER: commit()
			KEY_BACKSPACE:
				if not units[selected].draft.is_empty(): units[selected].draft.pop_back()
			KEY_ESCAPE: units[selected].draft.clear()
		queue_redraw()
	if not e is InputEventMouseButton or not e.pressed or not result.is_empty():
		return
	if e.button_index == MOUSE_BUTTON_RIGHT:
		commit()
	elif e.button_index == MOUSE_BUTTON_LEFT:
		var cell := Vector2i(floorv((e.position - ORIGIN) / CELL))
		var clicked := -1
		for i in range(units.size()):
			if Rect2(Vector2(810, 159 + i * 125), Vector2(242, 105)).has_point(e.position) or die_position(units[i]).distance_to(e.position) < 24:
				clicked = i
		if clicked != -1 and (clicked != selected or units[selected].draft.is_empty()):
			selected = clicked
		elif cell.x >= 0 and cell.x < 9 and cell.y >= 0 and cell.y < 5:
			add_step(cell)
	queue_redraw()

func floorv(v: Vector2) -> Vector2:
	return Vector2(floorf(v.x), floorf(v.y))

func _process(dt: float) -> void:
	if not started or not result.is_empty():
		return
	var tick := minf(dt, remaining)
	for i in range(units.size()):
		var u := units[i]
		if u.orders.is_empty(): continue
		u.elapsed += tick
		while u.elapsed >= STEP and not u.orders.is_empty():
			u.elapsed -= STEP
			var next: Vector2i = u.orders.pop_front()
			u.faces = roll(u.faces, next - u.cell)
			u.cell = next
			if next == RELAYS[i] and not energized[i]:
				if u.faces[0] == NEED:
					energized[i] = true
					feedback = "Relay %s locked. A second six won’t consume it." % ("A" if i == 0 else "B")
				else:
					feedback = "Relay %s rejected top %d. Try a different route." % ["A" if i == 0 else "B", u.faces[0]]
		if u.orders.is_empty(): u.elapsed = 0.0
	remaining -= tick
	if energized[0] and energized[1]:
		result = "SIGNAL RESTORED"
		feedback = "Both relays are locked. Press R to try another route."
	elif remaining <= 0.0:
		result = "SIGNAL LOST"
		feedback = "The window closed before both relays locked. Press R to retry."
	queue_redraw()

func word(pos: Vector2, value: String, size: int, tint: Color = PAPER) -> void:
	draw_string(font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, tint)

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1100, 690), INK)
	word(Vector2(55, 35), "FIELD LOG  /  RELAY OPERATIONS", 14, DIM)
	word(Vector2(53, 83), "SIX ON SIGNAL", 48)
	word(Vector2(55, 112), "A rolling-dice RTS. Lock both relays before the signal window closes.", 18, DIM)
	if units.is_empty(): return
	for lane: int in [0, 1]:
		var c: Color = DYE[lane]
		var begin := 0 if lane == 0 else 5
		for x in range(begin, begin + 4):
			for y in range(5):
				var tile := Vector2i(x, y)
				var pos := center(tile) - Vector2.ONE * CELL / 2
				draw_rect(Rect2(pos + Vector2(2,2), Vector2(74,74)), GRID if (x+y)%2==0 else CARD)
				if tile == RELAYS[lane]:
					var tint := LIME if energized[lane] else c
					draw_rect(Rect2(pos+Vector2(6,6),Vector2(66,66)),tint,false,2)
					word(pos+Vector2(10,19),"RELAY "+("A" if lane==0 else "B"),12,tint)
					word(pos+Vector2(15,57),"LOCK" if energized[lane] else "TOP 6",15,tint)
		var u := units[lane]
		var p := preview(lane)
		var path: Array = u.orders if not u.orders.is_empty() else u.draft
		var die := die_position(u)
		var last := die
		var course := RUBY if p.end == RELAYS[lane] and p.face != NEED and not energized[lane] else c
		for next: Vector2i in path:
			var at := center(next)
			draw_line(last, at, course, 3, true)
			draw_circle(at, 5, course, true, -1, true)
			last = at
		if not path.is_empty(): draw_arc(last, 24, 0, TAU, 30, course, 2, true)
		var shadow := Rect2(die-Vector2(16,16),Vector2(42,42))
		draw_rect(shadow,INK)
		var block := Rect2(die-Vector2(22,22),Vector2(44,44))
		draw_rect(block,c)
		if lane==selected:
			draw_rect(block.grow(4),PAPER,false,2)
		pips(die, u.faces[0])
		var y := 159 + lane * 125
		var card := Rect2(Vector2(810,y),Vector2(242,105))
		draw_rect(card,CARD)
		if selected == lane: draw_rect(card,c,false,2)
		word(card.position+Vector2(12,23), "DIE %s  /  [%d]" % ["A" if lane==0 else "B",lane+1],16,c)
		word(card.position+Vector2(12,51),route_line(lane),15,course)
		word(card.position+Vector2(12,80),"RELAY LOCKED" if energized[lane] else ("ROLLING" if not u.orders.is_empty() else ("ROUTE READY" if not path.is_empty() else "AWAITING ORDERS")),13,LIME if energized[lane] else DIM)
	word(Vector2(814,130),"SIGNAL WINDOW",14,DIM)
	word(Vector2(815,467),"%04.1f s" % remaining,42,RUBY if remaining<10 else PAPER)
	draw_rect(Rect2(816,483,230,7),GRID)
	draw_rect(Rect2(816,483,230 * remaining / LIMIT,7),LIME if remaining>=10 else RUBY)
	draw_line(Vector2(55,547),Vector2(1052,547),GRID,2)
	word(Vector2(55,585),result if not result.is_empty() else "FIELD ORDERS",25,LIME if result=="SIGNAL RESTORED" else (RUBY if result=="SIGNAL LOST" else PAPER))
	word(Vector2(55,615),feedback,18,DIM)
	word(Vector2(55,653),"1 / 2 select   ·   Left-click adjacent squares   ·   Enter / right-click roll   ·   Backspace undo   ·   Esc clear   ·   R restart",16,PAPER)

func pips(at: Vector2, face: int) -> void:
	if face % 2 == 1: draw_circle(at,3.3,INK,true,-1,true)
	if face >= 2:
		for d: Vector2 in [Vector2(-10,-10),Vector2(10,10)]: draw_circle(at+d,3.3,INK,true,-1,true)
	if face >= 4:
		for d: Vector2 in [Vector2(10,-10),Vector2(-10,10)]: draw_circle(at+d,3.3,INK,true,-1,true)
	if face == 6:
		for d: Vector2 in [Vector2(-10,0),Vector2(10,0)]: draw_circle(at+d,3.3,INK,true,-1,true)
