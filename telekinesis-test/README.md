# Telekinesis Test

A grey test room for telekinesis, for Godot 4.8 on a tablet. Import `project.godot` and press Play.

- Left stick: walk
- Drag empty space: look around
- Drag an item: lift it and move it. Let go to drop it, flick to throw it
- Nearer / Farther (shown while holding): pull or push the item with the other thumb

Tune the feel on the `Player` node, and the look of the field in `field.gdshader`.
To add an item: duplicate one in `main.tscn`. It must be a RigidBody3D in the group `items` with a child called `Mesh`.
