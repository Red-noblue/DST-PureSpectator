<p align="center"><img src="assets/cover.png" width="200" alt="A watchful eye above a campfire"></p>

# Pure Spectator · 纯观战

[简体中文](README.zh-CN.md) · [Report a bug or request a feature](https://github.com/Red-noblue/DST-PureSpectator/issues/new/choose) · [Contribute](CONTRIBUTING.md)

Watch a teammate sail, explore or fight a boss in **Don't Starve Together** while your character stays alive. Follow a player on the same shard, move freely, then return to your starting point.

**0.5.0 beta · source build.** The Steam Workshop item is pending. The host enables one mod containing both the server logic and camera controls. No separate client mod or Global Positions dependency.

## Try it in a test world

Back up your world. Copy the [server](server) folder as `mods/PureSpectatorServer` on the host and each test client. Enable the server mod. For a dedicated server, see [host settings](docs/hosting.md).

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
