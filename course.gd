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
		art = 5 if behavior == "checkpoint" else (3 if sprite == 5 else sprite)
		row = tier
		wall = mount

	func surface_at(time: float) -> Rect2:
		if kind == "lift":
			return Rect2(surface.position + Vector2(64.0 * sin(time * 1.9), 0), surface.size)
		if kind == "slider":
			return Rect2(surface.position + Vector2(58.0 * sin(time * 2.2), 0), surface.size)
		return surface

var platforms: Array[Platform] = []
var sparks: Array[Vector2] = []

func _init() -> void:
	platforms.append(Platform.new(START, "stone", 3, 0))
	add_opening()
	add_rooftops()
	for row in range(SKY_ROW + 1, TOP_ROW):
		var y := START.position.y - ROW_HEIGHT * row
		if row in [34, 48, 62]:
			platforms.append(Platform.new(Rect2(397, y, 166, 18), "crumble", 2, row))
			continue
		add_route_ledge(row, y, -1)
		add_route_ledge(row, y, 1)
		if row in [27, 31, 37, 43, 49, 54, 59, 63, 67]:
			var center := 480.0 + 24.0 * sin(row * 1.2)
			var kind := "crumble" if row % 2 == 0 else "stone"
			platforms.append(Platform.new(Rect2(center - 64, y + 30, 128, 18), kind, 2 if kind == "crumble" else 3, row))
	platforms.append(Platform.new(Rect2(360, BEACON_Y, 240, 18), "beacon", 3, TOP_ROW))

func add_opening() -> void:
	add_ledge(1, 365.0, 148.0, "stone", 0, -1)
	add_ledge(2, 480.0, 158.0)
	add_ledge(3, 680.0, 154.0, "stone", 0, 1)
	add_ledge(3, 328.0, 122.0, "lift")
	add_ledge(4, 480.0, 150.0)
	add_ledge(5, 283.0, 154.0, "stone", 0, -1)
	add_ledge(6, 500.0, 145.0)
	add_ledge(7, 312.0, 138.0, "stone", 0, -1)
	add_ledge(8, 496.0, 140.0)
	add_ledge(9, 676.0, 145.0, "stone", 0, 1)
	add_ledge(10, 487.0, 180.0, "checkpoint")
	platforms.append(Platform.new(Rect2(760, START.position.y - 289, 84, 18), "stone", 3, 2))
	sparks.append(Vector2(255, START.position.y - ROW_HEIGHT * 3 - 61.0))
	sparks.append(Vector2(411, START.position.y - ROW_HEIGHT * 7 - 68.0))
	sparks.append(Vector2(566, START.position.y - ROW_HEIGHT * 9 - 79.0))

func add_rooftops() -> void:
	add_ledge(11, 337.0, 125.0)
	add_ledge(12, 515.0, 96.0)
	add_ledge(13, 645.0, 120.0)
	add_ledge(14, 485.0, 116.0)
	add_ledge(14, 730.0, 98.0, "spring", 4)
	add_ledge(15, 329.0, 113.0)
	add_ledge(16, 491.0, 104.0, "slider")
	add_ledge(17, 643.0, 118.0)
	add_ledge(18, 502.0, 112.0)
	add_ledge(19, 641.0, 150.0)
	add_ledge(20, 471.0, 164.0, "checkpoint")
	add_ledge(21, 315.0, 125.0, "crumble", 2)
	var fork_y := START.position.y - ROW_HEIGHT * 21.0
	platforms.append(Platform.new(Rect2(535, fork_y + 72, 196, 18), "stone", 3, 21))
	platforms.append(Platform.new(Rect2(625, fork_y - 76, 144, 18), "stone", 3, 22))
	add_ledge(22, 487.0, 120.0)
	add_ledge(23, 327.0, 116.0)
	add_ledge(24, 518.0, 113.0)
	add_ledge(25, 370.0, 151.0)
	sparks.append(Vector2(737, START.position.y - ROW_HEIGHT * 18 - 48.0))
	sparks.append(Vector2(438, START.position.y - ROW_HEIGHT * 18 - 66.0))
	sparks.append(Vector2(554, START.position.y - ROW_HEIGHT * 22 - 70.0))

func add_ledge(row: int, center: float, width: float, kind := "stone", art := 3, mount := 0) -> void:
	var y := START.position.y - ROW_HEIGHT * row
	var left := LEFT_ANCHOR if mount < 0 else center - width / 2.0
	var right := RIGHT_ANCHOR if mount > 0 else center + width / 2.0
	platforms.append(Platform.new(Rect2(left, y, right - left, 18), kind, art, row, mount))

func add_route_ledge(row: int, y: float, side: int) -> void:
	var i := row % UPPER_LEFT.size()
	var center: float = UPPER_LEFT[i] if side < 0 else UPPER_RIGHT[i]
	var width := 172.0 - (i % 3) * 12.0
	var art := 3
	var kind := "stone"
	var is_detour := (floori(row / 3.0) + (0 if side < 0 else 1)) % 2 == 0
	if row % 7 == 0 and is_detour:
		kind = "spring"
		art = 4
	elif row % 10 == 0:
		kind = "checkpoint"
	elif row % 4 == 0 and is_detour:
		kind = "crumble"
		art = 2
	var stagger := 0.0 if row == 1 else 24.0 * sin(row * 0.78 + side * 1.4)
	var surface := Rect2(center - width / 2, y + stagger, width, 18.0)
	platforms.append(Platform.new(surface, kind, art, row))
	if (row % 4 == 1 and is_detour) or (row in [64, 66, 68, 69] and (side < 0) == (row % 3 == 0)):
		var reach := width / 2.0 + 18.0
		sparks.append(Vector2(center - side * reach, surface.position.y - 76.0))
