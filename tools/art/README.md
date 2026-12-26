# Game art

`python tools/art/make_art.py` draws everything in `Assets/art`. All of it is original.
Change the scripts, not the SVG files. Godot ignores this folder.

- `shapes.py`: colours and basic shapes
- `make_art.py`: hero, enemies, boss and board
- `cards.py`: the picture on each level-up card. A new block needs one here, under its id.

House rules: flat colour, no gradients. Round shapes are friendly. Threats have hard 45-degree corners and one glowing
slit, never legs, claws, teeth or round eyes. The player's side is cool light, threats are hot crimson.

## Saved for later: other characters

`skins/` holds three more heroes, as ideas for skins or playable characters. One standing pose each.

- `led.svg`, the light: one leg is longer, as on real LEDs. Could dim when hurt.
- `capacitor.svg`, the capacitor: stores charge, so it could save up a big shot.
- `robot.svg`, the robot: odd eyes, bent aerial, plug tail.
