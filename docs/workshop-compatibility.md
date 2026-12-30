# 热门服务端模组共存测试

用两组常见组合检查同一台专服上能否正常观战。A 组覆盖定位、装备、血条、拾取和掉落。B 组换用另一套定位、装备与提示模组，加入堆叠、木牌和防卡功能。同类替代品分开加载，降低重复修改同一组件的干扰。

订阅与收藏取自 2026-12-30 的 [Steam 工坊公开详情接口](https://api.steampowered.com/ISteamRemoteStorage/GetPublishedFileDetails/v1/)。它们反映累计受欢迎程度，无法给出活跃玩家数或正在使用的服务器数。按订阅量优先，兼顾实际进服场景和本地可用版本。清单不代表全工坊排名。

| 组 | 工坊条目 | 测试版本 | 订阅 | 收藏 |
|---|---|---|---:|---:|
| A | [Global Positions](https://steamcommunity.com/sharedfiles/filedetails/?id=378160973) | 1.7.6 | 8,699,100 | 255,161 |
| A | [Simple Health Bar DST](https://steamcommunity.com/sharedfiles/filedetails/?id=1207269058) | 2.16 | 5,407,576 | 166,148 |
| A | [Extra Equip Slots](https://steamcommunity.com/sharedfiles/filedetails/?id=375850593) | 1.8.0 | 3,953,397 | 124,972 |
| A | [Epic Healthbar](https://steamcommunity.com/sharedfiles/filedetails/?id=1185229307) | 105 | 3,815,224 | 120,263 |
| A | [Don't Drop Everything](https://steamcommunity.com/sharedfiles/filedetails/?id=661253977) | 2020-08-10 11:15 | 3,055,261 | 101,620 |
| A | [Show Me(New)](https://steamcommunity.com/sharedfiles/filedetails/?id=2287303119) | 1.0.0 | 2,908,645 | 94,706 |
| A | [Quick Pick](https://steamcommunity.com/sharedfiles/filedetails/?id=501385076) | 1.4.0 | 2,564,411 | 82,723 |
| A | [Display Attack Range](https://steamcommunity.com/sharedfiles/filedetails/?id=2078243581) | 1.5 | 2,446,292 | 74,457 |
| B | [Increased Stack size](https://steamcommunity.com/sharedfiles/filedetails/?id=374550642) | 2.3 | 2,868,904 | 91,006 |
| B | [Smart Minisign](https://steamcommunity.com/sharedfiles/filedetails/?id=1595631294) | 1.1.8 | 1,688,231 | 64,176 |
| B | [Insight (Show Me+)](https://steamcommunity.com/sharedfiles/filedetails/?id=2189004162) | 6.0.7 | 1,565,417 | 53,061 |
| B | [Extra Equip Slot Plus +](https://steamcommunity.com/sharedfiles/filedetails/?id=2823530744) | 1.0.7 | 507,761 | 15,199 |
| B | [Global Positions (CompleteSync)](https://steamcommunity.com/sharedfiles/filedetails/?id=3138571948) | 2.4.7 | 491,193 | 14,530 |
| B | [防卡两招_新](https://steamcommunity.com/sharedfiles/filedetails/?id=3044756151) | 1.24 | 460,367 | 14,073 |

## 复测步骤

1. 只在隔离的离线地表测试服使用。创建一次性存档，绑定回环地址，服务器名设为 `PureSpectator_Local_Test`，启用无人暂停，保持无人连接。禁用其他模组。每轮使用新的存档副本。
2. 启用 Pure Spectator，设置 `admins=false`（所有人可观战）。加载一组表中模组，沿用其默认设置。核对日志的游戏构建、每个模组的加载行与版本，检查启动至退出全程是否出现 Lua 错误。
3. 将 [测试脚本](../tests/integration/workshop.lua) 复制到隔离游戏的 `mods/server-world.lua`，放在模组包之外。等待专服出现 `Sim paused`，在专服控制台运行下列命令一次。

```lua
kleiloadlua("../mods/server-world.lua")()
```

4. 确认两次 `PSS combat` 的命中、偷取、掉落累计值分别为 1 和 2，且有 `PSS follow and save ok`、`PSS restore ok` 和 `PSS result true nil 0`。最后一个 0 表示临时玩家清理完毕。任一项缺失、条目跳过加载或引擎报错都不能按通过记录。关闭专服并弃用该存档。

测试临时创建两个角色。先在未观战时用青蛙攻击持有金块的目标，再让戴草帽的角色从约 50 单位外进入观战，重复同一次攻击。核对隐藏、控制、饥饿和保护状态，读取角色存档记录中的归位坐标，退出后检查装备、归位和控制。

这里只覆盖服务器侧共存。没有验证客户端提示、地图标记、血条重叠、每个模组的特有玩法、真实断线重连、重载存档或洞穴分片。CI 仅检查测试脚本的语法。

## 目录名对照

Insight 6.0.7 根据目录名判断游戏版本。第一次在本地为其改名，游戏构建 770015 的 `scripts/mods.lua:141` 在汇总服务器配置时报告 `table index is nil`，日志将当前条目标为 Insight。即便后续脚本断言通过，这次启动也不算通过。

在新存档上只加载同一个改名的 Insight，不加载 Pure Spectator 或其他模组，同样报错。将目录名和配置键恢复为 `workshop-2189004162`，其余 B 组条目不变，错误消失。复测应核对实际加载的名称和版本。无需为该现象调整观战代码。

## 验收记录

测试采用本地副本、默认模组参数、独立地表存档和回环地址。除上述 Insight 以外，各组使用本地模组目录别名。订阅与下载链路不在测试范围内。

- 构建 770015，Pure Spectator 0.8.0-dev（目标状态卡第二阶段快照）。A、B 两组各通过一次。B 组采用修正后的目录名。
- 构建 768999 的隔离模板另完成一次 A 组检查，仅作补充对照。
- 构建 770015，Pure Spectator 0.7.0-rc1（与公开标签的 server 文件树一致）。A、B 两组各通过一次。两个版本合计四次正式检查均确认组内所有条目加载，均无 Lua 错误，临时玩家均清零。
