# Terrain research

Notes made before building the island, and the choices they led to.

## The place

The setting is old England, so the island follows the coast around Lindisfarne in Northumberland.

- Lindisfarne Castle stands on a rock outcrop above a flat, grassy plain, and the causeway to the island is covered by the tide for part of each day ([British Geological Survey](https://www.bgs.ac.uk/?p=99317)). Here: one tall crag above low ground, and a sandbar running east for the mainland to join later.
- That coast mixes rocky cliffs and headlands with sandy bays and dunes. Woodland is sparse, about 5% of the area, and the building stone is grey ([Natural England, North Northumberland Coastal Plain](https://publications.naturalengland.org.uk/file/5144315753922560)). Here: cliffs to the north, dunes and beaches to the south and east, few trees, grey rock.

## Making it good to walk around

- Hills shaped like triangles make people choose between climbing and going round, and they hide what is behind. Important places sit low and roads follow low ground ([Breath of the Wild analysis](https://gamedeveloper.com/design/breath-of-the-wild-open-world-analysis-gravity-to-go-forward)). Here: the crag hides the north side, and the pool and the level meadow are low.
- Skyrim keeps something to do within about 60 seconds, and visible landmarks stop people getting lost ([content spacing in free-roam games](https://gamedeveloper.com/design/the-importance-of-content-spacing-and-level-design-in-free-roam-games-)). Here: the island is about 360 m across, roughly a minute's run, and the crag can be seen from most of it.

## Making it run on a tablet

- The Terrain3D plugin calls its Android support experimental ([Terrain3D docs](https://terrain3d.readthedocs.io/en/latest/docs/mobile_web.html)). Here: no plugin. The ground is ordinary Godot meshes made from a 257 x 257 grid of heights.
- Godot skips objects that are out of view ([Godot docs](https://docs.godotengine.org/en/stable/tutorials/performance/optimizing_3d_performance.html)). Here: ground, grass, trees and rocks are split into squares so that this works.
- A common way to shape an island is to bend a round falloff with noise, then blend in separate hill shapes ([Procedural Islands Redux](https://www.gamedev.net/blog/33/entry-2249260-procedural-islands-redux/)). Here: the same, plus simulated rain to cut gullies.

## The detective

- An Inverness coat is a tweed coat with a cape over the shoulders ([Wikipedia](https://en.wikipedia.org/wiki/Inverness_cape)). The bowler hat and the late Victorian date are a guess until the lore settles the period.
