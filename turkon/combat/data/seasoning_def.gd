class_name SeasoningDef
extends Resource
## 一种调味料。它对每种武器各有一格，见 seasoning_cell.gd；没有填的武器就装不上。

const SeasoningCell = preload("seasoning_cell.gd")

@export var id: StringName
@export var label := ""
## 这种酱的主色，武器外观和特效共用。
@export var color := Color.WHITE
## 酱里的颗粒、气泡或高光的颜色。
@export var speck := Color.WHITE
@export var cells: Array[SeasoningCell] = []


func cell_for(weapon: StringName) -> SeasoningCell:
	for cell in cells:
		if cell.weapon == weapon:
			return cell
	return null
