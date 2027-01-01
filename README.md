<p align="center"><img src="assets/cover.png" width="200" alt="A watchful eye above a campfire"></p>

# Pure Spectator · 纯观战

**[Subscribe on Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3864144182)** · [简体中文](README.zh-CN.md) · [Report a bug or request a feature](https://github.com/Red-noblue/DST-PureSpectator/issues/new/choose) · [Contribute](CONTRIBUTING.md)

**0.8.1 development build · Beta** (`0.8.1-dev.1`) · [Roadmap and input design (Chinese)](docs/roadmap.md)

**Already subscribed?** Keep the same Workshop item. Back up the world first. Update the host and all clients together. On a dedicated server, update and restart both the surface and the caves.

Watch your friends fight Dragonfly or sail out to sea in **Don’t Starve Together** without dying first. Follow a teammate, find your own camera angle, or stay on shore and watch the boat come in. When you exit, you return to your starting point. If it’s no longer safe, the server looks for land nearby.

## Your first session

**Hosting?** Subscribe and enable Pure Spectator under **Server Mods**. Everyone loads the same Workshop item. No separate client mod or Global Positions required. Admins grant access by default. If everyone is happy to be watched, set **Access** to **Everyone**.

The in-game panel uses Chinese labels. Here’s what to click.

1. Stand on safe ground, out of combat. Put away your light and clear your cursor.
2. Press **Tab → 观战面板** or type `/obpanel` in chat. Click **跟随** under a friend’s name. Each page lists up to six teammates. Search appears above six eligible players. Favourites come first when you reopen the panel. If there are several tabs, choose **我的观战**.
3. Choose **退出观战** on the toolbar to return. The same button is available in the spectator panel if the toolbar is hidden.

## Find your angle

| To… | Try this |
| --- | --- |
| Watch a fight from the side | Use your movement keys to roam if allowed. Rotate and zoom as usual. Select **恢复跟随** to catch up. |
| Record without the inventory bar | Choose **电影模式** to hide inventory, personal stats and crafting. Chat and names stay visible. Move the pointer to the top edge and choose **标准界面** to switch back. |
| Make room on screen | Click or drag **移位** to dock the standard toolbar at the top or bottom. The toolbar stays put as chat messages appear and fade. The game remembers your choice. Tap **收起** to collapse it. |
| Check a teammate’s health | Ask the host to enable **Target stats**, then select **目标状态** while following. Sharing defaults to off. Hosts can share health alone or include hunger and sanity. A red exclamation mark appears at 30% health or below. |
| Watch at night | **原生视野** follows the target’s night vision or uses local lighting while roaming. **完全视野** brightens the scene independently. Leaving restores any personal night vision still in effect. |
| Adjust brightness or slow the camera | Open **设置** to change brightness in Full vision (default 80%) or set roaming speed to 10–100% of the server limit. Choose **全速** to reset speed. |
| Keep character state | Spectating pauses existing night vision fruit, warming and cooling meals, standard food buffs, Woodie’s form meter and Wanda’s aging, pending damage and healing. They resume on exit. |

### Creatures, boats and saved viewpoints

Choose **生物与船** to browse on-screen creatures and boats within 20 units, nearest first. Movement changes the framing without controlling the creature. Boat tracking requires ocean movement.

Switching between camp and the docks? With roaming and teleport enabled, select **机位** in free view to save up to three viewpoints. They clear when you exit and never change your return point.

## If something feels stuck

**A friend is missing from the list.** You both need to be on the same shard. You can’t follow someone into the caves from the surface. If your target leaves, the camera may stay behind in free view. Choose **退出观战** to regain control of your character.

**You have permission but can’t start.** Stand on safe ground, finish combat, put away light sources and clear your cursor. Followers, hound warnings and certain arenas can also block spectating. If Resume Follow doesn’t respond after several quick switches, wait a moment and try again.

**What happens to your inventory?** Items you brought into spectator mode keep their warmth, freshness, fuel and durability under normal use while you hold them. World time and your personal survival clock keep running. New, refreshed or custom effects may keep ticking. Removed effects stay removed.

**What happens to your character?** The server hides and moves your character to load the scene around the camera. Normal hunger drain and character controls pause. You still use a player slot and can wake nearby areas. Other mods may share your position or map. Restart any ActionQueue RB3 queue or Auto Walking route after you exit.

<details>
<summary>Optional shortcuts and mod conflicts</summary>

Movement, rotation and zoom use your game settings. The shortcuts below start off. Enable them in **观战面板** for this session. Stick with the buttons if you already use Shift for queued actions or the arrow keys with Aerial View.

When enabled, **Shift + ↑** is the only spectator shortcut active both in normal play and while spectating. Entering spectator mode may stop queued actions and automatic walking. Start those tasks again manually after exiting.

| Shortcut | Action |
| --- | --- |
| Shift + ↑ | Start or stop spectating |
| Shift + ← / → | Switch players |
| Shift + Space | Resume following |
| Shift + F | Select a supported target under the pointer |

</details>

<details>
<summary>Permissions for hosts and moderators</summary>

Spectator managers can grant or revoke access and stop a regular player’s session. Only game admins can appoint managers or save settings. Temporary grants expire on disconnect or shard change. Persistent grants, appointments and settings roll back with the shard save. Lowering the spectator cap only affects new sessions.

</details>

## Installation and updates

Windows is the primary test platform. On macOS, use the Workshop. Back up your world and update and restart all shards together. For manual installs, use the same version on the server and every client. Disable duplicate Workshop copies.

[Dedicated servers](docs/hosting.md) · [Download](https://github.com/Red-noblue/DST-PureSpectator/releases/tag/v0.8.1-dev.1) · [Changelog](CHANGELOG.md) · [HUD test notes in Chinese](docs/immersive-080.md) · [MIT license](LICENSE)
