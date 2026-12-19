extends Node2D
## A tiny five-lane score attack. All game art is drawn with rectangles.
## The only dependency to copy into another game is addons/pipflare.

const Fx = preload("res://addons/pipflare/pipflare.gd")
const INK := Color("#0e0e19")
const LIME := Color("#cefb77")
const WHITE := Color("#f6f4ff")
const SUB := Color("#bbb9d9")
const DIM := Color("#777699")
const PINK := Color("#ff6694")
const MINT := Color("#6bffdd")
const PURPLE := Color("#8682ec")
const LEFT := 40.0
const PITCH := 176.0
const FIRST_Y := 168.0
const STRIPE := 412.0
const GATE := 492.0
const START_LIVES := 3
const ROUND := 40.0
const ENEMIES := [
	[
		"..3.........3..",
		"...3.......3...",
		"..22222222222..",
		".2333333333332.",
		"223444444444322",
		"223100000001322",
		"223004000400322",
		"223004000400322",
		".2111111111112.",
		"..22.22222.22..",
		".33...111...33.",
		".2...........2."
	],
	[
		"...2.......2...",
		"..332.....233..",
		".2232222222322.",
		".3233344433323.",
		"221111111111122",
		"220440000044022",
		"220044000440022",
		"122000000000221",
		".1233322233321.",
		".22.1111111.22.",
		"22...3...3...22",
		"1....2...2....1"
	],
	[
		".....33333.....",
		"...334444433...",
		"..33333333333..",
		".2222111112222.",
		".2221004001222.",
		"222104444401222",
		"122100444001221",
		"112210000012211",
		".1122222222211.",
		"...11.111.11...",
		"..22...1...22..",
		".22.........22."
	],
]
const MEDKIT := [
	".....33333.....",
	"....32...23....",
	"..22222222222..",
	".2333333333332.",
	".2344444444432.",
	".2300220220032.",
	".2302222222032.",
	".2302222222032.",
	".2300222220032.",
	".2300022200032.",
	".2300002000032.",
	".2311111111132.",
	".1222222222221.",
	"..11111111111.."
]
const TURRET := [
	"......444......",
	".....23332.....",
	".....23332.....",
	"...222333222...",
	"..23444444432..",
	".2322111112232.",
	".2200333330022.",
	".1100222220011."
]
const ALIEN_COLORS := [
	[Color("#221524"), Color("#96324c"), Color("#e05a36"), Color("#ff9f55"), Color("#ffefa3")],
	[Color("#251633"), Color("#713fbd"), Color("#9e61ff"), Color("#d79cff"), Color("#ffdaff")],
	[Color("#102044"), Color("#2154b6"), Color("#378eff"), Color("#6ddafa"), Color("#c2ffff")],
]
const MED_COLORS := [Color("#471639"), Color("#8b1f4d"), Color("#ff4678"), Color("#ff85a4"), Color("#fff3c8")]
const GUN_COLORS := [INK, Color("#324770"), Color("#6887ba"), Color("#9fc5ea"), WHITE]
const GLYPHS := {
	"P": [30,31,27,31,30,24,24], "U": [27,27,27,27,27,31,14],
	"L": [24,24,24,24,24,31,31], "S": [15,31,24,14,3,31,30],
	"E": [31,31,24,30,24,31,31], "R": [30,31,27,30,28,30,27],
	"A": [14,31,27,27,31,27,27], "Y": [27,27,27,14,4,4,4],
}

enum State { READY, RUNNING, PAUSED, LOST, CLEAR }
var state := State.READY
var rng := RandomNumberGenerator.new()
var score := 0
var best := 0
var hearts := START_LIVES
var remaining := ROUND
var elapsed := 0.0
var hover := -1
var targets: Array[Dictionary] = []
var flashes: Array[Dictionary] = []
var stars: Array[Vector2] = []
var audio_on := true
@onready var bursts: Node2D = $Bursts
@onready var overlay: Node2D = $HUD/Overlay

func _ready() -> void:
	rng.seed = 785
	for i in range(147):
		stars.append(Vector2(rng.randi_range(48, 912), rng.randi_range(138, 484)))
	overlay.draw.connect(_draw_overlay)
	_reset()

func _reset() -> void:
	for old in bursts.get_children():
		old.queue_free()
	targets.clear()
	flashes.clear()
	rng.seed = 10413
	score = 0
	remaining = ROUND
	elapsed = 0.0
	hearts = START_LIVES
	state = State.READY
	var initial_y := [266.0, 399.0, 218.0, 328.0, 253.0]
	var initial_type := [0, 1, 3, 0, 2]
	for i in range(5):
		targets.append({"kind": initial_type[i], "y": initial_y[i],
			"speed": 57.0 + float(i % 3) * 7.5, "cool": 0.0})
		flashes.append({"time": 0.0, "label": "", "color": LIME, "y": 0.0})
	queue_redraw()
	overlay.queue_redraw()

func _next_target(lane: int) -> void:
	var speed := 65.0 + (ROUND - remaining) * 3.35
	targets[lane] = {
		"kind": 3 if rng.randf() < 0.14 else rng.randi_range(0, 2),
		"y": FIRST_Y, "speed": speed * rng.randf_range(0.94, 1.33),
		"cool": rng.randf_range(0.43, 0.86),
	}

func _finish(final_state: State) -> void:
	state = final_state
	best = maxi(score, best)
	overlay.queue_redraw()

func _lane_x(lane: int) -> float:
	return LEFT + (float(lane) + 0.5) * PITCH

func _fire(lane: int) -> void:
	if lane < 0 or lane >= 5 or state == State.PAUSED:
		return
	if state in [State.CLEAR, State.LOST]:
		_reset()
	if state == State.READY:
		state = State.RUNNING
	var enemy := targets[lane]
	if enemy.cool > 0.0:
		return
	var point := Vector2(_lane_x(lane), roundf(enemy.y))
	var life: bool = enemy.kind == 3
	var precise := absf(point.y - STRIPE) <= 33.0
	var points := 40 if precise else 10
	var restored := life and hearts < 5
	if life:
		hearts = mini(5, hearts + 1)
	score += points
	var text := ("+1 HP  " if restored else "") + "+%d" % points
	flashes[lane] = {"time": 0.58, "label": text, "y": point.y,
		"color": PINK if life else (MINT if precise else LIME)}
	# One call per hit. Each effect owns its player and frees itself.
	Fx.spawn(bursts, point, Fx.HEART if life else Fx.NOVA, 2.0, -11.0 if audio_on else -80.0)
	_next_target(lane)
	queue_redraw()
	overlay.queue_redraw()

func _pause() -> void:
	if state == State.RUNNING:
		state = State.PAUSED
	elif state == State.PAUSED:
		state = State.RUNNING
	else:
		return
	bursts.process_mode = Node.PROCESS_MODE_DISABLED if state == State.PAUSED else Node.PROCESS_MODE_INHERIT
	queue_redraw()
	overlay.queue_redraw()

func _toggle_audio() -> void:
	audio_on = not audio_on
	for effect in bursts.get_children():
		for child in effect.get_children():
			if child is AudioStreamPlayer:
				child.volume_db = -11.0 if audio_on else -80.0
	overlay.queue_redraw()

func _process(delta: float) -> void:
	if state == State.PAUSED:
		return
	elapsed += delta
	for f in flashes:
		f.time = maxf(0.0, f.time - delta)
	if state == State.RUNNING:
		remaining = maxf(0.0, remaining - delta)
		if remaining == 0.0:
			_finish(State.CLEAR)
		for lane in range(5):
			if state != State.RUNNING:
				break
			var enemy := targets[lane]
			if enemy.cool > 0.0:
				enemy.cool -= delta
				continue
			enemy.y += enemy.speed * delta
			if enemy.y >= GATE - 15.0:
				if enemy.kind != 3:
					hearts -= 1
					flashes[lane] = {"time": 0.58, "y": GATE - 11.0, "label": "-1 HP", "color": PINK}
				_next_target(lane)
				if hearts <= 0:
					_finish(State.LOST)
	queue_redraw()
	overlay.queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hover = _lane(event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_5:
			_fire(event.keycode - KEY_1)
		elif event.keycode in [KEY_P, KEY_ESCAPE]:
			_pause()
		elif event.keycode == KEY_M:
			_toggle_audio()
		elif event.keycode == KEY_SPACE:
			if state in [State.PAUSED, State.RUNNING]:
				_pause()
			else:
				_fire(1)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_click(event.position)
	elif event is InputEventScreenTouch and event.pressed:
		_click(event.position)

func _lane(point: Vector2) -> int:
	if point.x < LEFT or point.x >= 920.0 or point.y < 124.0 or point.y > 551.0:
		return -1
	return int((point.x - LEFT) / PITCH)

func _click(point: Vector2) -> void:
	if Rect2(806, 553, 127, 78).has_point(point):
		_toggle_audio()
	elif Rect2(693, 553, 109, 78).has_point(point) or state == State.PAUSED:
		_pause()
	else:
		_fire(_lane(point))

func _rect(x: float, y: float, width: float, height: float, color: Color) -> void:
	draw_rect(Rect2(roundf(x), roundf(y), width, height), color)

func _sprite(data: Array, colors: Array, center: Vector2, pixel: int) -> void:
	var begin := center - Vector2(data[0].length(), data.size()) * float(pixel) / 2.0
	for y in range(data.size()):
		var row: String = data[y]
		for x in range(row.length()):
			if row[x] != ".":
				_rect(begin.x + pixel * x, begin.y + pixel * y, pixel, pixel, colors[int(row[x])])

func _draw() -> void:
	_rect(0, 0, 960, 640, INK)
	# Five lanes with a scoring band and a shield line.
	for i in range(5):
		var x := _lane_x(i)
		var lit := i == hover and state != State.PAUSED
		_rect(x - 87, 124, 174, 428, Color("#222340") if lit else Color("#18192f"))
		_rect(x - 87, 379, 174, 66, Color("#183745") if lit else Color("#162b3a"))
		_rect(x - 87, 124, 174, 3, LIME if lit else Color("#393756"))
		for edge in [379.0, 444.0]:
			_rect(x - 87, edge, 174, 1, Color("#285865"))
			_rect(x - 87, edge, 7, 2, MINT)
			_rect(x + 80, edge, 7, 2, MINT)
		for side in [-1, 1]:
			for k in range(3):
				_rect(x + side * (74 + k * 3) - 2, STRIPE - 1 - k * 3, 4, 4, Color("#3ab38f"))
				_rect(x + side * (74 + k * 3) - 2, STRIPE - 1 + k * 3, 4, 4, Color("#3ab38f"))
		_rect(x - 87, GATE, 174, 1, Color("#5f5274"))
		_rect(x - 87, GATE + 1, 174, 59, Color("#242340") if lit else Color("#1c1c34"))
	for j in range(stars.size()):
		var pos := stars[j]
		var speed := 3.0 + float(j % 3) * 3.0
		var at_y := 135.0 + fmod(pos.y + elapsed * speed, 345.0)
		_rect(pos.x, at_y, 2, 3 if j % 6 else 5, Color("#46476d") if j % 5 else Color("#716895"))
	for i in range(5):
		var x := _lane_x(i)
		var f := flashes[i]
		if f.time > 0.43:
			_rect(x - 6, f.y, 12, GATE - f.y, Color(f.color, 0.32))
			_rect(x - 2, f.y, 4, GATE - f.y, f.color)
		var enemy := targets[i]
		if enemy.cool <= 0.0:
			var y: float = enemy.y + (2.4 * sin(elapsed * 3.0 + i) if state == State.READY else 0.0)
			var point := Vector2(x, roundf(y))
			if enemy.kind == 3:
				_sprite(MEDKIT, MED_COLORS, point, 5)
			else:
				_sprite(ENEMIES[enemy.kind], ALIEN_COLORS[enemy.kind], point, 5)
		_sprite(TURRET, GUN_COLORS, Vector2(x, GATE + 1 + (4.0 if f.time > 0.43 else 0.0)), 4)

func _text(x: float, y: float, width: float, message: String, size: int, color: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	overlay.draw_string(ThemeDB.fallback_font, Vector2(x, y), message, align, width, size, color)

func _panel(x: float, y: float, w: float, h: float, c: Color) -> void:
	overlay.draw_rect(Rect2(x, y, w, h), c)

func _draw_overlay() -> void:
	# Lettering stays independent of any installed system fonts.
	var x := 40
	for ch in "PULSE RELAY":
		if ch == " ":
			x += 18
			continue
		for y in range(7):
			for col in range(5):
				if int(GLYPHS[ch][y]) & (1 << (4 - col)):
					_panel(x + 7 * col, 32 + 7 * y, 7, 10, Color("#456247"))
					_panel(x + 7 * col, 32 + 7 * y, 7, 7, Color("#e8ffb7") if y < 2 else LIME)
		x += 42
	_text(40, 108, 432, "PIPFLARE    /    ARCADE", 15, SUB)
	_text(505, 48, 122, "SCORE", 14, DIM)
	_text(505, 86, 134, "%05d" % score, 35, WHITE)
	_text(656, 48, 86, "TIME", 14, DIM)
	_text(656, 86, 86, "%02ds" % ceili(remaining), 35, PINK if remaining < 7 else WHITE)
	_text(777, 48, 143, "SHIELD", 14, DIM)
	for j in range(5):
		_panel(777 + 29 * j, 63, 24, 21, PINK if j < hearts else Color("#342036"))
		if j < hearts:
			_panel(777 + 29 * j, 63, 24, 5, Color("#ffc7ce"))
	_panel(40, 119, 880 * remaining / ROUND, 3, PURPLE)
	for lane in range(5):
		var center := _lane_x(lane)
		_text(center - 34, 541, 68, str(lane + 1), 22, LIME if lane == hover else WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		var f := flashes[lane]
		if f.time > 0:
			_text(center - 85, maxf(153.0, f.y - 39.0 - 30.0 * (0.58 - f.time)), 170, f.label, 22, f.color, HORIZONTAL_ALIGNMENT_CENTER)
	if state in [State.CLEAR, State.LOST, State.PAUSED]:
		_panel(40, 124, 880, 427, Color(0.03, 0.03, 0.08, 0.78))
		var title := "PAUSED" if state == State.PAUSED else ("RELAY CLEAR" if state == State.CLEAR else "SHIELD DOWN")
		_text(40, 308, 880, title, 43, LIME, HORIZONTAL_ALIGNMENT_CENTER)
		var subtitle := "Tap anywhere in a lane or press Space to resume"
		if state != State.PAUSED:
			subtitle = "Best   %05d      /      Press 1–5 or tap a lane to play again" % best
		_text(40, 359, 880, subtitle, 20, WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_text(40, 587, 638, "Tap a lane or press 1–5 to fire" + (" and start" if state == State.READY else ""), 22, WHITE)
	_text(40, 616, 643, "Shoot drones  +10     •     In the teal zone  +40     •     Pink crates restore shields", 16, SUB)
	var pause_label := "Resume" if state == State.PAUSED else "Pause"
	if state in [State.RUNNING, State.PAUSED]:
		_panel(693, 569, 108, 47, Color("#292941"))
		_text(693, 599, 108, pause_label, 17, WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_panel(810, 569, 110, 47, Color("#292941"))
	_text(810, 599, 110, "Sound on" if audio_on else "Muted", 17, LIME if audio_on else SUB, HORIZONTAL_ALIGNMENT_CENTER)
