@tool
extends StyleBox

# Draws a button as a keyboard key, like the one the hero lives under: a lit top face on
# taller sides. `pressed` pushes it down.

const OUTLINE := Color("0a0f14")
const HEIGHT := 9.0        # how much of the front shows under the top face
const TRAVEL := 5.0

@export var face := Color("f3efe0")
@export var side := Color("c9c3b0")
@export var front := Color("8b8778")
@export var pressed := false

func _draw(item: RID, rect: Rect2) -> void:
	var down := TRAVEL if pressed else 0.0
	var key := Rect2(rect.position + Vector2(0, down), rect.size - Vector2(0, down))
	var height := HEIGHT - down
	_box(item, key.grow(2.0), OUTLINE, 11)
	_box(item, key, front, 9)
	_box(item, Rect2(key.position, key.size - Vector2(0, height)), side, 9)
	_box(item, Rect2(key.position + Vector2(5, 2), key.size - Vector2(10, height + 4.0)), face, 7)

func _box(item: RID, rect: Rect2, color: Color, corner: int) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(corner)
	box.draw(item, rect)
