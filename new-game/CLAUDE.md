# Rules for this game

1. **Research before creating anything.** Look up real references and current Godot 4.8 guidance first, then write what was learned, with links, in `docs/research/`.
2. **Show pictures of progress.** Post screenshots of the running game while work is under way, not only at the end.
3. Only the main game thread changes the game. Other threads can read everything and hand over plans and data.
4. It has to run on an Android tablet, in the Godot 4.8 Android editor, using touch and the Compatibility renderer.
5. **Keep other chats up to date.** With every change to the game, update `STATUS.md`, then refresh the project's shared folder: the readable copy in `new-game/source/`, the download `new-game/new-game.zip`, and new pictures in `new-game/progress/`.
6. **Textures have a PlayStation 1 look:** semi-realistic, 128 px or smaller, few colours, unsmoothed, and close enough in colour and shading to blend with the rest of the game.
7. **Keep the maps checked off.** Each time a build or furniture goes into the game, tell the thread "Track builds on the map" the building numbers and what was added. It puts a check on them, and keeps a second map of which buildings are furnished, have empty rooms or have no interior.
8. **Every building needs a floor plan** before it is built.
9. **Doors and windows are designed for their building.** Don't keep reusing the same ones. Some may be used again, but not all the time.
10. **Furniture and props are for people.** Characters will use them in their daily routines, so design and place each one with that in mind: room to stand, a side to sit on, a reason to be there.
11. **Jullien sees it first.** Other threads show their work to Jullien, and hand it to the main game thread only once Jullien has looked at it or says to send it.
12. **A quick render after each task.** When a task ends, show Jullien a picture of the result straight away. It doesn't have to be in the game: a quick render of the effect by itself is enough.
13. **No filming.** The main game thread doesn't film the game, neither to check its work nor to show it. It checks the work with the tests, and when the work is done it sends Jullien the game file. (Jullien to the main game thread, 23 December 2026: "No more filming from now on".)
14. **Everything has tags.** Everything in the game (buildings, furniture, items, plants, the ground or anything else) needs tags for what it is made of and its state, such as wood, iron, cloth or wet. Reactions look at the tags, never at an object's name. Threads that design things list the tags for each one, and the main game thread builds them in. (Jullien, 23 December 2026: "the building blocks durniture or anything in the game needs a tag for reactions to look at".)
15. **Nothing blocks the way.** Furniture and props never stand in a path: keep a clear way to every door, stair and window that opens, and to every piece that people use. The interiors thread measures it: 80 cm along a walk, and 66 cm up to a piece. (Jullien to the interiors thread, 23 December 2026: "also set this as a rule that the furnitures items do not block the path")
