# Cozy Witch Magic

A small Fabric mod for Minecraft **26.2** that adds a cozy witch's spellbook. It uses vanilla textures and sounds.

## The Spellbook

Craft it from a **book, an amethyst shard and lapis lazuli** (shapeless). You can also find it in the Tools & Utilities creative tab.

- **Right-click** to cast the spell the book is open to.
- **Sneak + right-click** to turn to the next spell.

| Spell | What it does | Rest time |
|---|---|---|
| Rain Circle | A little rain cloud over where you look (5-block radius, 7 s). It puts out fires, waters farmland, helps crops grow and stings endermen and blazes. | 5 s |
| Fire Wall | A line of fire races 12 blocks out in front of you and dies down after 8 s. | 4 s |
| Bloom | Plants around you grow, a few flowers sprout and you heal 2 hearts. | 3 s |
| Gust | A puff of wind pushes every creature near you away. | 2 s |
| Featherstep | Hop forward on the wind and drift down slowly. | 1.5 s |
| Call Familiar | A friendly cat appears, already tamed to you. | 60 s |

## Installing on Android with Zalith Launcher 2

1. In Zalith, create a **Minecraft 26.2** game with **Fabric**, and add **Fabric API** to it.
2. Download `cozy-witch-magic-x.y.z.jar` from the latest release.
3. Add the jar to that game's mods.

## Building

You need Java 25. Run `./gradlew build`, and the jar appears in `build/libs/`. Each push to `main` is built by GitHub Actions and published as the `latest` release.
