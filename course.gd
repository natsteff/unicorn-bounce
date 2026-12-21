extends RefCounted

const START := Rect2(0, 465, 960, 18)
const ROW_HEIGHT := 118.0
const ROOFTOP_ROW := 10
const SKY_ROW := 25
const TOP_ROW := 70
const ROOF_Y := START.position.y - SKY_ROW * ROW_HEIGHT
const BEACON_Y := START.position.y - TOP_ROW * ROW_HEIGHT
const LEFT_ANCHOR := 104.0
const RIGHT_ANCHOR := 858.0
const FIRST_SPRING_ROW := 14
const WALL_REACHES := [286.0, 250.0, 224.0, 272.0, 263.0, 243.0, 280.0]
const UPPER_LEFT := [289.0, 357.0, 407.0, 338.0, 255.0, 212.0, 281.0]
const UPPER_RIGHT := [630.0, 674.0, 722.0, 651.0, 581.0, 565.0, 609.0]

class Platform:
	var surface: Rect2
	var kind: String
	var art: int
	var wall: int
	var row: int

	func _init(rect: Rect2, behavior: String, sprite: int, tier: int, mount := 0) -> void:
		surface = rect
		kind = behavior
		art = sprite
		row = tier
		wall = mount

	func surface_at(time: float) -> Rect2:
		if kind == "lift":
			return Rect2(surface.position + Vector2(64.0 * sin(time * 1.9), 0), surface.size)
		return surface

var platforms: Array[Platform] = []
var sparks: Array[Vector2] = []

func _init() -> void:
	platforms.append(Platform.new(START, "stone", 5, 0))
	add_opening()
	for row in range(11, TOP_ROW):
		var y := START.position.y - ROW_HEIGHT * row
		if row in [21, 34, 48, 62]:
			platforms.append(Platform.new(Rect2(397, y, 166, 18), "crumble", 2, row))
			continue
		add_route_ledge(row, y, -1)
		add_route_ledge(row, y, 1)
		if row in [4, 8, 12, 17, 22, 27, 31, 37, 43, 49, 54, 59, 63, 67]:
			var center := 480.0 + 24.0 * sin(row * 1.2)
			var kind := "crumble" if row % 2 == 0 else "stone"
			platforms.append(Platform.new(Rect2(center - 64, y + 30, 128, 18), kind, 2 if kind == "crumble" else 3, row))
	platforms.append(Platform.new(Rect2(360, BEACON_Y, 240, 18), "beacon", 5, TOP_ROW))

func add_opening() -> void:
	add_opening_ledge(1, 365.0, 148.0, "stone", 0, -1)
	add_opening_ledge(2, 480.0, 158.0)
	add_opening_ledge(3, 680.0, 154.0, "stone", 0, 1)
	add_opening_ledge(3, 328.0, 122.0, "lift")
	add_opening_ledge(4, 480.0, 150.0)
	add_opening_ledge(5, 283.0, 154.0, "stone", 0, -1)
	add_opening_ledge(6, 500.0, 145.0)
	add_opening_ledge(7, 312.0, 138.0, "stone", 0, -1)
	add_opening_ledge(8, 496.0, 140.0)
	add_opening_ledge(9, 676.0, 145.0, "stone", 0, 1)
	add_opening_ledge(10, 487.0, 180.0, "checkpoint", 5)
	platforms.append(Platform.new(Rect2(760, START.position.y - 289, 84, 18), "stone", 3, 2))
	sparks.append(Vector2(255, START.position.y - ROW_HEIGHT * 3 - 61.0))
	sparks.append(Vector2(411, START.position.y - ROW_HEIGHT * 7 - 68.0))
	sparks.append(Vector2(566, START.position.y - ROW_HEIGHT * 9 - 79.0))

func add_opening_ledge(row: int, center: float, width: float, kind := "stone", art := 3, mount := 0) -> void:
	var y := START.position.y - ROW_HEIGHT * row
	var left := LEFT_ANCHOR if mount < 0 else center - width / 2.0
	var right := RIGHT_ANCHOR if mount > 0 else center + width / 2.0
	platforms.append(Platform.new(Rect2(left, y, right - left, 18), kind, art, row, mount))

func add_route_ledge(row: int, y: float, side: int) -> void:
	var i := row % WALL_REACHES.size()
	var mount := row <= (SKY_ROW - 2 if side < 0 else SKY_ROW - 4)
	mount = mount and (row <= ROOFTOP_ROW or (row + side) % 3 != 0)
	var center: float = UPPER_LEFT[i] if side < 0 else UPPER_RIGHT[i]
	var width := 172.0 - (i % 3) * 12.0
	var art := 3
	var kind := "stone"
	var is_detour := (floori(row / 3.0) + (0 if side < 0 else 1)) % 2 == 0
	if mount:
		width = WALL_REACHES[i] if side < 0 else WALL_REACHES[(i + 2) % WALL_REACHES.size()]
		center = LEFT_ANCHOR + width / 2 if side < 0 else RIGHT_ANCHOR - width / 2
		art = 0
	if row == FIRST_SPRING_ROW and side > 0:
		kind = "spring"
		mount = false
		center = 650.0
		width = 205.0
		art = 4
	elif row > SKY_ROW and row % 7 == 0 and is_detour:
		kind = "spring"
		art = 4
	elif row % 10 == 0:
		kind = "checkpoint"
		if not mount:
			art = 5
	elif row > 5 and row % 4 == 0 and is_detour and not mount:
		kind = "crumble"
		art = 2
	var stagger := 0.0 if row == 1 else 24.0 * sin(row * 0.78 + side * 1.4)
	var surface := Rect2(center - width / 2, y + stagger, width, 18.0)
	platforms.append(Platform.new(surface, kind, art, row, side if mount else 0))
	if (row % 4 == 1 and is_detour) or (row in [64, 66, 68, 69] and (side < 0) == (row % 3 == 0)):
		var reach := width / 2.0 + 18.0
		sparks.append(Vector2(center - side * reach, surface.position.y - 76.0))
