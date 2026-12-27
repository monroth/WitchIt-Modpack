# Witch It+ mods

A mod source for the [Witch It+ launcher](https://github.com/monroth/WitchIt-Plus).
`witchit-mods.json` lists the mods and their versions; each version is a release `<id>-v<version>`.

## Mods

They need the base libraries of [WitchIt-Core](https://github.com/monroth/WitchIt-Core) (Core, UIKit, Map markers, WorldKit, MapKit, RulesKit); the launcher installs them too.

| Mod | What it does |
|---|---|
| Fill a Pot+ | More Fill a Pot: new maps, Creative compatibility, new features and vanilla bug fixes. |
| Match Rules++ | Extra match rules beside the game's own, easy sharing of rules, and yes, bug fixes too. |
| World edits | Hidden scenery, teleporters and map geometry of custom maps. |
| Witch respawns | Library: where witches come back after they die, and how many times. Adds the respawn point marker to the map editor. |
| Editor tweaks | A tool to actually hide scenery in Creative, for World edits. |
| Map sync | A custom map reaches the players joining it whole and at once. Only the host needs it. |
| Main menu | Choose the background and the music of the main menu. Only you see and hear it. |
| Pause | The host pauses and resumes the round timer. |
| WindowKit | Library of the Creative tools' windows: if you want extra UI for your Creative tools, it is right here. |
| EffectKit | Library of effects: particles, streams toward targets, colours of objects. |

## Making your own source

See [WitchIt-Core](https://github.com/monroth/WitchIt-Core#making-your-own-source).

## Source

The source of these mods is in [`source/`](source); the base libraries' and the UE4SS build's are in [WitchIt-Core](https://github.com/monroth/WitchIt-Core).
