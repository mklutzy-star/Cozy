# Telekinesis Test

A grey test room for telekinesis, for Godot 4.8 on a tablet. Import `project.godot` and press Play.

## Controls

- Left stick: walk. Drag anywhere else: look around
- Select: takes the item the crosshair is on (it has a thin white edge). Tapping an item takes it too
- The selected item has a thick white edge and follows the view. Drag it to move it by hand, flick it to throw it
- Nearer / Farther: pull or push the selected item
- Deselect: drops it
- Powers: hold and slide on to a power, or tap it and then tap a power

## Powers

| Power | What it does |
|---|---|
| Throw | Throws the selected item at the crosshair |
| Suspend | Leaves the selected item hanging in its field, so you can take another one. Select it again to take it back |
| Pull apart | Takes the selected item apart. You keep hold of all its pieces |
| Draw wall | Draw a line on the floor and a wall rises along it. A tap cancels |
| Shield target | Puts a force field around the selected item, or else around what the crosshair is on. Again takes it down |
| Shield me | Puts a force field around you. Again takes it down |

Walls and force fields stop shots only. You and the items pass through them. They fade after 20 seconds.

## Changing things

- `Player` and `Player/Telekinesis` in `main.tscn`: walking, looking, reach, throwing, longest wall
- `Dummy` in `main.tscn`: how often and how fast it shoots
- `field.tscn`: how items follow. `barrier.tscn`: how long walls and force fields last, and how high walls are
- `field.gdshader`, `barrier.gdshader`: how the distortion looks

To add an item, duplicate one in `main.tscn`. It is a RigidBody3D in the group `items`. Each of its parts is a
CollisionShape3D with a MeshInstance3D called `Mesh` in it, and those parts are what it is pulled apart into.

`tests/check.gd` (in the repository, not in the zip) plays the game with made-up touches and checks every control
and power. Its first lines say how to run it.
