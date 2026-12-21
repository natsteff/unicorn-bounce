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
	add_cloud_crossing()
	add_upper_ascent()
	add_beacon_approach()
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

func add_cloud_crossing() -> void:
	add_ledge(26, 516.0, 139.0)
	add_ledge(27, 666.0, 115.0)
	add_ledge(28, 497.0, 108.0, "slider")
	add_ledge(29, 321.0, 121.0)
	add_ledge(30, 473.0, 171.0, "checkpoint")
	add_ledge(31, 325.0, 153.0)
	add_ledge(31, 654.0, 98.0, "spring", 4)
	add_ledge(32, 472.0, 135.0)
	add_ledge(33, 638.0, 124.0)
	add_ledge(34, 469.0, 126.0, "crumble", 2)
	add_ledge(35, 323.0, 131.0)
	add_ledge(36, 514.0, 157.0)
	add_ledge(37, 658.0, 119.0)
	add_ledge(38, 522.0, 108.0, "slider")
	add_ledge(39, 351.0, 136.0)
	add_ledge(40, 494.0, 181.0, "checkpoint")
	add_spark(29, 389.0, 71.0)
	add_spark(33, 699.0, 65.0)
	add_spark(35, 667.0, 61.0)
	add_spark(39, 417.0, 72.0)

func add_upper_ascent() -> void:
	add_ledge(41, 650.0, 134.0)
	add_ledge(42, 507.0, 120.0)
	add_ledge(43, 333.0, 129.0)
	add_ledge(44, 491.0, 114.0)
	add_ledge(45, 333.0, 147.0)
	add_ledge(45, 666.0, 95.0, "spring", 4)
	add_ledge(46, 492.0, 127.0)
	add_ledge(47, 658.0, 122.0)
	add_ledge(48, 489.0, 106.0, "crumble", 2)
	add_ledge(49, 328.0, 137.0)
	add_ledge(50, 492.0, 186.0, "checkpoint")
	add_ledge(51, 652.0, 127.0)
	add_ledge(52, 513.0, 111.0, "slider")
	add_ledge(53, 344.0, 135.0)
	add_ledge(54, 485.0, 110.0)
	add_ledge(55, 650.0, 135.0)
	add_ledge(56, 495.0, 121.0)
	add_ledge(57, 333.0, 122.0)
	add_ledge(58, 495.0, 123.0)
	add_ledge(59, 350.0, 136.0)
	add_ledge(59, 653.0, 119.0)
	add_ledge(60, 481.0, 184.0, "checkpoint")
	add_spark(43, 277.0, 76.0)
	add_spark(49, 682.0, 52.0)
	add_spark(49, 389.0, 65.0)
	add_spark(54, 544.0, 73.0)
	add_spark(57, 391.0, 69.0)

func add_beacon_approach() -> void:
	add_ledge(61, 306.0, 151.0)
	add_ledge(61, 651.0, 110.0)
	add_ledge(62, 425.0, 143.0)
	add_ledge(62, 725.0, 101.0, "crumble", 2)
	add_ledge(63, 303.0, 143.0)
	add_ledge(63, 588.0, 109.0)
	add_ledge(64, 460.0, 154.0)
	add_ledge(65, 308.0, 115.0)
	add_ledge(66, 471.0, 108.0, "slider")
	add_ledge(67, 650.0, 121.0)
	add_ledge(68, 499.0, 128.0)
	add_ledge(69, 345.0, 112.0)
	add_ledge(69, 650.0, 112.0)
	add_spark(61, 236.0, 76.0)
	add_spark(62, 766.0, 67.0)
	add_spark(65, 246.0, 69.0)
	add_spark(68, 557.0, 74.0)

func add_spark(row: int, x: float, rise: float) -> void:
	sparks.append(Vector2(x, START.position.y - ROW_HEIGHT * row - rise))

func add_ledge(row: int, center: float, width: float, kind := "stone", art := 3, mount := 0) -> void:
	var y := START.position.y - ROW_HEIGHT * row
	var left := LEFT_ANCHOR if mount < 0 else center - width / 2.0
	var right := RIGHT_ANCHOR if mount > 0 else center + width / 2.0
	platforms.append(Platform.new(Rect2(left, y, right - left, 18), kind, art, row, mount))

