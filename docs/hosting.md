# Dedicated servers · 专服设置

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
    configuration_options = { admins = "grant", speed = 10 },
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

## Local testing · 本地测试

To test from source, skip the Workshop download and copy [server](../server) to `mods/PureSpectatorServer` on the server and each test client. Replace the key above with `["PureSpectatorServer"]`. Enable only one copy.

如需从源码测试，跳过工坊下载，在服务器和每位测试玩家的游戏目录中将 [server](../server) 复制为 `mods/PureSpectatorServer`，将上面的配置键改为 `["PureSpectatorServer"]`。请勿同时启用本地版和工坊版。
