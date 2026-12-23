# Menu and loading screen research

Notes made before building the menu and the loading screen, and the choices they led to.

## What a menu is for

- A main menu is the opening chapter of a game. It should show the world and its mood from the first moment, and answer when Play is pressed ([Game Developer](https://gamedeveloper.com/design/setting-the-tone-main-menus-are-the-game)). Here the menu is a place in the game, the church seen from the street below its lychgate, as Jullien asked. The view drifts, six rooks wheel round the spire and the lamp in the lantern flickers. After Play the view comes in towards the gate, and at the end the church fades into the game.
- It is a picture taken in the game and not the town itself. The town is what takes long to load, so nothing of it can be on the screen yet, and a picture is there in a moment. It shows the game as the game draws itself, so it is as big as a screen and not a texture of 128 px (rule 6 is about what is put on models).
- There is only Play for now. Nothing can be saved yet, so there is nothing to continue, and there are no settings to change.

## Waiting

- For a wait of ten seconds or more, show how much is done, and say in words what is going on. A sign that never changes, such as the word "Loading" by itself, is the worst kind, because nobody can tell whether the game has stopped ([Nielsen Norman Group](https://nngroup.com/articles/progress-indicators)). Here: a bar of 26 blocks, a percentage beside it, words over it for each of the three steps, and a church that never stops moving.
- The bar never goes back. The three steps share it by how long they took here: reading 80%, setting out 8%, getting the effects ready 12% (`READ` and `SET_OUT` in `menu/menu.gd`). A tablet may share the time differently, which would make the bar quicker in one part than in another. These numbers are a guess to tune on a real tablet.

## How the game is loaded

- Godot can read a scene in on other threads while the game goes on drawing. `ResourceLoader.load_threaded_request()` starts it, `load_threaded_get_status()` says how far it is, and `load_threaded_get()` hands the scene over ([Godot's manual on background loading](https://docs.godotengine.org/en/4.8/tutorials/io/background_loading.html)). The calls and what they take were checked against Godot 4.8 itself, and what they do was measured.
- Measured on the computer the game is built on, which has no graphics chip like a tablet's. Without a screen, reading `main.tscn` took 1.3 s over 194 frames, of which the slowest took 10 ms. Making the scene took 39 ms, and adding it to the tree 345 ms in one go. With a screen the menu drew a frame every 25 to 45 ms while the game was read, which took 1.2 s. So the church keeps moving while the game is read. It stands still for about a third of a second while the town is set out, and the words that say so are drawn before that.
- After that every effect is drawn once, so that the first one doesn't stutter: a graphics chip only gets a shader ready when it is first drawn. `flecks/warm_up.gd` says how far it has come in `share`, and the last part of the bar follows it. Anything else that takes a while at the start can join the group `getting_ready` and have a `share` of its own. The church stays for at least 12 frames, and waits 12 seconds for the effects at most.
- **The menu must not name the game's scripts.** A script that names another makes Godot read that one in as well, and so on. The first menu used the colours of `Hud` and the letters of `BookPrint`, and with them 102 of the game's 117 scripts and the furniture's model were read in before the menu could be shown: 911 ms of nothing on the screen here, and more on a tablet. Now `menu/menu.gd` and `menu/menu_view.gd` name nothing of the game. They read 2 scripts in 14 ms, and the bar covers the rest. `tests/test_menu.gd` checks this, and that the menu's own colours and letters are still those of the game.
- Nothing in the game hears of a touch until the church has gone. The menu is the last node under the root, so it hears of every touch first and keeps it.

## The picture

- Taken in the game by `tools/take_menu_picture.tscn`, from (258.5, -101.5) with the eye 1.7 m above the street, looking at (247.5, 27, -129) with an angle of 66 degrees. Ten views were tried. This one has the lychgate in front, the spire against the sky and the lantern tower beside it, and it leaves the lower middle quiet for the button.
- It is 2048 by 1280 pixels. That is more than the menu needs at the game's own 1280 by 800, so the view can drift and come in without showing an edge. And 2048 is the widest picture that every graphics chip must take ([OpenGL ES 3.0, `GL_MAX_TEXTURE_SIZE`](https://docs.gl/es3/glGet)). On a tablet of 2800 by 1840 one pixel of it covers about one and a half of the screen's, so it is a little softer than the game.
- The menu loads it when it is made and lets go of it when it goes, so it takes no memory during the game.
- To take it again after the church or the houses round it have changed, open `tools/take_menu_picture.tscn` in Godot and run that scene alone. If the camera is moved, also change `SPIRE`, `LANTERN` and `GATE` in `menu/menu_view.gd`, which say where those three are in the picture. Two takes are never quite alike, because the clock runs and the leaves move.

## Not done

- Never tried on a real tablet. How long the three steps take there isn't known.
- The game has no name yet, so the menu shows none. Once `application/config/name` in the project settings is something other than "New Game", it is written at the top left.
- No Continue, no settings, and no way back to the menu from the game.
