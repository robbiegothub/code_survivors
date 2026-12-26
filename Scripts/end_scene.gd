extends Control

# The picture on the end screen. Won: the hero with the broken boss, or just its pieces if
# that boss has no picture. Lost: hiding under its key, with threats closing in.

const Look := preload("res://Scripts/look.gd")
const HeroLook := preload("res://Scripts/hero_look.gd")
const HEAD := preload("res://Assets/art/boss_head_broken.svg")
const PLATE := preload("res://Assets/art/belt_plate_broken.svg")
const GLITCHES := [preload("res://Assets/art/glitch_0.svg"), preload("res://Assets/art/glitch_1.svg"), preload("res://Assets/art/glitch_2.svg")]
const PLATES := 16

var won := true
var boss_art := true

func _init() -> void:
	custom_minimum_size = Vector2(300, 196)

func _ready() -> void:
	var hero := HeroLook.new()
	hero.scale = Vector2.ONE * (1.5 if won else 1.7)
	hero.position = Vector2(150, 104) if not won else Vector2(225, 138) if boss_art else Vector2(118, 94)
	hero.mood = HeroLook.Mood.HAPPY if won else HeroLook.Mood.HIDING
	add_child(hero)

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var time := Time.get_ticks_msec() / 1000.0
	if won:
		var middle := Vector2(118, 98)
		for i in PLATES:
			if i in [1, 2]:
				continue  # where the exit was
			var angle := TAU * i / PLATES
			Look.draw_art(self, PLATE, middle + Vector2.from_angle(angle) * (78.0 + (i * 7 % 5) * 3.0), angle + (i * 5 % 3 - 1) * 0.1)
		if boss_art:
			Look.draw_art(self, HEAD, middle)
		return
	draw_circle(Vector2(150, 118), 74.0, Color(Look.MINT, 0.05))
	for i in 6:
		var angle := TAU * i / 6.0 + 0.3
		var at := Vector2(150, 104) + Vector2(cos(angle) * 122.0, sin(angle) * 74.0)
		if not Settings.reduce_motion:
			at += Vector2(sin(time + i * 2.0) * 3.0, sin(time * 2.4 + i) * 2.0)
		Look.draw_art(self, GLITCHES[1 + i % 2] if fposmod(time * 0.7 + i * 0.29, 1.0) < 0.07 and not Settings.reduce_flashing else GLITCHES[0], at)
