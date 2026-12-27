# Code Survivors

A survivors-like game where your weapon is a program. Enemies close in from every side, your weapon fires by itself, and you decide what it does by wiring blocks of code together.

It's made for people who have never written code. The blocks and upgrades you collect are real ideas from coding, statistics, data science and machine learning, and you learn them by using them to survive.

![The player surrounded by enemies while the weapon fires](docs/screenshots/battle.png)

The game is in development. Four stages are playable.

## How to play

| Key | What it does |
|---|---|
| WASD or arrow keys | Move |
| B | Open or close the weapon editor |
| Esc or P | Pause |

You don't aim or press fire. Defeating enemies gives you XP, and each level lets you pick one of three cards: new blocks for your program, or an upgrade that works by itself. After you pick blocks, the weapon editor opens so you can wire them in.

### Your weapon is a program

You start with three blocks: *On Fire Tick* runs *Shoot Toward*, and *Find Nearest Enemy* tells it where to shoot. The game pauses while the editor is open, so take your time.

![The weapon editor, with a loop that shoots three times and an explosion after each kill](docs/screenshots/block_editor.png)

- **Add** a block from the menus at the top. The number next to it is how many you have left to place.
- **Connect** blocks by dragging from one dot to another of the same color. White wires set the order things run in, and colored wires carry values such as numbers and enemies.
- **Disconnect** a wire by dragging it off the block it goes into.
- **Remove** a block with its ✕ or the Delete key. You get it back to use again.
- **Hover** over a block to see what it does and the idea behind it.
- **Apply & Close** makes your changes take effect. A red box at the bottom points out problems, such as an input with nothing connected.

### Reload time and threads

The weapon reloads in 1 second, and every action after the first adds 0.2 seconds. Loops count too: a loop that shoots three times is three actions.

At first, each white output can only lead to one block. *Multithreading* lets you split it into branches that run side by side, so only the slowest branch counts towards the reload. Programs that start from *On Kill* or *On Take Damage* never slow the weapon down.

### Beating a stage

In the first stage, Coding, the boss arrives after 10 minutes. On the way you'll meet:

- **Fork Bombs**, which split into smaller copies of themselves
- **Race Conditions**, fast pairs that rush you from opposite sides
- **Firewalls**, which block shots from the front

The boss is the **Infinite Loop**. It repeats the same attacks, and at the end of each loop it heals the damage you did during it. Destroy the glowing exit that circles it to break the loop, then attack while it's stunned.

![The Infinite Loop boss with its glowing exit open](docs/screenshots/boss.png)

Beat the boss and you can carry your run on into the next stage, Algorithms, which asks for 1,000 kills. Its boss, the **Worst Case**, blocks more damage the more enemies are alive, so keep the crowd small.

The third stage, Linear Algebra, asks you to solve three puzzles on the map: run over pads to add up steps of two arrows until they reach a target. Its boss, the **Singular Matrix**, takes the most damage when its two arrows are at right angles, and none when they line up.

In the fourth stage, Calculus, you hold out for five minutes while enemies come in waves. A small graph shows the curve they follow, and its slope tells you whether more are on the way. Its boss, **Divergence**, sends out glowing terms for you to run over. Every one you miss comes back as two, and once you catch a whole batch it *converges* and stops protecting itself.

Each run starts from scratch, but the stages you've unlocked are saved. If you start at a later stage, you pick a *pretrained model*: a ready-made program that makes up for the levels you skipped.

## What it teaches

Every block and upgrade comes with one plain sentence about the real idea. You see it when you pick a card and when you hover over a block, and a few come back at the end of the run.

![Three level-up cards, each with an idea from a different subject](docs/screenshots/level_up.png)

| In the game | The idea behind it |
|---|---|
| **Repeat** runs blocks several times | "A for-loop: say how many times, and the computer does the repeating." |
| **Outlier Enemy** finds the enemy furthest from the rest | "An outlier sits far from the rest of the data." |
| **Top 3** hits the three enemies with the most health | "Sort your data, then keep the top few. It's a very common question to ask." |
| **Shoot K Nearest** fires at the K closest enemies | "k-nearest neighbours makes predictions from the k most similar examples." |

## What's built and what's planned

**Built**

- Four stages, Coding, Algorithms, Linear Algebra and Calculus, each with its own enemies and boss
- Carrying your run on from one stage to the next, and pretrained models for starting later
- 71 blocks (34 of them actions) and 10 character upgrades
- The weapon editor, with warnings about mistakes
- Stage selection with saved unlocks

**Planned, not playable yet**

- Four more stages: Probability & Statistics, Data Science, Machine Learning and Deep Learning. They appear on the stage selection screen, but can't be started.

## Run it from source

There's no download to play yet, so you need [Godot 4.6.3](https://godotengine.org/download/archive/4.6.3-stable/) (the standard version, not .NET).

1. Clone or download this repository.
2. Open Godot, choose **Import**, and select `project.godot`.
3. Press F5 to play.

## Working on the game

The commands below use `godot` for the Godot program. If that isn't set up on your computer, use the full path to it instead. On Windows, use the version ending in `_console.exe` to see the output.

### Tests

If you haven't opened the project in Godot yet, import it first:

```
godot --headless --path . --import
```

Then run all the tests:

```
godot --headless --path . res://tests/run_tests.tscn
```

It should end with `0 check(s) failed`. To finish sooner, run the tests in parts at the same time, each in its own terminal:

```
godot --headless --path . res://tests/run_tests.tscn -- 1/3
godot --headless --path . res://tests/run_tests.tscn -- 2/3
godot --headless --path . res://tests/run_tests.tscn -- 3/3
```

GitHub also runs the tests on every pull request.

### Where things are

| Path | What's there |
|---|---|
| `Scenes/` | The scenes, and `main.gd`, which runs a game from start to win or loss |
| `Scripts/block_catalog.gd` | Every block, and which cards a level-up offers |
| `Scripts/block_lessons.gd` | The idea behind each block and upgrade |
| `Scripts/upgrades.gd` | Character upgrades |
| `Scripts/stages.gd` | Stages, their enemies and bosses |
| `Scripts/vector_puzzle.gd` | The puzzle in the Linear Algebra stage |
| `Scripts/curve_graph.gd` | The graph in the Calculus stage |
| `Scripts/pretrained.gd` | Ready-made programs for starting at a later stage |
| `Scripts/block_editor.gd` | The weapon editor |
| `Scripts/blocks/` | The weapon program, and the interpreter that runs it |
| `Scripts/weapon_controller.gd` | Firing, reloading and what each action does |
| `Scripts/enemy.gd` | The enemy that all the others, including the boss, are based on |
| `Scripts/effects.gd` | Sparks, pieces of fallen enemies, and the light that brings you XP |
| `tests/run_tests.gd` | The tests |
| `Assets/art/` | The art, drawn by the scripts in `tools/art/` |
| `docs/screenshots/` | The pictures above, and how to retake them |

### Adding a block

1. Describe it in `_build_specs()` in `block_catalog.gd`.
2. Give it a topic and a lesson in `block_lessons.gd`. Keep the lesson short and true.
3. Make it run in `blocks/block_interpreter.gd`. New actions and sensors also need a function in `weapon_controller.gd`.
4. Test what it does in `tests/run_tests.gd`. The tests already check that every block can be offered as a card and that its text fits.

## Credits

- **Sprites:** [Tiny Town](https://kenney.nl/assets/tiny-town) and [Tiny Dungeon](https://kenney-assets.itch.io/tiny-dungeon) by [Kenney](https://kenney.nl), in the public domain ([CC0](https://creativecommons.org/publicdomain/zero/1.0/)).
- **Icon:** the [Godot Engine logo](https://godotengine.org/press/) by Andrea Calabró, unchanged, under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). It's a placeholder.
- **Engine:** made with [Godot Engine](https://godotengine.org), under the [MIT license](https://godotengine.org/license).

## License

Copyright 2026 Robert Tedesco. You can use, change and share this game for free, but you can't sell it or use it commercially. Schools and other educational institutions are welcome to use it. Because of the limit on selling, this isn't an open source license.

- **Code:** [PolyForm Noncommercial 1.0.0](LICENSE.md). If you share it, include the license and its `Required Notice` line.
- **Lesson text, documentation and original art:** [CC BY-NC 4.0](LICENSE-ART-AND-TEXT.txt). Give credit, link to the license and say if you changed anything. This covers the sentences in `Scripts/block_lessons.gd`, the hints and boss lessons in `Scripts/stages.gd`, and any art not listed under Credits.
- **Everything under Credits** keeps its own license.

The game's name and logo aren't included in either license. This is a summary; the license files are what counts.
