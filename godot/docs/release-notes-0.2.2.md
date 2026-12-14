# Malton Reborn 0.2.2

## Revive points

- Malton now has **200 outdoor revive points**, two per neighbourhood, marked with “Revive point” graffiti. Existing Malton saves gain missing markers on load and keep their existing graffiti.
- Survivors can create their own revive points by using a spray can to write **“revive point”** outdoors on a block outside the forts. Any capitalization works, and the Tagging skill is optional. NPCs recognize these markers when they discover them.
- Former survivors who become zombies can travel to a marked block and wait outside. NPCs with Lab Experience and a syringe can visit nearby revive points, use DNA evidence to identify former survivors, and revive them.
- Fixed an issue that could leave a revived NPC down until they recovered full AP. They can now stand after the normal revival delay once they can afford the action.

## NPC combat and recovery

- Exhausted NPCs go offline after spending their last AP. They remain vulnerable to human and zombie attackers and take no actions until they return. Survivors sleeping in safe interiors return at **50 AP**. Other exhausted NPCs return at **20 AP**. Saving and loading preserves their recovery progress.
- Active survivors take a moment to react when they first encounter a zombie player and move more slowly nearby. They still flee when threatened and seek shelter when low on AP.

## Classic interface

- Restored the green field report layout, with a wider square-tiled neighbourhood map, raised block nameplates, and Recent Activity beneath the location description.
- Classic keeps its per-action and per-item selectors, inline Speak and Broadcast fields, store-specific mall searches, and inline Scent Death and NecroNet reports.
- Survivor names and zombie counts are easier to read on both the Classic and Modern minimaps.

The full Godot .NET test suite passed, including NPC recovery, save/load, and Classic and Modern interface parity.
