# Dedicated servers · 专服设置

Add [Pure Spectator](https://steamcommunity.com/sharedfiles/filedetails/?id=3864144182) by Workshop ID `3864144182` in your hosting panel and enable it on every shard. The default access mode requires an admin to grant permission. For a manual server setup using the Workshop, add this line to `mods/dedicated_server_mods_setup.lua`.

在托管面板里按工坊 ID `3864144182` 添加[纯观战](https://steamcommunity.com/sharedfiles/filedetails/?id=3864144182)，在地表和已启用的洞穴分片上打开模组。默认由管理员授权。手动配置工坊下载时，在 `mods/dedicated_server_mods_setup.lua` 中追加一行。

```lua
ServerModSetup("3864144182")
```

Merge this entry into the existing return table of each shard's `modoverrides.lua` (Master and Caves if enabled). Keep other entries.

请将下列配置合并到地表及洞穴分片现有的 `modoverrides.lua` 返回表中，保留其他模组。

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

For temporary or persistent access, open Tab → 观战面板 → 权限管理 and select a player. Choose 临时授权 (temporary), 长期授权 (persistent) or 撤销授权 (revoke). In chat, `/oballow <userID>` grants temporary access and `/obdeny <userID>` revokes access. Revocation ends active viewing. Temporary grants expire on disconnect, shard transfer or restart. Saved settings and roles are shard-local and roll back with the world.

管理员按 Tab 打开「观战面板 → 权限管理」，选中同分片的玩家，选择「临时授权」「长期授权」或「撤销授权」。聊天命令 `/oballow <userID>` 可临时授权，`/obdeny <userID>` 可撤销授权。撤销立即结束观战。临时授权在离线、切换分片或重启后失效。设置和长期权限按分片保存并随世界回档。无需把观战者设为服务器管理员。

Hosted games and dedicated servers share eight settings. A native admin can restore the current shard’s launch settings without removing grants or managers. The default view uses the game’s own lighting.

建房和专服共用八项设置。原生管理员可以恢复本分片的开服设置，保留授权和管理员身份。默认使用原生视野，观战者可单独调整取景亮度和自由移动速度。

| Key | Effect · 作用 |
| --- | --- |
| roam | Free movement · 自由移动 |
| ocean | Sea access subject to platform and arena restrictions · 海上移动，仍受船只及场地限制 |
| jump | Jump to a player in free mode · 自由观战时传送到目标 |
| vitals | Target stats · `"off"` hidden by default / 默认关闭，`"health"` health only / 仅生命，`"full"` health, hunger and sanity / 生命、饥饿和理智。 |
| notify | Notify the target · 被观战通知 |
| limit | 0 = unlimited · 不限人数。1 / 2 / 3 / 4 / 5 / 6 / 8 / 10 / 12 / 16 / 32 |

Only values differing from launch settings are saved per shard. A missing field inherits the next launch value. A saved false remains false. Confirm Restore in Server Settings to clear overrides immediately. Players who lose access return to normal play.

分片只保存与开服配置不同的字段。旧存档缺少的字段继承新开服值，已保存的 false 保持关闭。在「服务器设置」中确认「恢复开服设置」后立即清除本分片规则覆盖，失去资格的观战者会退出观战。

Set `vitals` per shard. All players allowed to follow a teammate can see the enabled stats. Tell players what you share.

各分片分别设置 `vitals`，对所有获准跟随的观战者生效。请提前告知玩家哪些数值会共享。

## Updates and rollback · 升级与回退

Keep the same Workshop ID. For a manual installation, use the [matching server package](https://github.com/Red-noblue/DST-PureSpectator/releases/tag/v0.8.1-dev.1). Enable only one copy. Stop the shards, back up the cluster and keep the previous mod files. Update the server and clients to the same version and restart the shards together. To roll back, restore the matching cluster and mod files on all shards and use the corresponding client version. Restoring a backup returns the world to that point in time.

工坊版沿用原 ID。手动安装请选[对应版本的安装包](https://github.com/Red-noblue/DST-PureSpectator/releases/tag/v0.8.1-dev.1)，避免与工坊版同时启用。停服后备份整个集群，保留旧版模组。地表、洞穴和客户端使用同一版本，一起重启各分片。如需恢复旧档，请使用同一时间点的完整集群备份和配套模组，客户端也要使用对应版本。恢复备份会退回当时的世界进度。

## Local testing · 本地测试

To test from source, skip the Workshop download and copy [server](../server) to `mods/PureSpectatorServer` on the server and each test client. Replace the key above with `["PureSpectatorServer"]`. Enable only one copy.

如需从源码测试，跳过工坊下载，在服务器和每位测试玩家的游戏目录中将 [server](../server) 复制为 `mods/PureSpectatorServer`，将上面的配置键改为 `["PureSpectatorServer"]`。请勿同时启用本地版和工坊版。

### Upgrading a test world from 0.6.0 / 从 0.6.0 升级测试世界

Version 0.6.0 read just `admins` and `speed` at launch. Version 0.7.0 added `roam`, `ocean`, `jump`, `notify` and `limit`. Version 0.8.0 added `vitals`.

0.6.0 开服时只读取 `admins` 和 `speed`。0.7.0 新增 `roam`、`ocean`、`jump`、`notify` 和 `limit`。0.8.0 再增加 `vitals`，共八项。

Test on a separate copy with distinct ports. Follow the upgrade procedure above. Before inviting players, check each shard’s access mode, movement rules, speed, spectator limit and managers. Missing fields inherit launch settings. Only boolean `true` entries keyed by a nonempty user ID restore saved grants and manager roles.

按上面的升级步骤在独立端口的副本上测试。邀请玩家前分别检查各分片的准入、移动、速度、观战上限和管理员。旧档缺失字段继承开服设置。仅恢复以非空用户 ID 为键、值为布尔型 `true` 的长期授权与观战管理员身份。
