extends Node2D

enum Mode { TITLE, INTRO, PLAY, PAUSED, WON }

const WIDTH := 960.0
const HEIGHT := 540.0
const RADIUS := 41.0
const GRAVITY := 1650.0
const BOUNCE := 735.0
const SPRING := 970.0
const SPEED := 385.0
const REQUIRED_SPARKS := 4
const Course := preload("res://course.gd")
const WebMotion := preload("res://web-motion.gd")
const SPARK_RADIUS := 31.0
const PLATFORM_HEIGHTS := [61.0, 45.0, 43.0, 65.0, 46.0, 58.0]
const PLATFORM_REGIONS := [
	Rect2(18, 138, 476, 333), Rect2(519, 170, 498, 175),
	Rect2(1034, 210, 490, 140), Rect2(15, 671, 481, 249),
	Rect2(530, 624, 472, 303), Rect2(1035, 619, 484, 260),
]
const BUILDING_REGIONS := [Rect2(78, 0, 446, 1024), Rect2(871, 0, 591, 1024)]

var course := Course.new()
var mode: Mode = Mode.TITLE
var position_in_course := Vector2.ZERO
var velocity := Vector2.ZERO
var view_top := 0.0
var checkpoint_index := 0
var fallen_platforms: Dictionary = {}
var collected: Dictionary = {}
var clock := 0.0
var intro_time := 0.0
var squash := 0.0
var previous_confirm := false
var previous_pause := false
var scenery: Texture2D
var sky: Texture2D
var unicorn: Texture2D
var spark: Texture2D
var platform_art: Array[Texture2D] = []
var buildings: Array[Texture2D] = []
var motion := WebMotion.new()
var touch_seen := false
var tilt_selected := false
var tilt_touch := -1
var stick_touch := -1
var stick_axis := 0.0

func _ready() -> void:
	scenery = load_texture("res://lantern-village.png")
	sky = load_texture("res://above-the-clouds.png")
	unicorn = load_texture("res://unicorn-ball.png")
	spark = load_texture("res://lantern-spark.png")
	platform_art = split_atlas(load_texture("res://platforms.png"), PLATFORM_REGIONS)
	buildings = split_atlas(load_texture("res://village-buildings.png"), BUILDING_REGIONS)
	reset_course()
	get_viewport().size_changed.connect(reframe)

func load_texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null

func split_atlas(texture: Texture2D, regions: Array) -> Array[Texture2D]:
	var pieces: Array[Texture2D] = []
	if not texture:
		return pieces
	var scale_factor := texture.get_size() / Vector2(1536, 1024)
	for region: Rect2 in regions:
		var piece := AtlasTexture.new()
		piece.atlas = texture
		piece.region = Rect2(region.position * scale_factor, region.size * scale_factor)
		piece.filter_clip = true
		pieces.append(piece)
	return pieces

func reset_course() -> void:
	checkpoint_index = 0
	collected.clear()
	respawn()

func respawn() -> void:
	var surface := course.platforms[checkpoint_index].surface
	position_in_course = Vector2(surface.get_center().x, surface.position.y - RADIUS)
	reframe()
	velocity = Vector2(0, -BOUNCE)
	squash = 0.0
	fallen_platforms.clear()

func visible_height() -> float:
	return maxf(HEIGHT, get_viewport_rect().size.y)

func reframe() -> void:
	var bottom_margin := 210.0 if visible_height() > HEIGHT + 90.0 else 75.0
	view_top = minf(0.0, position_in_course.y + RADIUS - (visible_height() - bottom_margin))

func touch_layout() -> bool:
	return touch_seen or visible_height() > HEIGHT + 90.0 or DisplayServer.is_touchscreen_available()

func stick_center() -> Vector2:
	return Vector2(WIDTH / 2.0, visible_height() - 112.0)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		touch_seen = true
		if not event.pressed:
			if event.index == tilt_touch:
				tilt_touch = -1
				if tilt_selected:
					motion.disable()
				else:
					motion.enable()
				tilt_selected = not tilt_selected
			if event.index == stick_touch:
				stick_touch = -1
				stick_axis = 0.0
			return
		if OS.has_feature("web") and Rect2(606, 16, 174, 61).has_point(event.position):
			tilt_touch = event.index
		elif mode == Mode.PLAY and Rect2(798, 16, 144, 61).has_point(event.position):
			mode = Mode.PAUSED
			stick_touch = -1
			stick_axis = 0.0
		elif mode != Mode.PLAY:
			confirm_action()
		elif event.position.distance_to(stick_center()) < 142.0 and stick_touch == -1:
			stick_touch = event.index
			stick_axis = clampf((event.position.x - stick_center().x) / 76.0, -1.0, 1.0)
	elif event is InputEventScreenDrag and event.index == stick_touch:
		stick_axis = clampf((event.position.x - stick_center().x) / 76.0, -1.0, 1.0)

func confirm_action() -> void:
	if mode == Mode.TITLE or mode == Mode.WON:
		reset_course()
		intro_time = 0.0
		mode = Mode.INTRO
	elif mode == Mode.INTRO or mode == Mode.PAUSED:
		mode = Mode.PLAY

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
	if absf(stick_axis) > absf(result):
		result = stick_axis
	if tilt_selected and is_zero_approx(result) and motion.status() == 2:
		result = motion.axis()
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
		confirm_action()
	if pause and not previous_pause:
		if mode == Mode.PLAY:
			mode = Mode.PAUSED
		elif mode == Mode.PAUSED:
			mode = Mode.PLAY
	previous_confirm = confirm
	previous_pause = pause
	if mode == Mode.PLAY:
		advance(delta)
	elif mode == Mode.INTRO:
		intro_time += delta
		if intro_time >= 2.8:
			mode = Mode.PLAY
	queue_redraw()

func advance(delta: float) -> void:
	clock += delta
	squash = move_toward(squash, 0.0, delta * 4.2)
	velocity.x = move_toward(velocity.x, steering() * SPEED, 2400.0 * delta)
	velocity.y += GRAVITY * delta
	var start := position_in_course
	var next := start + velocity * delta
	next.x = clampf(next.x, RADIUS, WIDTH - RADIUS)
	if collected.size() < REQUIRED_SPARKS:
		for index in range(course.sparks.size()):
			if not collected.has(index) and next.distance_to(course.sparks[index]) < SPARK_RADIUS:
				collected[index] = true
				break
	if velocity.y > 0:
		var hit := landing(start, next)
		if hit >= 0:
			var surface := course.platforms[hit].surface
			var kind := course.platforms[hit].kind
			next.y = surface.position.y - RADIUS
			velocity.y = -SPRING if kind == "spring" else -BOUNCE
			squash = 0.25
			if kind == "crumble":
				fallen_platforms[hit] = clock
			if kind == "checkpoint":
				checkpoint_index = maxi(checkpoint_index, hit)
			if kind == "beacon" and collected.size() >= REQUIRED_SPARKS:
				mode = Mode.WON
	position_in_course = next
	var camera_target := minf(view_top, next.y - maxf(225.0, visible_height() - HEIGHT + 225.0))
	view_top = lerpf(view_top, camera_target, minf(1.0, delta * 8.0))
	if next.y > view_top + visible_height() + RADIUS:
		respawn()

func landing(start: Vector2, finish: Vector2) -> int:
	# Search for the first top crossed this tick, including horizontal movement.
	var closest := 2.0
	var hit := -1
	for index in range(course.platforms.size()):
		if fallen_platforms.has(index):
			continue
		var surface := course.platforms[index].surface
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
	var height := clampf(-view_top / -Course.BEACON_Y, 0.0, 1.0)
	var sky_mix := smoothstep(400.0, -Course.ROOF_Y + 700.0, -view_top)
	var screen := Rect2(0, 0, WIDTH, visible_height())
	draw_rect(screen, Color("#162841"))
	if scenery:
		draw_backdrop(scenery, height, 1.0)
	if sky and sky_mix > 0.0:
		draw_backdrop(sky, height, sky_mix)
	draw_rect(screen, Color(0.05, 0.08, 0.18, 0.10))
	draw_buildings()
	for index in range(course.platforms.size()):
		draw_platform(index)
	if collected.size() < REQUIRED_SPARKS:
		for index in range(course.sparks.size()):
			if not collected.has(index):
				var at := course.sparks[index] - Vector2(0, view_top)
				if at.y > -32 and at.y < screen.size.y + 32:
					at.y += sin(clock * 3.5 + index) * 3.0
					draw_spark(at, 43.0 + sin(clock * 6.0 + index) * 4.0)
	var player := position_in_course - Vector2(0, view_top)
	var dimensions := Vector2(2 * RADIUS * (1.0 + squash * 0.6), 2 * RADIUS * (1.0 - squash))
	if mode == Mode.INTRO:
		var progress := smoothstep(0.12, 2.35, intro_time)
		dimensions *= lerpf(2.1, 1.0, progress)
		player.y = Course.START.position.y - dimensions.y / 2.0
	if collected.size() == REQUIRED_SPARKS:
		draw_charge(player)
	if unicorn:
		draw_texture_rect(unicorn, Rect2(player - dimensions / 2, dimensions), false)
	else:
		draw_circle(player, RADIUS, Color("#435c7d"))
		draw_arc(player, RADIUS - 1, 0, TAU, 40, Color("#c5e9ff"), 3, true)
		draw_string(ThemeDB.fallback_font, player + Vector2(-19, 8), "◆", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("#fff1d2"))
	if collected.size() == REQUIRED_SPARKS:
		draw_circle(player, RADIUS - 4.0, Color(1.0, 0.67, 0.25, 0.19 + sin(clock * 4.0) * 0.04))
		draw_arc(player, RADIUS - 3.0, 0, TAU, 48, Color(1.0, 0.79, 0.33, 0.75), 2.0, true)
	for index in range(collected.size()):
		var angle := clock * 1.7 + TAU * index / REQUIRED_SPARKS
		var orbit := player + Vector2(cos(angle) * dimensions.x * 0.35, sin(angle) * dimensions.y * 0.32)
		draw_spark(orbit, 22.0)
	draw_hud()
	if touch_layout():
		draw_touch_controls()

func draw_backdrop(texture: Texture2D, height: float, opacity: float) -> void:
	var natural := texture.get_size()
	var scale_factor := maxf(WIDTH / natural.x, (visible_height() + 60.0) / natural.y)
	var dimensions := natural * scale_factor
	var offset := Vector2((WIDTH - dimensions.x) * 0.5, height * 60.0 - 60.0)
	draw_texture_rect(texture, Rect2(offset, dimensions), false, Color(1, 1, 1, opacity))

func draw_buildings() -> void:
	if buildings.size() != 2:
		return
	const TIER := 590.0
	for tier in range(5):
		var bottom := Course.START.position.y + 40.0 - TIER * tier
		var y := bottom - TIER - view_top
		if y > visible_height() or y + TIER < 0.0:
			continue
		var building_width := 349.0 - tier * 21.0
		var left := Rect2(-15 - tier * 9, y, building_width, TIER)
		var right := Rect2(WIDTH - building_width + 9 + tier * 7, y + (36 if tier > 0 else 0), building_width, TIER)
		draw_texture_rect(buildings[0], left, false)
		draw_texture_rect(buildings[1], right, false)

func draw_spark(at: Vector2, size: float) -> void:
	if spark:
		var span := Vector2.ONE * size
		draw_texture_rect(spark, Rect2(at - span / 2, span), false)
	else:
		draw_circle(at, size * 0.15, Color("#ffdb86"))

func draw_charge(at: Vector2) -> void:
	for index in range(7, 0, -1):
		var radius := RADIUS + index * 5.0 + sin(clock * 4.0) * 4.0
		draw_circle(at, radius, Color(1.0, 0.53, 0.10, 0.042))
	for index in range(9):
		var angle := TAU * index / 9.0 + clock * 0.34
		var edge := Vector2.from_angle(angle)
		draw_line(at + edge * (RADIUS + 3), at + edge * (RADIUS + 13 + sin(clock * 5 + index) * 5),
			Color(1.0, 0.77, 0.35, 0.55), 2.0, true)

func draw_platform(index: int) -> void:
	var platform := course.platforms[index]
	var surface := platform.surface
	var kind := platform.kind
	surface.position.y -= view_top
	if surface.position.y < -90.0 or surface.position.y > visible_height() + 25.0:
		return
	if fallen_platforms.has(index):
		var age: float = clock - fallen_platforms[index]
		if age < 0.45:
			for piece in range(7):
				var crumb := surface.position + Vector2(piece * surface.size.x / 7, 190 * age * age + piece * 2)
				if not platform_art.is_empty():
					draw_texture_rect(platform_art[2], Rect2(crumb, Vector2(22, 12)), false, Color(1, 1, 1, 1.0 - age / 0.45))
		return
	if platform_art.is_empty():
		draw_rect(surface, Color("#ffcd84"))
		return
	if index == 0:
		for tile in range(5):
			var tile_width := surface.size.x / 5.0
			draw_texture_rect(platform_art[1], Rect2(surface.position + Vector2(tile * tile_width, 0),
				Vector2(tile_width + 1.0, 57)), false)
		return
	var art_height: float = PLATFORM_HEIGHTS[platform.art]
	var art_top := surface.position.y
	if platform.art == 5:
		art_top -= art_height * 0.45  # lantern posts stand above the deck
	var width := surface.size.x
	if platform.art == 4:
		width *= 1.26  # the base is wider than the spring's landing surface
	var x := surface.get_center().x - width / 2.0
	if platform.facing:
		x += width
		width = -width
	draw_texture_rect(platform_art[platform.art], Rect2(x, art_top, width, art_height), false)

func draw_hud() -> void:
	var font := ThemeDB.fallback_font
	if mode == Mode.INTRO:
		draw_rect(Rect2(230, 56, 500, 108), Color(0.06, 0.10, 0.17, 0.90))
		draw_string(font, Vector2(230, 94), "The village beacon has gone dark.", HORIZONTAL_ALIGNMENT_CENTER, 500, 23, Color("#ffe8b7"))
		draw_string(font, Vector2(230, 124), "Take the lantern ball. Carry four sparks to the summit.", HORIZONTAL_ALIGNMENT_CENTER, 500, 16, Color("#d5e6ff"))
		var skip := "Tap to skip" if touch_layout() else "A / Enter to skip"
		draw_string(font, Vector2(230, 150), skip, HORIZONTAL_ALIGNMENT_CENTER, 500, 14, Color("#ffc878"))
		return
	var altitude := Course.START.position.y - RADIUS - position_in_course.y
	var section := "Lantern Village"
	if altitude >= Course.SKY_ROW * Course.ROW_HEIGHT:
		section = "Above the Clouds"
	elif altitude >= Course.ROOFTOP_ROW * Course.ROW_HEIGHT:
		section = "Lantern Rooftops"
	draw_rect(Rect2(18, 17, 305, 76), Color(0.06, 0.10, 0.17, 0.91))
	draw_string(font, Vector2(30, 42), "%s  •  %d / %d sparks" % [section, collected.size(), REQUIRED_SPARKS], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#ffe8b7"))
	var objective := "Carry four sparks to the beacon"
	if collected.size() == REQUIRED_SPARKS:
		objective = "Fully charged  •  Reach the beacon"
	elif checkpoint_index > 0:
		objective = "Checkpoint lit  •  Find more sparks"
	draw_string(font, Vector2(30, 69), objective, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#d5e6ff"))
	if mode == Mode.PLAY:
		return
	draw_rect(Rect2(0, 0, WIDTH, visible_height()), Color(0.025, 0.05, 0.1, 0.71))
	var panel_top := visible_height() * 0.5 - 96.0
	draw_rect(Rect2(162, panel_top, 636, 192), Color("#13233a"))
	draw_rect(Rect2(162, panel_top, 636, 3), Color("#ffc878"))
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
	if touch_layout():
		action = "Tap to start" if mode == Mode.TITLE else ("Tap to resume" if mode == Mode.PAUSED else "Tap to play again")
	draw_string(font, Vector2(172, panel_top + 67), title, HORIZONTAL_ALIGNMENT_CENTER, 616, 43, Color("#ffe4af"))
	draw_string(font, Vector2(172, panel_top + 107), subtitle, HORIZONTAL_ALIGNMENT_CENTER, 616, 21, Color("#dcecff"))
	draw_string(font, Vector2(172, panel_top + 154), action, HORIZONTAL_ALIGNMENT_CENTER, 616, 18, Color("#ffc878"))

func draw_touch_controls() -> void:
	var font := ThemeDB.fallback_font
	var state := motion.status() if tilt_selected else 0
	if OS.has_feature("web"):
		draw_rect(Rect2(606, 16, 174, 61), Color("#13233a"))
		var label := "Use tilt" if not tilt_selected else "Use stick"
		draw_string(font, Vector2(606, 55), label, HORIZONTAL_ALIGNMENT_CENTER, 174, 24, Color("#ffe8b7"))
		if tilt_selected and state != 2:
			var hint := "Tilt unavailable" if state < 0 else "Hold phone steady"
			draw_string(font, Vector2(566, 99), hint, HORIZONTAL_ALIGNMENT_CENTER, 254, 18, Color("#ffe8b7"))
	if mode != Mode.PLAY:
		return
	draw_rect(Rect2(798, 16, 144, 61), Color("#13233a"))
	draw_string(font, Vector2(798, 55), "Pause", HORIZONTAL_ALIGNMENT_CENTER, 144, 24, Color("#ffe8b7"))
	if state != 2:
		var center := stick_center()
		draw_circle(center, 78, Color(0.04, 0.07, 0.13, 0.66))
		draw_arc(center, 78, 0, TAU, 48, Color(0.78, 0.88, 1.0, 0.56), 3, true)
		draw_circle(center + Vector2(stick_axis * 54, 0), 29, Color(0.80, 0.89, 1.0, 0.82), true, -1.0, true)
