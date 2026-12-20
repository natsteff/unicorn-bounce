extends Node2D

enum Mode { TITLE, PLAY, PAUSED, WON }

const WIDTH := 960.0
const HEIGHT := 540.0
const RADIUS := 41.0
const GRAVITY := 1650.0
const BOUNCE := 735.0
const SPRING := 970.0
const SPEED := 385.0
const REQUIRED_SPARKS := 4
const START := Rect2(365, 465, 230, 20)
const CHECKPOINT := Rect2(363, -415, 224, 20)
const BEACON := Rect2(358, -1190, 244, 20)
const COURSE := [
	[START, "stone"],
	[Rect2(570, 350, 178, 17), "stone"],
	[Rect2(365, 236, 152, 17), "crumble"],
	[Rect2(165, 118, 176, 17), "stone"],
	[Rect2(358, 10, 144, 17), "spring"],
	[Rect2(561, -167, 155, 17), "crumble"],
	[Rect2(708, -287, 150, 17), "stone"],
	[CHECKPOINT, "checkpoint"],
	[Rect2(190, -542, 155, 17), "crumble"],
	[Rect2(352, -662, 145, 17), "stone"],
	[Rect2(552, -778, 145, 17), "spring"],
	[Rect2(689, -954, 147, 17), "crumble"],
	[Rect2(520, -1070, 148, 17), "stone"],
	[BEACON, "beacon"],
]
const SPARKS := [
	Vector2(652, 280), Vector2(426, 168), Vector2(237, 54),
	Vector2(430, -75), Vector2(792, -363), Vector2(472, -495),
	Vector2(423, -735), Vector2(759, -1025), Vector2(590, -1151),
]

var mode: Mode = Mode.TITLE
var position_in_course := Vector2.ZERO
var velocity := Vector2.ZERO
var view_top := 0.0
var checkpoint_active := false
var fallen_platforms: Dictionary = {}
var collected: Dictionary = {}
var clock := 0.0
var squash := 0.0
var previous_confirm := false
var previous_pause := false
var scenery: Texture2D
var unicorn: Texture2D

func _ready() -> void:
	scenery = load_texture("res://lantern-village.png")
	unicorn = load_texture("res://unicorn-ball.png")
	reset_course()

func load_texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null

func reset_course() -> void:
	checkpoint_active = false
	collected.clear()
	respawn()

func respawn() -> void:
	var surface := CHECKPOINT if checkpoint_active else START
	position_in_course = Vector2(surface.get_center().x, surface.position.y - RADIUS)
	view_top = minf(0.0, surface.position.y - 465.0)
	velocity = Vector2(0, -BOUNCE)
	squash = 0.0
	fallen_platforms.clear()

func read_buttons() -> Vector2:
	var confirm := Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_ENTER)
	var pause := Input.is_physical_key_pressed(KEY_ESCAPE)
	for id in Input.get_connected_joypads():
		confirm = confirm or Input.is_joy_button_pressed(id, JOY_BUTTON_A)
		pause = pause or Input.is_joy_button_pressed(id, JOY_BUTTON_B)
	return Vector2(int(confirm), int(pause))

func steering() -> float:
	var left := Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A)
	var right := Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D)
	var result := float(int(right) - int(left))
	for id in Input.get_connected_joypads():
		var stick := Input.get_joy_axis(id, JOY_AXIS_LEFT_X)
		var pad := float(int(Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_RIGHT))
			- int(Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_LEFT)))
		var axis := pad if pad != 0.0 else stick
		if absf(axis) > maxf(0.18, absf(result)):
			result = axis
	return result

func _physics_process(delta: float) -> void:
	var buttons := read_buttons()
	var confirm := buttons.x > 0
	var pause := buttons.y > 0
	if confirm and not previous_confirm:
		if mode == Mode.TITLE or mode == Mode.WON:
			reset_course()
			mode = Mode.PLAY
		elif mode == Mode.PAUSED:
			mode = Mode.PLAY
	if pause and not previous_pause:
		if mode == Mode.PLAY:
			mode = Mode.PAUSED
		elif mode == Mode.PAUSED:
			mode = Mode.PLAY
	previous_confirm = confirm
	previous_pause = pause
	if mode == Mode.PLAY:
		advance(delta)
	queue_redraw()

func advance(delta: float) -> void:
	clock += delta
	squash = move_toward(squash, 0.0, delta * 4.2)
	velocity.x = move_toward(velocity.x, steering() * SPEED, 2400.0 * delta)
	velocity.y += GRAVITY * delta
	var start := position_in_course
	var next := start + velocity * delta
	next.x = clampf(next.x, RADIUS, WIDTH - RADIUS)
	if velocity.y > 0:
		var hit := landing(start, next)
		if hit >= 0:
			var surface: Rect2 = COURSE[hit][0]
			var kind: String = COURSE[hit][1]
			next.y = surface.position.y - RADIUS
			velocity.y = -SPRING if kind == "spring" else -BOUNCE
			squash = 0.25
			if kind == "crumble":
				fallen_platforms[hit] = clock
			if kind == "checkpoint":
				checkpoint_active = true
			if kind == "beacon" and collected.size() >= REQUIRED_SPARKS:
				mode = Mode.WON
	position_in_course = next
	for index in range(SPARKS.size()):
		if not collected.has(index) and next.distance_to(SPARKS[index]) < RADIUS + 12:
			collected[index] = true
	var camera_target := minf(view_top, next.y - 225.0)
	view_top = lerpf(view_top, camera_target, minf(1.0, delta * 8.0))
	if next.y > view_top + HEIGHT + RADIUS:
		respawn()

func landing(start: Vector2, finish: Vector2) -> int:
	# Search for the first top crossed this tick, including horizontal movement.
	var closest := 2.0
	var hit := -1
	for index in range(COURSE.size()):
		if fallen_platforms.has(index):
			continue
		var surface: Rect2 = COURSE[index][0]
		var top := surface.position.y - RADIUS
		if start.y > top or finish.y < top:
			continue
		var time := (top - start.y) / (finish.y - start.y)
		var x := lerpf(start.x, finish.x, time)
		if time < closest and x + RADIUS * 0.68 > surface.position.x and x - RADIUS * 0.68 < surface.end.x:
			closest = time
			hit = index
	return hit

func _draw() -> void:
	var height := clampf(-view_top / 1400.0, 0.0, 1.0)
	var background := Rect2(0, height * 60.0 - 60.0, WIDTH, HEIGHT + 60.0)
	draw_rect(Rect2(0, 0, WIDTH, HEIGHT), Color("#162841"))
	if scenery:
		draw_texture_rect(scenery, background, false)
	draw_rect(Rect2(0, 0, WIDTH, HEIGHT), Color(0.05, 0.08, 0.18, 0.14 + height * 0.22))
	for index in range(COURSE.size()):
		draw_platform(index)
	for index in range(SPARKS.size()):
		if not collected.has(index):
			var at: Vector2 = SPARKS[index] - Vector2(0, view_top)
			draw_circle(at, 15 + sin(clock * 5 + index) * 3, Color(1.0, 0.6, 0.14, 0.25))
			draw_circle(at, 7, Color("#ffdd8b"))
	var player := position_in_course - Vector2(0, view_top)
	var dimensions := Vector2(2 * RADIUS * (1.0 + squash * 0.6), 2 * RADIUS * (1.0 - squash))
	if unicorn:
		draw_texture_rect(unicorn, Rect2(player - dimensions / 2, dimensions), false)
	else:
		draw_circle(player, RADIUS, Color("#435c7d"))
		draw_arc(player, RADIUS - 1, 0, TAU, 40, Color("#c5e9ff"), 3, true)
		draw_string(ThemeDB.fallback_font, player + Vector2(-19, 8), "◆", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("#fff1d2"))
	draw_hud()

func draw_platform(index: int) -> void:
	var surface: Rect2 = COURSE[index][0]
	var kind: String = COURSE[index][1]
	surface.position.y -= view_top
	if surface.end.y < 0 or surface.position.y > HEIGHT:
		return
	if fallen_platforms.has(index):
		var age: float = clock - fallen_platforms[index]
		if age < 0.45:
			for piece in range(7):
				var crumb := surface.position + Vector2(piece * surface.size.x / 7, 190 * age * age + piece * 2)
				draw_rect(Rect2(crumb, Vector2(13, 9)), Color(0.91, 0.57, 0.35, 1.0 - age / 0.45))
		return
	var colors := {"stone": Color("#ffcd84"), "crumble": Color("#ed9063"),
		"spring": Color("#86eee4"), "checkpoint": Color("#fbd483"), "beacon": Color("#fff3b2")}
	var edge: Color = colors[kind]
	draw_rect(surface.grow(2), Color("#111d2d"))
	draw_rect(surface, Color("#394657"))
	draw_rect(Rect2(surface.position, Vector2(surface.size.x, 4)), edge)
	if kind == "crumble":
		for offset in [27, 69, 112]:
			draw_polyline(PackedVector2Array([surface.position + Vector2(offset, 4),
				surface.position + Vector2(offset + 8, 10), surface.position + Vector2(offset + 4, 17)]), edge, 2, true)
	elif kind == "spring":
		var center := surface.get_center()
		draw_polyline(PackedVector2Array([center + Vector2(-19, 4), center + Vector2(-10, -4),
			center + Vector2(0, 4), center + Vector2(10, -4), center + Vector2(19, 4)]), edge, 3, true)
	elif kind == "checkpoint" or kind == "beacon":
		var lit := checkpoint_active if kind == "checkpoint" else mode == Mode.WON
		for x in [surface.position.x + 8, surface.end.x - 8]:
			var at := Vector2(x, surface.position.y - 12)
			draw_circle(at, 12, Color(1, 0.66, 0.22, 0.28) if lit else Color("#222b3a"))
			draw_circle(at, 5, edge if lit else Color("#85828d"))

func draw_hud() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(18, 17, 280, 76), Color(0.06, 0.10, 0.17, 0.91))
	draw_string(font, Vector2(30, 42), "Lantern Village  •  %d / %d sparks" % [mini(collected.size(), REQUIRED_SPARKS), REQUIRED_SPARKS], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#ffe8b7"))
	var objective := "Carry four sparks to the beacon"
	if checkpoint_active:
		objective = "Checkpoint lit  •  Reach the beacon"
	draw_string(font, Vector2(30, 69), objective, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#d5e6ff"))
	if mode == Mode.PLAY:
		return
	draw_rect(Rect2(0, 0, WIDTH, HEIGHT), Color(0.025, 0.05, 0.1, 0.71))
	draw_rect(Rect2(162, 174, 636, 192), Color("#13233a"))
	draw_rect(Rect2(162, 174, 636, 3), Color("#ffc878"))
	var title := "Unicorn Bounce"
	var subtitle := "The Last Lantern  •  Carry four sparks to the beacon."
	var action := "A / Enter to start    •    Stick / arrow keys to steer"
	if mode == Mode.PAUSED:
		title = "Paused"
		subtitle = "The beacon can wait."
		action = "A / Enter to resume"
	elif mode == Mode.WON:
		title = "The beacon is lit"
		subtitle = "The village has its light again."
		action = "A / Enter to play again"
	draw_string(font, Vector2(172, 241), title, HORIZONTAL_ALIGNMENT_CENTER, 616, 43, Color("#ffe4af"))
	draw_string(font, Vector2(172, 281), subtitle, HORIZONTAL_ALIGNMENT_CENTER, 616, 21, Color("#dcecff"))
	draw_string(font, Vector2(172, 328), action, HORIZONTAL_ALIGNMENT_CENTER, 616, 18, Color("#ffc878"))
