# Telekinesis Test

A grey test room for telekinesis, for Godot 4.8 on a tablet. Import `project.godot` and press Play.

## Controls

- Left thumb: walk. The stick appears where the thumb lands. Double-tap there to take off, and again to land
- Drag on the right: look around
- Tap an item: select it. Drag it to move it, flick it to throw it
- Pinch on the right: spread two fingers to bring the selected item nearer, close them to push it away
- Tap an orbit, or anything in it: select that orbit. Tap it again to deselect it

In the air you go where you look: look up and push ahead to climb. The usual view counts as level.

## The button

A tap does what it says: Select, Deselect or Throw one. Hold it to open the wheel, slide on to a power and let go.
Let go in the middle and nothing happens. A quick flick uses a power without waiting for the wheel.

| Selected | Down-left | Left | Up-left | Up | Up-right |
|---|---|---|---|---|---|
| Nothing | Return all | Draw wall | Shield target | Grab many | Shield me |
| One item | Pull apart | Suspend | Orbit | Throw | Shield it |
| A loose piece | Rebuild | Suspend | Orbit | Throw | Shield it |
| Many items | Rebuild | Suspend | Orbit | Throw all | Crumple |
| An orbit | Fall on area | One by one | Stop orbit | All at once | Place / Around me |

While something is selected there is an arrow at the bottom of the wheel. Slide on to it for the powers of the first row.
Let go on it and the wheel stays open on that page.

## Powers

| Power | What it does |
|---|---|
| Throw, Throw all | Throws what is selected at the crosshair |
| Suspend | Leaves it hanging in the air, so you can take something else. Select it again to take it back |
| Pull apart | Takes an item apart. You keep hold of all its pieces |
| Rebuild | Puts pieces back together. The missing ones come flying in |
| Grab many | A circle grows from the crosshair while you hold. Let go and everything in it is selected, on top of what you held |
| Crumple | Crushes everything selected into one ball. Pull it apart to get all the pieces, and rebuild them to get the items back |
| Return all | Everything goes back to where it started, whole |
| Draw wall | Draw a line on the floor and a wall rises along it |
| Shield me, target, it | A force field around you, around what the crosshair is on, or around the selected item. Again takes it down |

Walls and force fields stop shots only. You and the items pass through them. They fade after 20 seconds.

## Orbits

- Orbit lets what is selected circle around you. Every orbit gets its own height and width
- Place puts the selected orbit where the crosshair points. It stays there. Around me calls it back
- Loose things that come within half a metre of an orbit become part of it. Things you hold only join placed orbits
- Throw one, One by one and All at once go for what the crosshair is on. The other orbits keep circling
- Fall on area: tap the floor, or drag to make the area bigger. The items rise and come down on it
- Stop orbit gives you the items in hand again

## Changing things

- `Player` in `main.tscn`: walking, flying, looking, how soon the wheel shows
- `Player/Telekinesis` in `main.tscn`: reach, throwing, how close things get before an orbit takes them, the circle of Grab many
- `Dummy` in `main.tscn`: how often and how fast it shoots
- `field.tscn`: how items follow, how wide, high and fast orbits are, and how items rise and fall
- `barrier.tscn`: how long walls and force fields last, and how high walls are
- `field.gdshader`, `barrier.gdshader`: how the distortion looks
- The lists at the top of `telekinesis.gd`: what is on each page of the wheel

To add an item, duplicate one in `main.tscn`. It is a RigidBody3D with the script `item.gd`. Each of its parts is a
CollisionShape3D with a MeshInstance3D called `Mesh` in it, and those parts are what it is pulled apart into.

`tests/check.gd` (in the repository, not in the zip) plays the game with made-up touches and checks every control
and power. Its first lines say how to run it.
