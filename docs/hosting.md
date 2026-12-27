# Dedicated servers · 专服设置

The Workshop item has not been published. Install the same source build on the server and all test clients. Copy the contents of `server/` into `mods/PureSpectatorServer/`. Back up the cluster first.

工坊条目尚未发布。先备份世界，服务器及每台测试客户端都要安装同一版本。确认 `mods/PureSpectatorServer/modinfo.lua` 直接位于该目录内。

Merge this entry into the existing return table of each shard's `modoverrides.lua` (Master and Caves if enabled). Keep other entries. Restart the shards together.

请将下列配置合并到地表及洞穴分片现有的 `modoverrides.lua` 返回表中，保留其他模组，随后一起重启分片。

```lua
["PureSpectatorServer"] = {
    enabled = true,
    configuration_options = { admins = "grant", speed = 10 },
},
```

| admins | Access · 观战权限 |
| --- | --- |
| `"grant"` | Admins and invited players · 管理员和被授权者，默认 |
| `true` | Admins only · 仅管理员 |
| `false` | Everyone · 所有人 |

Roaming speed · 自由移动速度可选 6、10 或 15，默认 10。

Use Tab → player actions → Grant or Revoke. Chat alternatives are `/oballow <userID>` and `/obdeny <userID>`. Revocation ends active viewing. Grants expire on disconnect, shard transfer or restart.

管理员按 Tab 选择同分片玩家，通过玩家操作菜单授予或撤销观战。撤销立即结束观战。离线、切换分片或重启后需重新授权。无需把观战者设为服务器管理员。
