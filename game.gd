extends Node2D

enum Mode { TITLE, INTRO, PLAY, PAUSED, SETTINGS, FINALE, WON }

const WIDTH := 960.0
const HEIGHT := 540.0
const PLAY_ZOOM := 1.33
const CAMERA_SCROLL_TIME := 0.44
const CAMERA_HORIZONTAL_DEAD_ZONE := 96.0
const RADIUS := 24.0
const GRAVITY := 1650.0
const BOUNCE := 785.0
const SPRING := 1500.0
const LIFT_BOUNCE := 1120.0
const SPEED := 475.0
const REQUIRED_SPARKS := 4
const Course := preload("res://course.gd")
const WebMotion := preload("res://web-motion.gd")
const GameAudio := preload("res://game-audio.gd")
const SPARK_RADIUS := 20.0
const SPARK_BURN := 12.0
const SPARK_REKINDLE := 4.0
const PLATFORM_HEIGHTS := [61.0, 45.0, 43.0, 65.0, 46.0, 58.0]
const PLATFORM_REGIONS := [
	Rect2(18, 138, 476, 333), Rect2(519, 170, 498, 175),
	Rect2(1034, 210, 490, 140), Rect2(15, 671, 481, 249),
	Rect2(530, 624, 472, 303), Rect2(1035, 619, 484, 260),
]
const BUILDING_REGIONS := [
	Rect2(341, 130, 183, 182), Rect2(341, 312, 183, 172),
	Rect2(341, 484, 183, 246), Rect2(341, 730, 183, 294),
	Rect2(871, 94, 192, 218), Rect2(871, 312, 192, 166),
	Rect2(871, 478, 192, 245), Rect2(871, 723, 192, 301),
]
const MOBILE_SETTINGS := Rect2(866, 16, 76, 72)
const MOBILE_PAUSE := Rect2(704, 16, 146, 72)
const STICK_BUTTON := Rect2(212, 8, 168, 60)
const ARROWS_BUTTON := Rect2(396, 8, 168, 60)
const TILT_BUTTON := Rect2(580, 8, 168, 60)
const TOUCH_SETTINGS_FILE := "user://steering.cfg"
const SETTINGS_HELP := Rect2(252, 91, 216, 60)
const SETTINGS_CLOSE := Rect2(492, 91, 216, 60)
const HELP_BACK := Rect2(372, 157, 216, 60)

var course := Course.new()
var mode: Mode = Mode.TITLE
var position_in_course := Vector2.ZERO
var velocity := Vector2.ZERO
var view_top := 0.0
var camera_anchor := Vector2.ZERO
var camera_row := 0
var launch_view_height := 0.0
var camera_frame := Vector3(480.0, 0.0, PLAY_ZOOM)
var camera_scroll_from := camera_frame
var camera_scroll_elapsed := CAMERA_SCROLL_TIME
var checkpoint_index := 0
var fallen_platforms: Dictionary = {}
var collected: Dictionary = {}
var checkpoint_sparks: Dictionary = {}
var rekindle_at: Dictionary = {}
var extinguished_until := 0.0
var retry_until := 0.0
var lost_sparks := 0
var clock := 0.0
var intro_time := 0.0
var finale_time := 0.0
var game_audio := GameAudio.new()
var heard_fall := false
var near_lift := false
var previous_tilt_state := 0
var squash := 0.0
var previous_confirm := false
var previous_pause := false
var previous_restart := false
var previous_settings := false
var help_open := false
var update_safe := true
var keeping_screen_awake := false
var scenery: Texture2D
var ground_art: Texture2D
var sky: Texture2D
var beacon_brazier: Texture2D
var aurora_village: Texture2D
var unicorn: Texture2D
var spark: Texture2D
var story_art: Array[Texture2D] = []
var platform_art: Array[Texture2D] = []
var buildings: Array[Texture2D] = []
var motion := WebMotion.new()
var mobile := false
var settings_from: Mode = Mode.TITLE
var tilt_selected := false
var stick_touch := -1
var stick_axis := 0.0
var use_touch_arrows := false
var arrow_touches: Dictionary = {}

func _ready() -> void:
	add_child(game_audio)
	var settings := ConfigFile.new()
	if settings.load(TOUCH_SETTINGS_FILE) == OK:
		use_touch_arrows = settings.get_value("touch", "arrows", false) == true
	scenery = load_texture("res://lantern-village.png")
	ground_art = load_texture("res://lantern-dirt.png")
	sky = load_texture("res://above-the-clouds.png")
	beacon_brazier = load_texture("res://beacon-brazier.png")
	aurora_village = load_texture("res://aurora-village.png")
	unicorn = load_texture("res://unicorn-ball.png")
	spark = load_texture("res://lantern-spark.png")
	story_art = split_story_art(load_texture("res://wizard-and-unicorn.png"))
	platform_art = split_atlas(load_texture("res://platforms.png"), PLATFORM_REGIONS)
	buildings = split_atlas(load_texture("res://village-buildings.png"), BUILDING_REGIONS)
	mobile = OS.has_feature("android") or OS.has_feature("ios")
	if OS.has_feature("web"):
		mobile = bool(JavaScriptBridge.eval(
			"Boolean(navigator.userAgentData?.mobile || /Android|iPhone|iPad|iPod/i.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1))", true))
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

func split_story_art(texture: Texture2D) -> Array[Texture2D]:
	if not texture:
		return []
	var size := texture.get_size()
	var regions := [Rect2(0, 0, 768, 1024), Rect2(768, 0, 768, 1024)]
	return split_atlas(texture, regions) if size.x > size.y else []

func reset_course() -> void:
	clear_touch_steering()
	checkpoint_index = 0
	collected.clear()
	checkpoint_sparks.clear()
	rekindle_at.clear()
	extinguished_until = 0.0
	retry_until = 0.0
	respawn()

func respawn() -> void:
	heard_fall = false
	near_lift = false
	var platform := course.platforms[checkpoint_index]
	var surface := platform.surface
	position_in_course = Vector2(surface.get_center().x, surface.position.y - RADIUS)
	frame_landing(position_in_course, platform.row)
	velocity = Vector2(0, -BOUNCE)
	squash = 0.0
	fallen_platforms.clear()

func visible_height() -> float:
	return maxf(HEIGHT, get_viewport_rect().size.y)

func world_zoom() -> float:
	return camera_frame.z

func landing_zoom() -> float:
	if mode == Mode.INTRO:
		return 1.0
	if launch_view_height > 0.0:
		return minf(PLAY_ZOOM, visible_height() / launch_view_height)
	return PLAY_ZOOM

func world_height() -> float:
	return visible_height() / world_zoom()

func camera_target(player_y: float, zoom: float) -> float:
	var frame_height := visible_height() / zoom
	var checkpoint_floor := course.platforms[checkpoint_index].surface.position.y
	var lowest_view := minf(0.0, checkpoint_floor - frame_height + 75.0)
	return minf(lowest_view, player_y - maxf(140.0, frame_height - 130.0))

func reframe() -> void:
	camera_scroll_elapsed = CAMERA_SCROLL_TIME
	update_camera(0.0)
	if mode == Mode.SETTINGS and not help_open and mobile:
		show_tilt_button()

func frame_landing(at: Vector2, row: int, launch_height := 0.0, scroll := false) -> void:
	camera_anchor = at
	camera_row = row
	launch_view_height = launch_height
	if scroll:
		camera_anchor.x = clampf(camera_frame.x, at.x - CAMERA_HORIZONTAL_DEAD_ZONE, at.x + CAMERA_HORIZONTAL_DEAD_ZONE)
		camera_scroll_from = camera_frame
		camera_scroll_elapsed = 0.0
	else:
		reframe()

func update_camera(delta: float) -> void:
	var zoom := landing_zoom()
	var target := Vector3(camera_anchor.x, camera_target(camera_anchor.y, zoom), zoom)
	camera_scroll_elapsed = minf(CAMERA_SCROLL_TIME, camera_scroll_elapsed + delta)
	var progress := camera_scroll_elapsed / CAMERA_SCROLL_TIME
	var eased := progress * progress * progress * (progress * (progress * 6.0 - 15.0) + 10.0)
	camera_frame = camera_scroll_from.lerp(target, eased)
	view_top = camera_frame.y

func touch_layout() -> bool:
	return mobile

func stick_center() -> Vector2:
	return Vector2(126.0, visible_height() - 112.0)

func arrow_rect(direction: int) -> Rect2:
	var x := 36.0 if direction < 0 else WIDTH - 190.0
	return Rect2(x, visible_height() - 174.0, 154.0, 128.0)

func arrow_at(at: Vector2) -> int:
	if arrow_rect(-1).has_point(at):
		return -1
	if arrow_rect(1).has_point(at):
		return 1
	return 0

func clear_touch_steering() -> void:
	stick_touch = -1
	stick_axis = 0.0
	arrow_touches.clear()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		clear_touch_steering()

func _input(event: InputEvent) -> void:
	if not mobile and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if mode == Mode.SETTINGS:
			handle_settings_press(event.position)
		elif MOBILE_SETTINGS.has_point(event.position) and mode in [Mode.TITLE, Mode.PLAY, Mode.PAUSED]:
			open_settings()
		return
	if not mobile:
		return
	if event is InputEventScreenTouch:
		if not event.pressed:
			arrow_touches.erase(event.index)
			if event.index == stick_touch:
				stick_touch = -1
				stick_axis = 0.0
			return
		if mode == Mode.SETTINGS:
			handle_settings_press(event.position)
		elif MOBILE_SETTINGS.has_point(event.position) and mode in [Mode.TITLE, Mode.PLAY, Mode.PAUSED]:
			open_settings()
		elif mode == Mode.PLAY and MOBILE_PAUSE.has_point(event.position):
			game_audio.play("click", -21.0)
			mode = Mode.PAUSED
			clear_touch_steering()
		elif mode == Mode.PAUSED and restart_button().has_point(event.position):
			restart_checkpoint()
		elif mode != Mode.PLAY:
			confirm_action()
		elif not tilt_selected or motion.status() != 2:
			if use_touch_arrows:
				var direction := arrow_at(event.position)
				if direction != 0:
					arrow_touches[event.index] = direction
			elif event.position.distance_to(stick_center()) < 142.0 and stick_touch == -1:
				stick_touch = event.index
				stick_axis = clampf((event.position.x - stick_center().x) / 76.0, -1.0, 1.0)
	elif event is InputEventScreenDrag:
		if arrow_touches.has(event.index):
			arrow_touches[event.index] = arrow_at(event.position)
		elif event.index == stick_touch:
			stick_axis = clampf((event.position.x - stick_center().x) / 76.0, -1.0, 1.0)

func settings_button(button: Rect2) -> Rect2:
	return Rect2(Vector2(button.position.x, visible_height() * 0.5 + button.position.y), button.size)

func handle_settings_press(at: Vector2) -> void:
	if help_open:
		if settings_button(HELP_BACK).has_point(at):
			toggle_help()
	elif settings_button(SETTINGS_HELP).has_point(at):
		toggle_help()
	elif settings_button(SETTINGS_CLOSE).has_point(at):
		close_settings()
	elif mobile and settings_button(STICK_BUTTON).has_point(at):
		select_touch_steering(false)
	elif mobile and settings_button(ARROWS_BUTTON).has_point(at):
		select_touch_steering(true)

func select_touch_steering(arrows: bool) -> void:
	game_audio.play("click", -21.0)
	clear_touch_steering()
	tilt_selected = false
	motion.disable()
	use_touch_arrows = arrows
	var settings := ConfigFile.new()
	settings.set_value("touch", "arrows", arrows)
	settings.save(TOUCH_SETTINGS_FILE)

func toggle_help() -> void:
	game_audio.play("click", -21.0)
	help_open = not help_open
	if help_open:
		motion.hide_button()
	elif mobile:
		show_tilt_button()

func restart_button() -> Rect2:
	return Rect2(330, visible_height() * 0.5 + 28.0, 300, 48)

func restart_checkpoint() -> void:
	lost_sparks = collected.size() - checkpoint_sparks.size()
	if lost_sparks > 0:
		game_audio.play("out", -19.0)
	game_audio.play("retry", -19.0)
	collected = checkpoint_sparks.duplicate()
	rekindle_at.clear()
	extinguished_until = 0.0
	respawn()
	retry_until = clock + 2.4
	mode = Mode.PLAY

func open_settings() -> void:
	game_audio.play("click", -21.0)
	previous_tilt_state = motion.status()
	settings_from = mode
	mode = Mode.SETTINGS
	help_open = false
	clear_touch_steering()
	if mobile:
		show_tilt_button()

func close_settings() -> void:
	game_audio.play("click", -21.0)
	mode = settings_from
	help_open = false
	motion.hide_button()

func show_tilt_button() -> void:
	motion.show_button(settings_button(TILT_BUTTON), Vector2(WIDTH, visible_height()))

func confirm_action() -> void:
	if mode != Mode.PLAY and mode != Mode.SETTINGS:
		game_audio.play("click", -21.0)
	if mode == Mode.TITLE or mode == Mode.WON:
		reset_course()
		intro_time = 0.0
		mode = Mode.INTRO
		reframe()
	elif mode == Mode.INTRO:
		mode = Mode.PLAY
		reframe()
	elif mode == Mode.FINALE:
		finale_time = 13.0
		mode = Mode.WON
	elif mode == Mode.PAUSED:
		mode = Mode.PLAY
	elif mode == Mode.SETTINGS:
		toggle_help()

func read_buttons() -> Vector2:
	var confirm := Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_ENTER)
	var pause := Input.is_physical_key_pressed(KEY_ESCAPE)
	for id in Input.get_connected_joypads():
		confirm = confirm or Input.is_joy_button_pressed(id, JOY_BUTTON_A)
		pause = pause or Input.is_joy_button_pressed(id, JOY_BUTTON_B)
	return Vector2(int(confirm), int(pause))

func restart_pressed() -> bool:
	if Input.is_physical_key_pressed(KEY_R):
		return true
	for id in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(id, JOY_BUTTON_Y):
			return true
	return false

func settings_pressed() -> bool:
	if Input.is_physical_key_pressed(KEY_F1):
		return true
	for id in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(id, JOY_BUTTON_X):
			return true
	return false

func steering() -> float:
	var left := Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A)
	var right := Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D)
	var result := float(int(right) - int(left))
	var touch_axis := stick_axis
	if use_touch_arrows:
		var directions := arrow_touches.values()
		touch_axis = float(int(directions.has(1)) - int(directions.has(-1)))
	if absf(touch_axis) > absf(result):
		result = touch_axis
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
	if mode == Mode.SETTINGS and mobile and OS.has_feature("web"):
		var tilt_state := motion.status()
		tilt_selected = tilt_state != 0
		if tilt_state == 2 and previous_tilt_state != 2:
			game_audio.play("seal", -27.0)
		previous_tilt_state = tilt_state
	var buttons := read_buttons()
	var confirm := buttons.x > 0
	var pause := buttons.y > 0
	var restart := restart_pressed()
	var settings := settings_pressed()
	if settings and not previous_settings:
		if mode in [Mode.TITLE, Mode.PLAY, Mode.PAUSED]:
			open_settings()
			if Input.is_physical_key_pressed(KEY_F1):
				toggle_help()
		elif mode == Mode.SETTINGS:
			close_settings()
	if restart and not previous_restart and mode == Mode.PAUSED:
		restart_checkpoint()
	if confirm and not previous_confirm:
		confirm_action()
	if pause and not previous_pause:
		if mode == Mode.PLAY:
			game_audio.play("click", -21.0)
			mode = Mode.PAUSED
			clear_touch_steering()
		elif mode == Mode.PAUSED:
			game_audio.play("click", -21.0)
			mode = Mode.PLAY
		elif mode == Mode.SETTINGS:
			if help_open:
				toggle_help()
			else:
				close_settings()
	previous_confirm = confirm
	previous_pause = pause
	previous_restart = restart
	previous_settings = settings
	if mode == Mode.PLAY:
		advance(delta)
	elif mode == Mode.INTRO:
		var previous_intro := intro_time
		intro_time += delta
		if previous_intro < 3.5 and intro_time >= 3.5:
			game_audio.play("cast", -16.0, 0.84)
		if previous_intro < 8.25 and intro_time >= 8.25:
			game_audio.play("seal", -15.0)
		if previous_intro < 12.6 and intro_time >= 12.6:
			game_audio.bounce("dirt", 0.88)
		if intro_time >= 13.0:
			mode = Mode.PLAY
			reframe()
	elif mode == Mode.FINALE:
		var previous_finale := finale_time
		finale_time += delta
		for beat in [0.16, 0.36, 0.56, 0.76]:
			if previous_finale < beat and finale_time >= beat:
				game_audio.play("spark", -18.0, 0.85 + beat * 0.35)
		if previous_finale < 0.94 and finale_time >= 0.94:
			game_audio.play("beacon", -9.0)
		if finale_time >= 13.0:
			mode = Mode.WON
	var altitude := Course.START.position.y - position_in_course.y
	game_audio.ambience(delta, altitude, mode == Mode.PLAY or mode == Mode.INTRO,
		finale_time if mode in [Mode.FINALE, Mode.WON] else -1.0)
	game_audio.soundtrack(delta, mode in [Mode.PLAY, Mode.INTRO],
		mode in [Mode.PAUSED, Mode.SETTINGS], finale_time if mode == Mode.FINALE else -1.0)
	var wants_wake := mobile and tilt_selected and mode == Mode.PLAY
	if wants_wake != keeping_screen_awake:
		keeping_screen_awake = wants_wake
		motion.keep_awake(wants_wake)
	var safe_now := mode == Mode.TITLE or mode == Mode.WON
	if OS.has_feature("web") and safe_now != update_safe:
		update_safe = safe_now
		JavaScriptBridge.eval("window.unicornUpdater?.setSafe(%s)" % ("true" if safe_now else "false"), true)
	queue_redraw()

func advance(delta: float) -> void:
	if camera_scroll_elapsed < CAMERA_SCROLL_TIME:
		update_camera(delta)
	var previous_clock := clock
	clock += delta
	var expired := false
	var dying := false
	for index in collected.keys():
		if checkpoint_sparks.has(index):
			continue
		var deadline: float = collected[index]
		if deadline <= clock:
			collected.erase(index)
			rekindle_at[index] = clock + SPARK_REKINDLE
			extinguished_until = clock + 2.5
			expired = true
		elif previous_clock < deadline - 1.8 and clock >= deadline - 1.8:
			dying = true
	if expired:
		game_audio.play("out", -17.0)
	elif dying:
		game_audio.play("sputter", -22.0)
	squash = move_toward(squash, 0.0, delta * 4.2)
	velocity.x = move_toward(velocity.x, steering() * SPEED, 2400.0 * delta)
	velocity.y += GRAVITY * delta
	var start := position_in_course
	var next := start + velocity * delta
	var left_edge := 132.0 if next.y > Course.ROOF_Y + 370.0 else 0.0
	var right_edge := 132.0 if next.y > Course.ROOF_Y + 606.0 else 0.0
	next.x = clampf(next.x, left_edge + RADIUS, WIDTH - right_edge - RADIUS)
	var in_lift_range := absf(next.y - (Course.START.position.y - Course.ROW_HEIGHT * 3.0)) < 130.0 and next.x < 475.0
	if in_lift_range and not near_lift:
		game_audio.play("lift", -33.0, 0.76)
	near_lift = in_lift_range
	if not heard_fall and next.y > camera_anchor.y + 105.0 and velocity.y > 680.0:
		game_audio.play("fall", -24.0, 0.88)
		heard_fall = true
	if collected.size() < REQUIRED_SPARKS:
		for index in range(course.sparks.size()):
			if spark_available(index) and next.distance_to(course.sparks[index]) < SPARK_RADIUS:
				collected[index] = clock + SPARK_BURN
				game_audio.play("charge" if collected.size() == REQUIRED_SPARKS else "spark", -15.0)
				break
	if velocity.y > 0:
		var hit := landing(start, next, delta)
		if hit >= 0:
			var platform := course.platforms[hit]
			var surface := platform.surface
			var kind := platform.kind
			if landed_below_crumble(surface.position.y) or (hit == 0 and not collected.is_empty()):
				restart_checkpoint()
				return
			next.y = surface.position.y - RADIUS
			var impact := lerpf(0.91, 1.05, clampf(velocity.y / 900.0, 0.0, 1.0))
			game_audio.bounce("dirt" if hit == 0 else ("wood" if platform.wall != 0 else "stone"), impact)
			heard_fall = false
			velocity.y = -BOUNCE
			if kind == "spring":
				velocity.y = -SPRING
				game_audio.play("spring", -13.0)
			elif kind == "lift":
				velocity.y = -LIFT_BOUNCE
				game_audio.play("lift", -17.0)
			squash = 0.25
			if kind == "crumble":
				fallen_platforms[hit] = clock
				game_audio.play("crumble", -13.0)
			if kind == "checkpoint":
				if surface.position.y <= course.platforms[checkpoint_index].surface.position.y:
					var newly_reached := checkpoint_index != hit
					var banked_before := checkpoint_sparks.size()
					checkpoint_index = hit
					bank_sparks(platform.row)
					if newly_reached or banked_before < checkpoint_sparks.size():
						game_audio.play("checkpoint", -15.0)
			var launch_height := 820.0 if kind == "spring" else (525.0 if kind == "lift" else 0.0)
			if platform.row != camera_row or launch_height != launch_view_height:
				frame_landing(next, platform.row, launch_height, true)
			if kind == "beacon" and collected.size() >= REQUIRED_SPARKS:
				finale_time = 0.0
				mode = Mode.FINALE
	position_in_course = next
	var checkpoint_floor := course.platforms[checkpoint_index].surface.position.y
	if next.y > maxf(view_top + world_height(), checkpoint_floor + 75.0) + RADIUS:
		restart_checkpoint()

func landed_below_crumble(landing_y: float) -> bool:
	for broken in fallen_platforms:
		if landing_y - course.platforms[broken].surface.position.y >= RADIUS:
			return true
	return false

func bank_sparks(row: int) -> void:
	var capacity := mini(REQUIRED_SPARKS - 1, floori(row / 10.0))
	for index in collected:
		if checkpoint_sparks.size() >= capacity:
			break
		checkpoint_sparks[index] = collected[index]

func spark_available(index: int) -> bool:
	return not collected.has(index) and clock >= float(rekindle_at.get(index, 0.0))

func landing(start: Vector2, finish: Vector2, delta := 0.0) -> int:
	# Search for the first top crossed this tick, including horizontal movement.
	var closest := 2.0
	var hit := -1
	for index in range(course.platforms.size()):
		if fallen_platforms.has(index):
			continue
		var platform := course.platforms[index]
		var surface := platform.surface
		var top := surface.position.y - RADIUS
		if start.y > top or finish.y < top:
			continue
		var time := (top - start.y) / (finish.y - start.y)
		surface = platform.surface_at(clock - delta * (1.0 - time))
		var x := lerpf(start.x, finish.x, time)
		if time < closest and x + RADIUS * 0.68 > surface.position.x and x - RADIUS * 0.68 < surface.end.x:
			closest = time
			hit = index
	return hit

func _draw() -> void:
	if mode in [Mode.FINALE, Mode.WON]:
		draw_finale()
		if mode == Mode.WON:
			draw_hud()
		return
	var sky_mix := smoothstep(400.0, -Course.ROOF_Y + 700.0, -view_top)
	var screen := Rect2(0, 0, WIDTH, visible_height())
	draw_rect(screen, Color("#162841"))
	if scenery:
		draw_backdrop(scenery, 0.5, 1.0)
	if sky and sky_mix > 0.0:
		draw_backdrop(sky, 0.5, sky_mix)
	draw_rect(screen, Color(0.05, 0.08, 0.18, 0.10))
	var zoom := world_zoom()
	var span := WIDTH / zoom
	var left := clampf(camera_frame.x - span * 0.5, 0.0, WIDTH - span)
	draw_set_transform(Vector2(-left * zoom, 0), 0.0, Vector2.ONE * zoom)
	draw_buildings()
	draw_ground()
	for index in range(course.platforms.size()):
		draw_platform(index)
	if mode == Mode.INTRO:
		draw_intro()
		return
	if collected.size() < REQUIRED_SPARKS:
		for index in range(course.sparks.size()):
			if spark_available(index):
				var at := course.sparks[index] - Vector2(0, view_top)
				if at.y > -32 and at.y < world_height() + 32:
					at.y += sin(clock * 3.5 + index) * 3.0
					draw_spark(at, 43.0 + sin(clock * 6.0 + index) * 4.0)
	var player := position_in_course - Vector2(0, view_top)
	var dimensions := Vector2(2 * RADIUS * (1.0 + squash * 0.6), 2 * RADIUS * (1.0 - squash))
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
	var slot := 0
	for index in collected:
		var angle := clock * 1.7 + TAU * slot / REQUIRED_SPARKS
		var orbit := player + Vector2(cos(angle) * dimensions.x * 0.35, sin(angle) * dimensions.y * 0.32)
		var burn := 1.0 if checkpoint_sparks.has(index) else clampf((collected[index] - clock) / SPARK_BURN, 0.0, 1.0)
		draw_spark(orbit, lerpf(12.0, 22.0, burn))
		slot += 1
	draw_set_transform(Vector2.ZERO)
	draw_hud()
	if touch_layout():
		draw_touch_controls()
	elif mode in [Mode.TITLE, Mode.PLAY, Mode.PAUSED]:
		draw_gear()

func draw_backdrop(texture: Texture2D, height: float, opacity: float) -> void:
	var natural := texture.get_size()
	var scale_factor := maxf(WIDTH / natural.x, (visible_height() + 60.0) / natural.y)
	var dimensions := natural * scale_factor
	var offset := Vector2((WIDTH - dimensions.x) * 0.5, height * 60.0 - 60.0)
	draw_texture_rect(texture, Rect2(offset, dimensions), false, Color(1, 1, 1, opacity))

func draw_buildings() -> void:
	if buildings.size() != 8:
		return
	for side in range(2):
		var shell := side * 4
		var edge := 8.0 if side == 0 else WIDTH - 204.0
		var ground := Course.START.position.y + 90.0
		var top := Course.ROOF_Y + side * Course.ROW_HEIGHT * 2.0
		var base_top := ground - 660.0
		draw_facade_piece(shell + 3, edge, base_top, ground)
		var wall_top := top + 370.0
		var floor_height := (base_top - wall_top) / 4.0
		for floor_index in range(4):
			var floor_top := wall_top + floor_index * floor_height
			draw_facade_piece(shell + 1 + (floor_index + side) % 2, edge, floor_top, floor_top + floor_height)
		draw_facade_piece(shell, edge, top, wall_top)

func draw_facade_piece(piece: int, x: float, top: float, bottom: float) -> void:
	if bottom >= view_top and top <= view_top + world_height():
		draw_texture_rect(buildings[piece], Rect2(x, top - view_top, 200.0, bottom - top + 1.0), false)

func draw_ground() -> void:
	var top := Course.START.position.y - view_top
	var height := world_height() - top
	if height <= 0.0:
		return
	draw_rect(Rect2(0, top, WIDTH, height), Color("#261b16"))
	if ground_art:
		draw_texture_rect(ground_art, Rect2(0, top, WIDTH, 340), false)

func draw_intro() -> void:
	var floor_y := Course.START.position.y - view_top
	var cast := smoothstep(3.5, 4.55, intro_time)
	var shrink := smoothstep(4.6, 8.75, intro_time)
	var roll := smoothstep(10.35, 12.8, intro_time)
	var scene_fade := 1.0 - smoothstep(10.6, 12.6, intro_time)
	var orb := Vector2(466, floor_y - RADIUS).lerp(Vector2(480, floor_y - RADIUS), roll)
	var wizard_base := Vector2(329, floor_y + 12)
	var wizard_angle := -0.11 * sin(cast * PI) + 0.023 * sin(intro_time * 1.8)
	var staff := wizard_base + Vector2(128, -213).rotated(wizard_angle)
	var full_size := Vector2(320, 312)
	var size := full_size * lerpf(1.0, 0.101, shrink)
	var horse := Vector2(635, floor_y + 9 - full_size.y * 0.46).lerp(orb, shrink)
	horse.y -= 18.0 * sin(shrink * PI)
	draw_rect(Rect2(0, 0, WIDTH, visible_height()), Color(0.015, 0.035, 0.075, 0.42 * scene_fade))
	if story_art.size() == 2:
		draw_set_transform(wizard_base, wizard_angle)
		draw_texture_rect(story_art[0], Rect2(-136, -299, 280, 299), false, Color(1, 1, 1, scene_fade))
		draw_set_transform(Vector2.ZERO)
		draw_texture_rect(story_art[1], Rect2(horse - size / 2.0, size), false,
			Color(1, 1, 1, 1.0 - smoothstep(0.83, 1.0, shrink)))
	if cast > 0.0 and shrink < 1.0:
		var strength := cast * (1.0 - shrink)
		for mote in range(9):
			var along := fposmod(intro_time * 1.9 - mote / 9.0, 1.0)
			var offset := sin(along * PI) * 23.0 * sin(along * TAU * 2.0 + intro_time * 4.0)
			draw_spark(staff.lerp(horse, along) + Vector2(0, offset), (17.0 + along * 19.0) * strength)
	var merge := smoothstep(0.83, 1.0, shrink)
	var shell := 1.0 - merge
	draw_circle(orb, RADIUS, Color(0.22, 0.55, 0.81, 0.18 * shell))
	draw_arc(orb, RADIUS - 1.0, 0, TAU, 42, Color(0.63, 0.87, 1.0, 0.75 * shell), 1.5, true)
	draw_arc(orb, RADIUS - 5.0, 3.76, 4.68, 14, Color(0.8, 0.94, 1.0, 0.8 * shell), 2.0, true)
	if unicorn and merge > 0.0:
		var ball := Vector2.ONE * RADIUS * 2.0
		draw_texture_rect(unicorn, Rect2(orb - ball / 2.0, ball), false, Color(1, 1, 1, merge))
	if shrink > 0.8 and shrink < 1.0:
		draw_spark(orb, 66.0 * sin((shrink - 0.8) / 0.2 * PI))
	var message := "The village beacon has gone dark."
	var detail := "Its light once guided travelers safely home."
	if intro_time >= 9.25:
		message = "Carry four sparks to the summit."
		detail = "Bank three at checkpoints. Keep the last one burning."
	elif intro_time >= 7.05:
		message = "The lantern ball will carry you."
		detail = "Its spring will carry you up the village walls."
	elif intro_time >= 3.4:
		message = "Hold still. I can make you small enough to climb."
		detail = "Even the ledges between windows will hold you."
	var panel_y := maxf(16.0, floor_y - 420.0)
	draw_rect(Rect2(150, panel_y, 660, 108), Color(0.06, 0.10, 0.17, 0.94))
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(150, panel_y + 32), message, HORIZONTAL_ALIGNMENT_CENTER, 660, 25, Color("#ffe8b7"))
	draw_string(font, Vector2(150, panel_y + 63), detail, HORIZONTAL_ALIGNMENT_CENTER, 660, 18, Color("#d5e6ff"))
	var skip := "Tap to skip" if mobile else "A / Enter to skip"
	draw_string(font, Vector2(150, panel_y + 92), skip, HORIZONTAL_ALIGNMENT_CENTER, 660, 16, Color("#ffc878"))

func draw_spark(at: Vector2, size: float) -> void:
	if spark:
		var span := Vector2.ONE * size
		draw_texture_rect(spark, Rect2(at - span / 2, span), false)
	else:
		draw_circle(at, size * 0.15, Color("#ffdb86"))

func draw_finale() -> void:
	var t := finale_time
	var height := visible_height()
	var reveal := smoothstep(4.2, 11.5, t)
	var horizon := Rect2(0, 0, WIDTH, height)
	draw_rect(horizon, Color("#08182c"))
	if sky:
		draw_backdrop(sky, 0.85, 1.0)
	if scenery and reveal > 0.0:
		var native := scenery.get_size()
		var fit := maxf(WIDTH / native.x, height / native.y)
		var size := native * fit * lerpf(1.65, 1.0, reveal)
		draw_texture_rect(scenery, Rect2((horizon.size - size) * 0.5, size), false, Color(0.68, 0.77, 0.93, reveal))
	if aurora_village and reveal > 0.0:
		var native := aurora_village.get_size()
		var fit := maxf(WIDTH / native.x, height / native.y)
		var size := native * fit * lerpf(1.65, 1.0, reveal)
		draw_aurora_reveal(Rect2((horizon.size - size) * 0.5, size), t, reveal)
	var summit_opacity := 1.0 - smoothstep(4.2, 8.0, t)
	if summit_opacity > 0.0:
		draw_beacon_ignition(Vector2(WIDTH * 0.5, height * 0.72), t, summit_opacity)
	if mode == Mode.FINALE:
		var font := ThemeDB.fallback_font
		var caption := "The valley has its light again." if reveal > 0.72 else "The Last Lantern"
		draw_string(font, Vector2(0, height * 0.9), caption, HORIZONTAL_ALIGNMENT_CENTER, WIDTH, 29, Color("#fff1cd"))
		var skip := "Tap to skip" if mobile else "A / Enter to skip"
		draw_string(font, Vector2(0, height * 0.9 + 27), skip, HORIZONTAL_ALIGNMENT_CENTER, WIDTH, 16, Color("#dceaff"))

func draw_aurora_reveal(rect: Rect2, time: float, reveal: float) -> void:
	# Blend the photographed-style curtains outward and let the sky shimmer.
	const STRIPS := 16
	for column in STRIPS:
		for band in 2:
			var left := float(column) / STRIPS
			var right := float(column + 1) / STRIPS
			var top := 0.0 if band == 0 else 0.50
			var bottom := 0.50 if band == 0 else 1.0
			var uv := PackedVector2Array([Vector2(left, top), Vector2(right, top),
				Vector2(right, bottom), Vector2(left, bottom)])
			var points := PackedVector2Array()
			var colors := PackedColorArray()
			for point in uv:
				points.append(rect.position + point * rect.size)
				var spread := absf(point.x - 0.5) * 0.70
				var alpha := smoothstep(spread, spread + 0.65, reveal)
				var shimmer := (1.0 - point.y) * 0.10 * sin(time * 1.3 - point.x * 10.0)
				colors.append(Color(1.0 + shimmer, 1.0 + shimmer, 1.0, alpha))
			draw_polygon(points, colors, uv, aurora_village)

func draw_beacon_ignition(at: Vector2, t: float, opacity: float) -> void:
	if platform_art.size() > 3:
		draw_texture_rect(platform_art[3], Rect2(at + Vector2(-125, 0), Vector2(250, 66)), false, Color(1, 1, 1, opacity))
	draw_brazier(at, opacity, 1.35)
	at.y -= 53.0
	var burst := smoothstep(0.65, 2.3, t)
	var bolt := smoothstep(0.2, 1.1, t)
	for ember in range(4):
		var angle := t * 2.3 + TAU * ember / 4.0
		draw_spark(at + Vector2.from_angle(angle) * lerpf(135.0, 1.0, bolt), 28.0 * (1.0 - burst) * opacity)
	if burst <= 0.0:
		return
	for halo in range(7, 0, -1):
		draw_circle(at, halo * 28.0 * burst, Color(1.0, 0.38, 0.08, 0.055 * opacity))
	for particle in range(72):
		var life := fposmod(t * 0.61 + particle * 0.173, 1.0)
		var spread := sin(particle * 2.399) * (32 + 125 * life)
		var rise := (65 + (particle * 13 % 200)) * life * burst
		var flame := at + Vector2(spread * burst, -rise)
		var heat := Color("#fff7bc").lerp(Color("#ff561b"), life)
		draw_circle(flame, (2.0 + (particle % 7)) * (1.0 - life) * burst, Color(heat, (1.0 - life) * opacity))
	for plume in range(5):
		var offset := sin(t * 4.8 + plume * 1.8) * (11.0 + plume * 6.0)
		draw_spark(at + Vector2(offset, -(24 + plume * 30) * burst), (104.0 - plume * 12.0) * opacity * burst)

func draw_brazier(at: Vector2, opacity := 1.0, scale_factor := 1.0) -> void:
	if beacon_brazier:
		var size := Vector2(76.0, 72.0) * scale_factor
		var base := at - size * Vector2(0.5, 0.9)
		draw_texture_rect(beacon_brazier, Rect2(base, size), false, Color(1, 1, 1, opacity))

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
	if index == 0:
		return
	var platform := course.platforms[index]
	var surface := platform.surface_at(clock)
	var kind := platform.kind
	surface.position.y -= view_top
	if surface.position.y < -90.0 or surface.position.y > world_height() + 25.0:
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
	var art_height: float = PLATFORM_HEIGHTS[platform.art]
	var art_top := surface.position.y
	if platform.art == 5:
		art_top -= art_height * 0.45  # lantern posts stand above the deck
	var width := surface.size.x
	if platform.art == 4:
		width *= 1.26  # the base is wider than the spring's landing surface
	var x := surface.get_center().x - width / 2.0
	if platform.wall > 0:
		width = -width
	draw_texture_rect(platform_art[platform.art], Rect2(x, art_top, width, art_height), false)
	if kind == "beacon":
		draw_brazier(Vector2(surface.get_center().x, surface.position.y))
	if platform.wall != 0:
		var joint_x := surface.position.x if platform.wall < 0 else surface.end.x - 35.0
		draw_rect(Rect2(joint_x, art_top + 2, 35, 36), Color("#30251f55"))
		if kind == "checkpoint":
			var lamp_x := surface.end.x - 32.0 if platform.wall < 0 else surface.position.x + 32.0
			draw_spark(Vector2(lamp_x, art_top - 21), 35.0)

func draw_hud() -> void:
	var font := ThemeDB.fallback_font
	var altitude := Course.START.position.y - RADIUS - position_in_course.y
	var section := "Lantern Village"
	if altitude >= Course.SKY_ROW * Course.ROW_HEIGHT:
		section = "Above the Clouds"
	elif altitude >= Course.ROOFTOP_ROW * Course.ROW_HEIGHT:
		section = "Lantern Rooftops"
	draw_rect(Rect2(18, 17, 305, 88), Color(0.06, 0.10, 0.17, 0.91))
	draw_string(font, Vector2(30, 42), "%s  •  %d / %d sparks" % [section, collected.size(), REQUIRED_SPARKS], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#ffe8b7"))
	var objective := "Bank sparks at lanterns"
	if camera_row == 0:
		objective = "Steer left to the first ledge"
	elif camera_row == 20:
		objective = "Left: quicker  •  Right: wider ledges"
	elif checkpoint_sparks.size() > 0 and checkpoint_sparks.size() < REQUIRED_SPARKS - 1:
		objective = "Banked %d / 3  •  Find the next lantern" % checkpoint_sparks.size()
	if collected.size() == REQUIRED_SPARKS:
		objective = "Fully charged  •  Reach the beacon"
	elif checkpoint_sparks.size() == REQUIRED_SPARKS - 1:
		objective = "Find a live spark for the beacon"
	if camera_row in [30, 44]:
		objective = "Left: steady  •  Right: spring shortcut"
	elif camera_row == 60:
		objective = "Left: wide ledges  •  Right: cracked ledge"
	if clock < extinguished_until:
		objective = "A spark went out"
	if clock < retry_until:
		objective = "Checkpoint retry"
		if lost_sparks > 0:
			objective += "  •  Sparks lost: %d" % lost_sparks
	draw_string(font, Vector2(30, 69), objective, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#d5e6ff"))
	var spark_slot := 0
	for index in collected:
		var bar := Rect2(30 + 60 * spark_slot, 83, 54, 6)
		var banked := checkpoint_sparks.has(index)
		draw_rect(bar, Color("#374758"))
		bar.size.x *= 1.0 if banked else clampf((collected[index] - clock) / SPARK_BURN, 0.0, 1.0)
		draw_rect(bar, Color("#89dce9") if banked else Color("#ffb14e"))
		spark_slot += 1
	if mode == Mode.PLAY:
		return
	draw_rect(Rect2(0, 0, WIDTH, visible_height()), Color(0.025, 0.05, 0.1, 0.71))
	if mode == Mode.SETTINGS and help_open:
		draw_help()
		return
	var panel_top := visible_height() * 0.5 - 96.0
	var panel_height := 192.0
	if mode == Mode.SETTINGS:
		panel_top = visible_height() * 0.5 - 150.0
		panel_height = 324.0
	draw_rect(Rect2(162, panel_top, 636, panel_height), Color("#13233a"))
	draw_rect(Rect2(162, panel_top, 636, 3), Color("#ffc878"))
	if mode == Mode.SETTINGS:
		draw_string(font, Vector2(172, panel_top + 56), "Settings", HORIZONTAL_ALIGNMENT_CENTER, 616, 38, Color("#ffe4af"))
		if not mobile:
			draw_string(font, Vector2(172, panel_top + 120), "Arrow keys or left stick to steer", HORIZONTAL_ALIGNMENT_CENTER, 616, 23, Color("#dcecff"))
			draw_string(font, Vector2(172, panel_top + 151), "A  Help     B  Back", HORIZONTAL_ALIGNMENT_CENTER, 616, 19, Color("#dcecff"))
			draw_button(settings_button(SETTINGS_HELP), "Help")
			draw_button(settings_button(SETTINGS_CLOSE), "Back")
			return
		draw_string(font, Vector2(172, panel_top + 91), "Steering", HORIZONTAL_ALIGNMENT_CENTER, 616, 25, Color("#ffe4af"))
		var state := motion.status() if tilt_selected else 0
		var hint := "Choose how to steer on this device."
		if tilt_selected:
			hint = "Tilt is ready. Hold the phone level to steer straight." if state == 2 else "Hold the phone comfortably still."
			if state < 0:
				hint = "No motion data. Use the touch controls or try Safari."
			elif state == 3:
				hint = "Allow motion access if your browser asks."
		draw_string(font, Vector2(172, panel_top + 125), hint, HORIZONTAL_ALIGNMENT_CENTER, 616, 21, Color("#dcecff"))
		var touch_active := not tilt_selected or state < 0
		draw_button(settings_button(STICK_BUTTON), "Thumbstick", touch_active and not use_touch_arrows)
		draw_button(settings_button(ARROWS_BUTTON), "Arrows", touch_active and use_touch_arrows)
		if OS.has_feature("web"):
			draw_button(settings_button(TILT_BUTTON), "Enable tilt", state == 2)
		draw_button(settings_button(SETTINGS_HELP), "Help")
		draw_button(settings_button(SETTINGS_CLOSE), "Back")
		return
	var title := "Unicorn Bounce"
	var subtitle := "The Last Lantern  •  Carry four sparks to the beacon."
	var action := "A / Enter to start    •    Stick / arrow keys to steer"
	if mode == Mode.PAUSED:
		title = "Paused"
		subtitle = "Tap outside the button to resume" if mobile else "A / Enter to resume"
		action = "R / Y to restart from the checkpoint"
	elif mode == Mode.WON:
		title = "The beacon is lit"
		subtitle = "The village has its light again."
		action = "A / Enter to play again"
	if touch_layout():
		action = "Tap to start" if mode == Mode.TITLE else ("Tap to resume" if mode == Mode.PAUSED else "Tap to play again")
	draw_string(font, Vector2(172, panel_top + 67), title, HORIZONTAL_ALIGNMENT_CENTER, 616, 43, Color("#ffe4af"))
	draw_string(font, Vector2(172, panel_top + 107), subtitle, HORIZONTAL_ALIGNMENT_CENTER, 616, 21, Color("#dcecff"))
	if mode == Mode.PAUSED and mobile:
		draw_button(restart_button(), "Restart from checkpoint")
	else:
		draw_string(font, Vector2(172, panel_top + 154), action, HORIZONTAL_ALIGNMENT_CENTER, 616, 18, Color("#ffc878"))

func draw_help() -> void:
	var top := visible_height() * 0.5 - 237.0
	draw_rect(Rect2(79, top, 802, 474), Color("#13233a"))
	draw_rect(Rect2(79, top, 802, 3), Color("#ffc878"))
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(95, top + 49), "How to play", HORIZONTAL_ALIGNMENT_CENTER, 770, 36, Color("#ffe4af"))
	var lines := [
		"Steer left or right. The ball bounces on its own.",
		"Land on the summit beacon with four sparks.",
		"Orange bars count down from %d seconds." % int(SPARK_BURN),
		"Sparks sputter and die, then return after %d seconds." % int(SPARK_REKINDLE),
		"Two-lantern platforms save your checkpoint.",
		"First lantern banks one, second two, later ones three.",
		"Banked sparks stay lit. Bring a live fourth spark.",
		"A fall costs unbanked sparks and sends you back.",
		"Cracked ledges break after one bounce.",
		"Look for shortcuts and safer ways around.",
	]
	for i in lines.size():
		draw_string(font, Vector2(117, top + 90 + i * 31), lines[i], HORIZONTAL_ALIGNMENT_LEFT, 730, 28, Color("#dcecff"))
	draw_button(settings_button(HELP_BACK), "Back")

func draw_touch_controls() -> void:
	match mode:
		Mode.PLAY:
			draw_gear()
			draw_button(MOBILE_PAUSE, "Pause")
		Mode.TITLE, Mode.PAUSED: draw_gear()
	if mode != Mode.PLAY:
		return
	if not tilt_selected or motion.status() != 2:
		if use_touch_arrows:
			for direction in [-1, 1]:
				var rect := arrow_rect(direction)
				var held := arrow_touches.values().has(direction)
				draw_rect(rect, Color("#365979") if held else Color("#13233aca"))
				var center := rect.get_center()
				var tip := center + Vector2(24 * direction, 0)
				draw_line(center + Vector2(-24 * direction, -31), tip, Color("#ffe8b7"), 11.0, true)
				draw_line(tip, center + Vector2(-24 * direction, 31), Color("#ffe8b7"), 11.0, true)
			return
		var center := stick_center()
		draw_circle(center, 78, Color(0.04, 0.07, 0.13, 0.66))
		draw_arc(center, 78, 0, TAU, 48, Color(0.78, 0.88, 1.0, 0.56), 3, true)
		draw_circle(center + Vector2(stick_axis * 54, 0), 29, Color(0.80, 0.89, 1.0, 0.82), true, -1.0, true)

func draw_gear() -> void:
	var center := MOBILE_SETTINGS.get_center()
	var ink := Color("#ffe8b7")
	draw_rect(MOBILE_SETTINGS, Color("#13233a"))
	draw_arc(center, 15.5, 0, TAU, 32, ink, 6.0, true)
	for tooth in range(8):
		var outward := Vector2.from_angle(TAU * tooth / 8)
		draw_line(center + outward * 15, center + outward * 23, ink, 8.0, true)

func draw_button(rect: Rect2, label: String, selected := false) -> void:
	draw_rect(rect, Color("#365979") if selected else Color("#13233a"))
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(0, rect.size.y * 0.5 + 8.0),
		label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 23, Color("#ffe8b7"))
