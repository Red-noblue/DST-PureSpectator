# Dedicated servers · 专服设置

**0.8.1-dev.1 · Beta** — [Download the matching server package](https://github.com/Red-noblue/DST-PureSpectator/releases/tag/v0.8.1-dev.1). Stop the shards, back up the cluster, then update all shards and clients together. Keep the Workshop ID and existing permissions. Do not load a manual copy alongside the Workshop copy.

**升级和回退**　先停服并备份世界。保留原工坊 ID 和授权，地表、洞穴及客户端使用同一版本。不要同时加载手动安装包与工坊版。需要回退时，请为所有参与方换回同一套旧版文件，保留更新前的世界备份。

Version 0.6.0 reads only admins and speed at startup. 工坊 0.6.0 仅直接读取 admins 和 speed 两项开服参数，其余五项从 0.7.0 起支持。

Back up the cluster. In a hosting panel, add [Pure Spectator](https://steamcommunity.com/sharedfiles/filedetails/?id=3864144182) by Workshop ID `3864144182` and enable it on every shard. For manual setup, add this line to `mods/dedicated_server_mods_setup.lua`.

先备份世界。使用托管面板时，添加[纯观战](https://steamcommunity.com/sharedfiles/filedetails/?id=3864144182)的工坊 ID `3864144182`，在每个分片启用。手动配置时，在 `mods/dedicated_server_mods_setup.lua` 中追加以下一行。

```lua
ServerModSetup("3864144182")
```

Merge this entry into the existing return table of each shard's `modoverrides.lua` (Master and Caves if enabled). Keep other entries. Restart the shards together.

请将下列配置合并到地表及洞穴分片现有的 `modoverrides.lua` 返回表中，保留其他模组，随后一起重启分片。

```lua
["workshop-3864144182"] = {
    enabled = true,
    configuration_options = {
        admins = "grant", roam = true, ocean = true, jump = true,
        speed = 10, limit = 0, notify = false, vitals = "off",
    },
},
```

| admins | Access · 观战权限 |
| --- | --- |
| `"grant"` | Admins and invited players · 管理员和被授权者，默认 |
| `true` | Admins only · 仅管理员 |
| `false` | Everyone · 所有人 |

Roaming speed · 自由移动速度可选 6、10 或 15，默认 10。

Use Tab → player actions → Grant or Revoke. Chat alternatives are `/oballow <userID>` and `/obdeny <userID>`. Revocation ends active viewing. Temporary grants expire on disconnect, shard transfer or restart. Use the permissions tab for persistent grants. Saved settings and roles are shard-local and roll back with the world.

管理员按 Tab 选择同分片玩家，通过玩家操作菜单授予或撤销观战。撤销立即结束观战。临时授权在离线、切换分片或重启后失效。在权限管理页可长期授权，设置和长期权限按分片保存并随世界回档。无需把观战者设为服务器管理员。

Hosted games and dedicated servers share eight settings. A native admin can restore the current shard’s launch settings without removing grants or managers. The default view uses the game’s own lighting.

建房和专服共用八项设置。原生管理员可以恢复本分片的开服设置，保留授权和管理员身份。默认使用原生视野，观战者可单独调整取景亮度和自由移动速度。

| Key | Effect · 作用 |
| --- | --- |
| roam | Free movement · 自由移动 |
| ocean | Sea access subject to platform and arena restrictions · 海上移动，仍受船只及场地限制 |
| jump | Jump to a player in free mode · 自由观战时传送到目标 |
| vitals | 默认 `"off"`，`"health"` 仅生命，`"full"` 生命、饥饿、理智。对所有获准跟随的观战者生效。 |
| notify | Notify the target · 被观战通知 |
| limit | 0 = unlimited · 不限人数。1 / 2 / 3 / 4 / 5 / 6 / 8 / 10 / 12 / 16 / 32 |

Only values differing from launch settings are saved per shard. A missing field inherits the next launch value. A saved false remains false. Confirm Restore in Server Settings to clear overrides immediately. Players who lose access return to normal play.

分片只保存与开服配置不同的字段。旧存档缺少的字段继承新开服值，已保存的 false 保持关闭。在「服务器设置」中确认「恢复开服设置」后立即清除本分片规则覆盖，失去资格的观战者会退出观战。

## Local testing · 本地测试

To test from source, skip the Workshop download and copy [server](../server) to `mods/PureSpectatorServer` on the server and each test client. Replace the key above with `["PureSpectatorServer"]`. Enable only one copy.

如需从源码测试，跳过工坊下载，在服务器和每位测试玩家的游戏目录中将 [server](../server) 复制为 `mods/PureSpectatorServer`，将上面的配置键改为 `["PureSpectatorServer"]`。请勿同时启用本地版和工坊版。

### Upgrading a test world from 0.6.0 / 从 0.6.0 升级测试世界

1. Stop both shards and back up the entire cluster. Keep a matching copy of the old mod. Test on a separate copy with distinct ports.
2. Upgrade both shards together. Check each shard's access mode, movement rules, speed, spectator limit, and managers before inviting players. Missing fields inherit launch settings. Only boolean `true` entries keyed by a nonempty user ID restore saved grants and manager roles.
3. To roll back, stop both shards and restore the matching cluster backup and mod together. Avoid mixing surface and cave snapshots from different points in time.

1. 停止地表和洞穴，备份整个集群与对应版本的模组。在使用独立端口的副本上试升级。
2. 两个分片一起升级。邀请玩家前分别检查准入、移动、速度、观战上限和管理员。旧档缺失字段继承开服设置。仅恢复以非空用户 ID 为键、值为布尔型 `true` 的长期授权与观战管理员身份。
3. 回退前停止两个分片，同时恢复配套的集群备份与模组。避免混用不同时间点的地表和洞穴存档。

## 0.8.0 · Target stats / 目标状态

Set `vitals` in each shard’s `configuration_options`. Use `"off"` (default), `"health"` or `"full"`. Tell players which stats are shared.

在各分片的 `configuration_options` 中设置 `vitals`。默认 `"off"` 关闭，`"health"` 仅生命，`"full"` 开放生命、饥饿和理智。请提前告知玩家。
