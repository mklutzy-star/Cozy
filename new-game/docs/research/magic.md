# Magic, items and physics research

The spells, items and their real-life sources were researched in the magic thread's plan. These notes cover building them in Godot.

- **Pushing things.** A character moved with `move_and_slide()` treats rigid bodies as walls, so the push has to be added by hand, matched to the thing's weight ([Godot Recipes](https://kidscancode.org/godot_recipes/4.x/physics/character_vs_rigid/)). Here the push stops growing once the thing moves with the detective.
- **Wind** uses the real drag equation, force = ½ × density × drag × area × speed², with air at 1.21 kg/m³ and 1.12 for a flat plate ([OpenStax](https://openstax.org/books/college-physics-ap-courses-2e/pages/5-2-drag-forces)). So a leaf flies, a locket stays put, and nothing needs its own rule.
- **Water** uses the virtual pipes method ([lisyarus](https://lisyarus.github.io/blog/posts/simulating-water-over-terrain.html)) with drops that carry volume ([Müller and others](https://matthias-research.github.io/pages/publications/hfFluid.pdf)). Only wet squares exist, so there is no fixed patch to move around. Ten litres poured on the market stayed ten litres to within 0.001, over about 450 squares.
- **Two fingers.** Godot's own buttons follow the mouse that the first finger stands in for, so `ui/hud.gd` follows each finger itself. Players can walk and use the hotbar at once.
- **Reading the marks** uses the [$P point-cloud method](https://depts.washington.edu/acelab/proj/dollar/pdollar.html), which ignores stroke order and direction.
- **Textures** follow the rule for a PlayStation 1 look: four 64 px grey tiles (plain, wood, clay, metal), few tones, dithered and unsmoothed, tinted by each model's colours.

## Crosshair and aiming

- The camera sits half a metre to the right, so the detective doesn't cover the crosshair. When the camera and the character are apart, what the camera sees and what the character can reach differ, so a target must be under the crosshair and also in clear view from the detective's chest ([Unity's third-person aim notes](https://docs.unity3d.com/Packages/com.unity.cinemachine@2.10/manual/Cinemachine3rdPersonAim.html) describe the problem).
- On touchscreens: hold to aim, drag, let go to fire, with a clear place to cancel and a "magnet" for near misses ([touch input patterns](https://cursa.app/en/page/touch-controls-for-mobile-games-input-patterns-and-feedback)). The magnet here is about 5 degrees for picking up and 8 for spells. Those numbers are guesses to tune on a real tablet.

## Free spells and signs

- **Drawing rules** follow Witch Hat Atelier: the mark in the middle says what, signs around it say how, more copies make it stronger, a flipped sign does the opposite, and the closed ring makes it work ([fan wiki on signs](https://witch-hat-atelier.fandom.com/wiki/Signs_Explained)). The design is the magic thread's `FREE-MAGIC.md`. The sign shapes are our own, not the manga's.
- **Reading signs.** A sign means something by the way it faces, which the $P method ignores. So signs are turned to face out from the middle of the ring and read by simple shape: bent or straight, along or across, spreading or closing.
- **Opening a wall.** The triangles of the wall's mesh and collision are clipped against a box, and the originals are put back afterwards. Any building can be opened without preparing it. Collision with a hole can't be convex, so it uses [ConcavePolygonShape3D](https://docs.godotengine.org/en/stable/classes/class_concavepolygonshape3d.html), which is meant for things that stay still.
- **Fire.** Dry wood catches after 6 seconds beside a big flame and burns for 25. Paper and thread catch in 1 and burn for 3. A burning patch of grass creeps at most twice, and there are never more than 12, so the whole island can't burn. These times are chosen for play, not measured.

## The camera in tight rooms

- A camera that only pulls in when something is behind it ends up against the character's head indoors. Usual answers are to let thin things pass, fade what is in the way, and move the camera somewhere better instead of only closer ([Unreal's notes on third-person cameras](https://www.unrealengine.com/tech-blog/six-ingredients-for-a-dynamic-third-person-camera), [common camera problems and fixes](https://www.gamedeveloper.com/design/third-person-camera-view-in-games-a-record-of-the-most-common-problems-in-modern-games-solutions-taken-from-new-and-retro-games)).
- `character/follow_camera.gd` does these: it looks past beams and posts, which fade close to the lens, then tries from up to 23 degrees higher, then backs into the wall if the view stays in the room. The detective was hidden in 20% of 1,428 indoor and outdoor spots before, and in about 2% after.
