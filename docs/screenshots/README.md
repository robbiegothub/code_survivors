# Screenshots

The pictures in the main README. `take_screenshots.gd` takes all of them, so retake them whenever the game looks different, for example after the new art goes in.

From the project folder, with Godot 4.6.3:

```
godot --headless --path . --import
godot --path . --resolution 1152x648 res://docs/screenshots/take_screenshots.tscn
```

The second command opens a window for about 25 seconds and replaces the four pictures. It uses a save file of its own, so your progress isn't touched. Look at the results before committing them: timing varies a little, so run it again if something important is hidden.

To show different blocks or a different moment, change `_learn_blocks()`, `_grow_stronger()` or the times in `_run()`.

Godot ignores the `docs` folder (because of `.gdignore`), so none of this ends up in the game.
