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
