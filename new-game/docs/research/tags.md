# Tags: research notes

From 23 December 2026, when Jullien made it a rule that "the building blocks durniture or anything in the game needs a tag for reactions to look at". How the game does it is in `STATUS.md`, under "Tags".

## What other games do

- **Noita** lets nearly everything react with nearly everything. "Much of the game's reactions are handled through material tags", and "almost all material tags are defined in the game's `materials.xml` file" ([Noita wiki, reactions](https://noita.wiki.gg/wiki/Documentation:_Reaction)). A rule names a tag, so a new liquid with the right tags works with every rule that is there already. Here too whatever acts on things names tags and never a thing.
- **One list of the words that there are.** In Unreal, "Gameplay Tags are user-defined strings that function as conceptual, hierarchical labels", and "you must add Gameplay Tags to the tag dictionary for Unreal Engine to be aware of them" ([Unreal, gameplay tags](https://dev.epicgames.com/documentation/unreal-engine/using-gameplay-tags-in-unreal-engine)). A list like that is what makes it possible to find a misspelled word. Ours is `matter/tags.json`, and a test reads everything in the game against it.
- **Few rules.** *Breath of the Wild* has three: elements change the state of materials, elements change each other, and materials don't change each other ([GamesBeat](https://gamesbeat.com/the-legend-of-zelda-breath-of-the-wild-makes-chemistry-just-as-important-as-physics/)). So what something is made of and the state it is in are two kinds of words here. Only the game changes the second.
- **States push each other out.** In *Divinity: Original Sin 2* what is wet can only be treated "through anything that causes Burning status", and burning "will turn Wet status into Warm status" ([Wet](https://dos2.wiki/wiki/Wet_(Status))). Here heat dries a wet thing first, and only then lights it.

## What was decided from it

- **A thing can be of more than one stuff, and the first word is what it mostly is.** Its weight in water, how long it burns and how tall its flame is go by that one. A pail is wood and iron: it floats and burns like wood.
- **A place has the tags of what was hit, by the face.** A finished building is one body with thousands of faces, so each face has the tags of the paint on it. Godot gives the number of the face that a ray has hit once `enable_ray_cast_face_index` is on for Jolt (`project.godot`).
- **One word that Jullien's list didn't have:** `living`, for bodies. `tallow` and `feather` stay from before.
- **What a blow does is in the words too.** Each stuff says what flies off it (`chips`), if arrows break on it (`hard`), if it breaks itself (`brittle`), and if a blade goes on through it (`gives`). So a new thing with the right tags can be fought with straight away.
- **The test looks for names in the code.** A list of words can be complete and the code still ask for a name somewhere. So one test looks for such questions in the code.
