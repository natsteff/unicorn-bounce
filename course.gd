extends RefCounted

const START := Rect2(40, 465, 880, 20)
const ROW_HEIGHT := 118.0
const ROOFTOP_ROW := 10
const SKY_ROW := 25
const TOP_ROW := 70
const ROOF_Y := START.position.y - SKY_ROW * ROW_HEIGHT
const BEACON_Y := START.position.y - TOP_ROW * ROW_HEIGHT
const MIDDLE_CENTERS := [376.0, 490.0, 613.0, 520.0, 402.0, 295.0, 428.0, 560.0]
const SKY_CENTERS := [390.0, 520.0, 666.0, 753.0, 615.0, 464.0, 309.0, 190.0, 286.0]
const STREET_CENTERS := [285.0, 342.0, 618.0, 675.0, 615.0, 345.0, 325.0, 383.0, 617.0, 595.0]

class Platform:
	var surface: Rect2
	var kind: String
	var art: int
	var facing: bool

	func _init(rect: Rect2, behavior: String, sprite: int, flip := false) -> void:
		surface = rect
		kind = behavior
		art = sprite
		facing = flip

var platforms: Array[Platform] = []
var sparks: Array[Vector2] = []

func _init() -> void:
	platforms.append(Platform.new(START, "stone", 5))
	for row in range(1, TOP_ROW + 1):
		var y := START.position.y - ROW_HEIGHT * row
		var center: float
		var art := 3
		if row <= ROOFTOP_ROW:
			center = STREET_CENTERS[row - 1]
			art = 0 if row not in [7, 8] else 1
		elif row < SKY_ROW:
			center = MIDDLE_CENTERS[(row - ROOFTOP_ROW - 1) % MIDDLE_CENTERS.size()]
			art = 0 if center < 340.0 or center > 600.0 else 3
		else:
			center = SKY_CENTERS[(row - SKY_ROW) % SKY_CENTERS.size()]
		var kind := "stone"
		if row == TOP_ROW:
			kind = "beacon"
			art = 5
		elif row % 10 == 0:
			kind = "checkpoint"
			art = 5
		elif row == 14 or (row > SKY_ROW and row % 7 == 0):
			kind = "spring"
			art = 4
		elif row % 4 == 0:
			kind = "crumble"
			art = 2
		var width := 193.0 if row < SKY_ROW else 156.0 - float(row % 3) * 9.0
		if row <= ROOFTOP_ROW:
			var reach := center - 132.0 if center < 480.0 else 828.0 - center
			width = reach * 2.0
		if row == 14:
			# The first spring stays over the preceding ledge's approach.
			center = MIDDLE_CENTERS[2]
			width = 220.0
		if kind == "checkpoint" or kind == "beacon":
			width = 220.0
		var ledge := Rect2(center - width / 2.0, y, width, 18.0)
		platforms.append(Platform.new(ledge, kind, art, center > 480.0 and art == 0))
		if row > 2 and row < TOP_ROW and (row % 3 == 0 or row >= TOP_ROW - 7):
			# Put sparks near alternate edges of the landing, where the player
			# has to deliberately steer away from the center of the safe ledge.
			var side := -1.0 if row % 6 < 3 else 1.0
			sparks.append(Vector2(center + side * (width / 2.0 + 8.0), y - 61.0))
