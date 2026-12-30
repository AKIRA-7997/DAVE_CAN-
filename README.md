# DAVE CAN

A top-down stealth horror game built in Godot. Open [project.godot](project.godot) in Godot 3.x and run the project to start on the [ground floor](scenes/OG_GROUND.tscn).

## How the enemy searches

The [enemy controller](scripts/enemy.gd) separates sensing the player from movement. The enemy can keep moving after losing sight of the player without knowing their new location.

| State | Movement target | Transition |
| --- | --- | --- |
| Patrol | Next waypoint in a loop | Seeing the player starts a chase. |
| Chase | Player while visible, then their last known position | When the sight buffer runs out, search begins. |
| Search | Last known position, then wait there | Seeing the player restarts the chase. A timeout returns the enemy to patrol. |

The script defaults are 3.5 seconds for the sight buffer and 6 seconds for search. Scene overrides and reaction buffs can change the timing.

## Try it in the editor

1. Run the ground floor and let the enemy spot you.
2. Break line of sight behind a wall and move away from the last visible point.
3. Watch the enemy approach that point. Stay hidden to see patrol resume, or step into view during search to trigger another chase.

[Escape mechanics and implementation notes](https://github.com/AKIRA-7997/DAVE_CAN-/pull/1)
