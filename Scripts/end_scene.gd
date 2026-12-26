extends Control

# The picture on the end screen. Won: the hero with the beaten boss. Lost: hiding under its key, with threats closing in.

const Look := preload("res://Scripts/look.gd")
const HeroLook := preload("res://Scripts/hero_look.gd")
const GLITCHES := [preload("res://Assets/art/glitch_0.svg"), preload("res://Assets/art/glitch_1.svg"), preload("res://Assets/art/glitch_2.svg")]

var won := true
var boss: Texture2D                 # the beaten boss

func _init() -> void:
	custom_minimum_size = Vector2(300, 196)

func _ready() -> void:
	var hero := HeroLook.new()
	hero.scale = Vector2.ONE * (1.5 if won else 1.7)
	hero.position = Vector2(225, 138) if won else Vector2(150, 104)
	hero.mood = HeroLook.Mood.HAPPY if won else HeroLook.Mood.HIDING
	add_child(hero)

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var time := Time.get_ticks_msec() / 1000.0
	if won:
		Look.draw_art(self, boss, Vector2(118, 98))
		return
	draw_circle(Vector2(150, 118), 74.0, Color(Look.MINT, 0.05))
	for i in 6:
		var angle := TAU * i / 6.0 + 0.3
		var at := Vector2(150, 104) + Vector2(cos(angle) * 122.0, sin(angle) * 74.0)
		if not Settings.reduce_motion:
			at += Vector2(sin(time + i * 2.0) * 3.0, sin(time * 2.4 + i) * 2.0)
		Look.draw_art(self, GLITCHES[1 + i % 2] if fposmod(time * 0.7 + i * 0.29, 1.0) < 0.07 and not Settings.reduce_flashing else GLITCHES[0], at)
