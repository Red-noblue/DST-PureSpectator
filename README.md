<p align="center"><img src="assets/cover.png" width="144" alt="A watchful eye above a campfire"></p>

# Pure Spectator · 纯观战

[Subscribe on Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3864144182) · [简体中文](README.zh-CN.md) · [Changelog](CHANGELOG.md) · Public beta `0.8.1-dev.1`

**What if Don't Starve Together had a spectator mode?**

You're cooking back at camp when a friend starts fighting Dragonfly. By the time you get there, you might have missed the whole fight.

With Pure Spectator, pick your friend from the player list and watch how they dodge. Move the camera to get a better angle, then leave spectator mode to go back to camp. You don't have to become a ghost first, and dinner keeps cooking while you watch.

## Watch a friend

The host subscribes and enables Pure Spectator under **Server Mods**. Everyone loads the same mod. You don't need a separate client mod or Global Positions. Admins grant access by default. If friends want to watch each other, the host can set **Access** to **Everyone**.

The in-game buttons are in Chinese. Here's what to look for.

1. Stand on safe ground, out of combat. Put away your light and clear any item from your cursor.
2. Press **Tab → 观战面板** (spectator panel), or type `/obpanel` in chat. Pick a teammate and click **跟随** (follow). If there are several tabs, choose **我的观战**.
3. Click **退出观战** (exit) to return to your starting point. If the toolbar is hidden, you can also exit from the panel. If your starting point is unsafe, the server looks for land nearby.

## Find your angle

| What you'd like to do | What to click |
| --- | --- |
| Watch a fight from the side | If the host allows roaming, use your movement keys to leave follow mode. Rotate and zoom as usual. Click **恢复跟随** to catch up. |
| Find a friend again | Click **收藏** to save a favourite. Next time you open the panel, favourites come first, then up to three recent targets from this session. Each page fits six players. **搜索** (search) appears when more than six players are available to follow. |
| Record a clean shot | **电影模式** (cinema) hides inventory, crafting and your status meters. Chat and names stay visible. Move the pointer to the top edge and click **标准界面** to switch back. |
| See at night | **原生视野** follows a teammate's night vision or uses local lighting while roaming. Click it for **完全视野** (full vision) and adjust brightness in **设置**. When you exit, your own night vision resumes if it's still active. |
| Check a friend's health | If the host enables **Target stats**, follow a player in standard mode and click **目标状态**. The host can share health alone or add hunger and sanity. A red exclamation mark appears at 30% health or below. |
| Move the toolbar out of the way | In standard mode, click or drag **移位** to dock at the top or bottom. The game remembers your choice. Click **收起** to collapse it. |

<details>
<summary>Follow a boat or set up a shot from the dock</summary>

The host needs to allow roaming and teleporting. Boat tracking also needs ocean movement. Expand the toolbar and click **生物与船**. The list shows supported targets on screen within 20 units of your viewing position, nearest first, three per page. You can follow Rabbits, Beefalo, Chester, Glommer, Dragonfly and wooden boats.

For example, **兔子 右 6** means a rabbit about six units to your right. Use movement keys to frame the shot without steering the creature. Click **解除跟随** to stop tracking. If the list is empty, move closer and click **重新查找** to look again.

To switch between camp and the docks, click **机位** in free view. You can save three viewpoints. They clear when you exit and never change your return point.

</details>

## If something feels stuck

**I have permission but can't start.** Check the message on screen. Followers, hound warnings, combat and certain boss abilities can block spectating. If **恢复跟随** doesn't respond after several quick switches, wait a moment and try again.

**I can't find a friend.** You both need to be on the surface or both in the caves. If your target leaves, the camera may stay behind in free view. Click **退出观战** to regain control of your character.

**Where did Settings go?** Expand the toolbar. If you're watching a teammate's stats, click **收起状态** to bring back **设置** (settings). Full vision starts at 80% brightness. Set roaming speed from 10% to 100% of the server limit, or click **全速** to reset it.

<details>
<summary>What happens to my character and inventory?</summary>

The game hides your character and moves it with the camera to load the scene. Your controls and normal hunger drain pause. World time and your survival days keep ticking. You still occupy a player slot and may wake nearby areas. Other mods may share your position or map.

Hot food you brought with you stays warm while you hold it. Normal spoilage, fuel use and wear pause. Timers for night vision fruit, warming or cooling meals and other supported food buffs resume on exit. Woodie's form meter and Wanda's age, pending damage and healing also pause. New, refreshed or custom effects may keep ticking. Removed effects stay removed. [Details and exceptions in Chinese](docs/vision-layers.md#角色状态冻结专项)

</details>

<details>
<summary>Optional shortcuts and other mods</summary>

Movement, rotation and zoom use your game settings. Shift shortcuts are off by default. Enable them in **我的观战** for this session. Only Shift + ↑ works both inside and outside spectator mode.

| Shortcut | Action |
| --- | --- |
| Shift + ↑ | Start or stop spectating |
| Shift + ← / → | Switch players |
| Shift + Space | Resume following |
| Shift + F | Select a supported target under the pointer |

Use the buttons if you already use Shift for queued actions or the arrow keys with Aerial View. Entering spectator mode interrupts ActionQueue RB3 queues and Auto Walking routes. Start those tasks again after exiting. [Client mod tests](docs/compatibility-070.md) · [Server mod tests](docs/workshop-compatibility.md) (in Chinese)

</details>

<details>
<summary>How do I grant access?</summary>

With default settings, an admin opens **观战面板 → 权限管理**, selects a player and chooses **临时授权** (temporary) or **长期授权** (persistent). Temporary grants expire on disconnect, shard transfer or restart. Persistent grants, appointments and settings roll back with the shard save.

Spectator managers can grant and revoke access and stop a regular player's session. Only game admins can appoint or remove managers and save settings. Lowering the spectator cap only affects new sessions. Target stats are off by default.

</details>

## Installation and feedback

We test primarily on Windows and recommend the Workshop on macOS too. For manual installs, download the [PureSpectatorServer ZIP](https://github.com/Red-noblue/DST-PureSpectator/releases/tag/v0.8.1-dev.1). Use the same version on the server and all clients, with only one copy enabled. [Dedicated server setup and rollback](docs/hosting.md)

Share an [idea on Steam](https://steamcommunity.com/workshop/filedetails/discussion/3864144182/613217072871539629/), [report a bug or mod conflict](https://steamcommunity.com/workshop/filedetails/discussion/3864144182/613217072871539602/) or [open a GitHub issue](https://github.com/Red-noblue/DST-PureSpectator/issues/new/choose). For a bug, tell us what you clicked, what happened and which other mods were running.

[Roadmap in Chinese](docs/roadmap.md) · [HUD tests in Chinese](docs/immersive-080.md) · [Contribute](CONTRIBUTING.md) · [MIT license](LICENSE)
