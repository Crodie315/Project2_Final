class_name TowerGrid
extends RefCounted
## Kong's world is a grid wrapped around a square tower: side (0-3), column, row.
## No physics. Side 0 faces +Z. "Right" always means column + 1, and stepping right
## off the last column of one side lands on column 0 of the next side: that is a corner.

var columns: int
var rows: int
var cell: float
var half_width: float
var base_height: float ## row 0 starts on top of the building's base (podium)


func _init(p_columns: int, p_rows: int, p_cell: float, p_base_height: float = 0.0) -> void:
	columns = p_columns
	rows = p_rows
	cell = p_cell
	half_width = columns * cell * 0.5
	base_height = p_base_height


static func side_yaw(side: int) -> float:
	return side * PI * 0.5


## Direction pointing out of the wall on this side.
static func side_normal(side: int) -> Vector3:
	var a := side_yaw(side)
	return Vector3(sin(a), 0.0, cos(a))


## Direction of "right" along this side, as seen from outside the building.
static func side_tangent(side: int) -> Vector3:
	var a := side_yaw(side)
	return Vector3(cos(a), 0.0, -sin(a))


func row_height(row: float) -> float:
	return base_height + (row + 0.5) * cell


## World position of a cell. "out" pushes the point away from the wall.
func cell_to_world(side: int, column: float, row: float, out: float = 0.0) -> Vector3:
	var along := (column - (columns - 1) * 0.5) * cell
	return side_normal(side) * (half_width + out) \
		+ side_tangent(side) * along \
		+ Vector3.UP * row_height(row)


## The outside corner of a side, used as a pivot when Kong climbs around it.
## direction is +1 for the right corner, -1 for the left corner.
func corner_point(side: int, direction: int, row: float, out: float) -> Vector3:
	return side_normal(side) * (half_width + out) \
		+ side_tangent(side) * (direction * (half_width + out)) \
		+ Vector3.UP * row_height(row)
