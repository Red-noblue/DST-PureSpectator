<p align="center"><img src="assets/cover.png" width="200" alt="A watchful eye above a campfire"></p>

# Pure Spectator · 纯观战

**[Subscribe on Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3864144182)** · [简体中文](README.zh-CN.md) · [Report a bug or request a feature](https://github.com/Red-noblue/DST-PureSpectator/issues/new/choose) · [Contribute](CONTRIBUTING.md)

Watch a teammate sail, explore or fight a boss in **Don't Starve Together** while your character stays alive. Follow a player on the same shard, move freely, then return to your starting point.

**Platform support** · Development and testing prioritize Windows clients. For macOS, use the Steam Workshop release. We do not maintain a separate installation workflow for local Mac development builds.

**[0.8.0-beta.1 Beta](https://github.com/Red-noblue/DST-PureSpectator/releases/tag/v0.8.0-beta.1)** · Back up the world before upgrading. Update and restart all shards together.

Open the panel with Tab or `/obpanel`. Pick a same-shard target or roam solo. Jumping in free mode keeps you in free mode. Resume follow to stay with a target. The compact HUD supports switching, collapsing and exiting.

Spectator managers can stop ordinary sessions and manage access. Only native admins can appoint managers or save settings. Temporary access ends on disconnect or shard change. Persistent grants, managers and settings follow each shard’s world saves and rollbacks. Lowering capacity only affects new sessions.

The host enables one server mod with built-in camera controls. No separate client mod or Global Positions dependency.

### 0.8.0 · Cinematic spectating

Cinema hides inventory, personal status and crafting. Move the pointer to the top edge to reveal the toolbar. Drag the standard toolbar between the top and bottom docks. Hosts can opt into sharing health or all three vitals. Target stats are off by default. Health at or below 30% gets a silent warning.

[Details in Chinese](docs/immersive-080.md) · [Hosting](docs/hosting.md) · [Previous version and rollback](docs/rc1-070.md)

Use the same five files from `server/` on each test node. Back up the world before switching builds. A mod that replaces a map publisher can end a session. If the original landing point becomes unsafe, the server looks for nearby land. [Test notes and limitations](docs/acceptance-070.md)

Hosting and dedicated servers share eight settings. A native admin can restore the current shard’s launch settings without removing grants or managers. The default view uses the game’s own lighting.

In free mode, use the floating bar to save, recall or overwrite up to three positions. Both roaming and jumping must be enabled. Exiting clears all slots.

Open the native scoreboard (default Tab) or use `/obpanel`. Movement, rotation and zoom follow your game controls. The Shift shortcuts listed below start **off** by default. Enable them for this world session from the personal panel if needed. Leave them off when another mod uses Shift or arrow keys.

Use the target picker on the floating bar to follow a creature or wooden boat. Each page shows up to three candidates with screen side and approximate distance. Reopen to refresh. Moving changes your view without steering the creature. Use Resume Follow to return to the original player if available. Optional Shift+F selects under the pointer. Boat tracking requires ocean travel and keeps the observer off the deck. Use the nearby target button to select the closest supported on-screen candidate within 20 units. The night button cycles through off, automatic, and always on. Automatic mode samples light twice per second. These experimental features still need multiplayer validation.

When spectating starts, the mod interrupts active ActionQueue RB3 jobs and selections and Auto Walking routes on your client. Exit spectator mode and start a new task to continue. Cancelled work is not replayed. Neither mod is required.

```lua
configuration_options = {
    admins = "grant", roam = true, ocean = true, jump = true,
    speed = 10, limit = 0, notify = false,
},
```

![Server settings with example values, shown in Chinese](assets/settings-060.png)

## Get started

Back up your world. Subscribe using the link above, then enable **Pure Spectator** under Server Mods when hosting. For dedicated servers, see [host settings](docs/hosting.md).

By default an admin grants access from the Tab player menu. Start alive on land. Following requires a player on the same shard. Put away light sources and leave combat first. Chat and menus can intercept keys.

**Default controls** (Shift combinations require opt-in)

| Keys | Action |
| --- | --- |
| Shift + ↑ | Start watching or return to the starting point |
| Shift + ← / → | Switch players |
| WASD | Leave follow mode and roam |
| Shift + Space | Return to the selected player and follow |
| Shift + F | Select a supported target under the pointer |
| Q / E | Rotate the camera |

## What changes in the world?

The server moves your hidden character near the target so the game can stream nearby entities. Normal hunger drain pauses and character controls are disabled. Followers, lights and hound warnings can prevent or end a session. Some arenas are off limits. Observers still occupy player slots and may wake areas or interact with other mods. Tell players before enabling access.

A game client and an isolated server with an AI target covered panel use, teleportation, sailing, sinking and return. Two scripted game clients tested reconnects and 3,610 seconds of continuous following. One rapid resume timed out. If still roaming, wait briefly and retry or exit. Full boss encounters and manual multiplayer testing are still pending. [Test checklist](CONTRIBUTING.md).

[Changelog](CHANGELOG.md) · [MIT license](LICENSE) · Community project by Red-noblue. Game files are not included.
