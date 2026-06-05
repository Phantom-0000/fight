# Fight

A compact 2D side-scrolling action prototype built with Godot 4.6.3. The project focuses on a playable two-stage slice rather than a full game: a first combat level, permanent in-run attribute rewards, and a boss encounter with a second phase.

## Playable Build

Download the Windows build from this repository:

[Download fight-windows.zip](builds/fight-windows.zip)

Extract the zip and run `fight.exe`. Keep `fight.exe` and `fight.pck` in the same folder.

## Screenshots

![Stage 1 encounter](docs/screenshots/stage-01.png)

![Boss phase 1](docs/screenshots/boss-phase-01.png)

![Boss phase 2](docs/screenshots/boss-phase-02.png)

## Features

- Main menu with start and exit options.
- Stage 1 with multiple platform heights, three animal-styled enemies, healing pickup, and a clear reward.
- Stage 2 boss arena with a large toad-like boss.
- Boss attacks include projectile fire, AOE, and jump-smash attacks.
- Boss phase 2 changes behavior, damage, projectile style, and expression.
- HP, MP, attack, defense, and speed HUD display.
- Attribute reward popups and in-run reward progression.
- Attack, skill, dodge, hit feedback, death screen, pause menu, and game-clear screen.

## Controls

| Action | Input |
| --- | --- |
| Move | `A` / `D` or arrow keys |
| Jump | `Space` |
| Attack | `J` |
| Skill | `K` |
| Dodge | `L` |

## Source Project

This repository contains the Godot source project. Open `project.godot` with Godot 4.6.3 or newer compatible 4.x builds.
