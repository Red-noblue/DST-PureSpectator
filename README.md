<p align="center"><img src="assets/cover.png" width="200" alt="A watchful eye above a campfire"></p>

# Pure Spectator · 纯观战

**[Subscribe on Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3864144182)** · [简体中文](README.zh-CN.md) · [Report a bug or request a feature](https://github.com/Red-noblue/DST-PureSpectator/issues/new/choose) · [Contribute](CONTRIBUTING.md)

Watch a teammate sail, explore or fight a boss in **Don't Starve Together** while your character stays alive. Follow a player on the same shard, move freely, then return to your starting point.

**Development build 0.6.0 (unreleased)** · Workshop users still receive 0.5.0. Use matching local copies of the server directory in a separate test world with the Workshop version disabled.

Open the panel with Tab or `/obpanel`. Pick a same-shard target or roam solo. Jumping in free mode keeps you in free mode. Resume follow to stay with a target. The compact HUD supports switching, collapsing and exiting.

Spectator managers can stop ordinary sessions and manage access. Only native admins can appoint managers or save settings. Temporary access ends on disconnect or shard change. Persistent grants, managers and settings follow each shard’s world saves and rollbacks. Lowering capacity only affects new sessions.

**0.5.0 Beta.** The host enables one server mod with built-in camera controls. No separate client mod or Global Positions dependency.

## Get started

Back up your world. Subscribe using the link above, then enable **Pure Spectator** under Server Mods when hosting. For dedicated servers, see [host settings](docs/hosting.md).

By default an admin grants access from the Tab player menu. Start alive on land with another player on the same shard. Put away light sources and leave combat first. Chat and menus can intercept keys.

| Keys | Action |
| --- | --- |
| Shift + ↑ | Start watching or return to the starting point |
| Shift + ← / → | Switch players |
| WASD | Leave follow mode and roam |
| Shift + Space | Return to the selected player and follow |
| Q / E | Rotate the camera |

## What changes in the world?

The server moves your hidden character near the target so the game can stream nearby entities. Normal hunger drain pauses and character controls are disabled. Followers, lights and hound warnings can prevent or end a session. Some arenas are off limits. Observers still occupy player slots and may wake areas or interact with other mods. Tell players before enabling access.

Lua tests and an isolated dedicated server with temporary characters covered movement, restoration and menu registration. Live multiplayer visuals, click-through permissions, reconnects and boss encounters still need testing. [See the test checklist](CONTRIBUTING.md).

[Changelog](CHANGELOG.md) · [MIT license](LICENSE) · Community project by Red-noblue. Game files are not included.
