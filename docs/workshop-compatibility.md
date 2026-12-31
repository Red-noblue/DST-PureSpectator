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

上述两组只覆盖服务器侧共存。没有验证客户端提示、客户端地图标记、血条重叠、每个模组的特有玩法、真实断线重连、重载存档或洞穴分片。CI 仅检查测试脚本的语法。

## 目录名对照

Insight 6.0.7 根据目录名判断游戏版本。第一次在本地为其改名，游戏构建 770015 的 `scripts/mods.lua:141` 在汇总服务器配置时报告 `table index is nil`，日志将当前条目标为 Insight。即便后续脚本断言通过，这次启动也不算通过。

在新存档上只加载同一个改名的 Insight，不加载 Pure Spectator 或其他模组，同样报错。将目录名和配置键恢复为 `workshop-2189004162`，其余 B 组条目不变，错误消失。复测应核对实际加载的名称和版本。无需为该现象调整观战代码。

## 验收记录

测试采用本地副本、默认模组参数、独立地表存档和回环地址。除上述 Insight 以外，各组使用本地模组目录别名。订阅与下载链路不在测试范围内。

- 构建 770015，Pure Spectator 0.8.0-dev（目标状态卡第二阶段快照）。A、B 两组各通过一次。B 组采用修正后的目录名。
- 构建 768999 的隔离模板另完成一次 A 组检查，仅作补充对照。
- 构建 770015，Pure Spectator 0.7.0-rc1（与公开标签的 server 文件树一致）。A、B 两组各通过一次。两个版本合计四次正式检查均确认组内所有条目加载，均无 Lua 错误，临时玩家均清零。

## 全球定位专项 · 地图共享

使用相同的隔离条件，每轮仅启用 Pure Spectator 和一种定位模组，开启地图共享。将 [地图测试脚本](../tests/integration/map-sharing.lua) 作为本轮的 `mods/server-world.lua`。脚本通过临时角色建立三方关系，分别担任观战者、被跟随者和地图接收者。无人专服没有真实客户端握手，脚本手动绑定位置发布组件，把接收者设置为握手完成。日志可能出现 `Invalid RPC sender list`，因为临时角色没有网络连接。该测试不验证 RPC 投递。

检查接收者的 `RecordMap()` 原始记录。先在出发点发布一次，确认记录发生变化。进入观战后，在约 50 单位外手动驱动 12 次位置和地图共享更新，检查标记仍在出发点，地图记录逐字节不变。退出后让角色正常到达同一个目标位置，再次发布，要求标记更新且地图记录变化。任一正向对照失败都不能判通过。

在 Windows 专服构建 770015 和 Pure Spectator 0.8.0-dev 的同一份服务器代码上，以下三款各独立通过一次。此次专项未重测 0.7.0-rc1。

- [Global Positions 1.7.6](https://steamcommunity.com/sharedfiles/filedetails/?id=378160973)
- [完全同步版 2.4.7](https://steamcommunity.com/sharedfiles/filedetails/?id=3138571948)
- [优化版 2.4.12](https://steamcommunity.com/sharedfiles/filedetails/?id=3795503123)

三次测试的地图记录均从空记录变为 168 字节，观战期间内容保持一致，正常到达后变为 208 字节。长度仅用于记录本次结果，其他存档无需匹配。三次均确认定位坐标在退出后恢复更新，观战时添加的 `noplayerindicator` 标签已移除，临时角色全部清理。复测要求 `PSS snapshot false true false` 和 `PSS result true nil 0` 同时出现，且两项模组均加载成功、无 Lua 错误。

优化版额外试过读取目标地块的存档可见性，正常到达后仍返回 false，未将该接口作为判据。无人测试中实时地块计数保持为零，实时可见性查询也没有识别正常揭图。因此不能据此报告实际解锁地块数。快照能检查该发布路径是否改变了接收者记录，不能证明所有玩家的屏幕或地图都没有变化。无人机、地图卷轴及其他玩家主动分享属于独立来源。

### 屏幕方向指示器

在隔离 Lua 5.1 环境中，将完全同步版 2.4.7、优化版 2.4.12 的玩家跟踪条件和 Insight 6.0.7 的实体指示条件分别接入观战状态测试。固定为有效、近距离、位于屏幕外的目标，在每轮进入前、观战中和退出后验证显示条件。100 轮三者均依次为允许、拒绝、允许。距离、视锥和视线为模拟值。此项不覆盖独立定位代理、向量标记或实际客户端渲染，第三方代码不随仓库分发。

## 鼠标提示、快速采集与掉落堆叠

### 普通鼠标选取

Show Me(New) 1.0.0 与 Insight 6.0.7 在鼠标没有指向 HUD 物品时均调用原生 `Input:GetWorldEntityUnderMouse()`。在独立 Lua 5.1 环境回放构建 770015 的原生选取函数、两款模组的目标函数及观战状态切换。固定鼠标命中角色，用模拟的显示状态响应角色的 Hide 和 Show。100 轮中两款模组均在进入前选中角色，观战中返回空，退出后恢复。仅覆盖世界实体悬停，不覆盖物品栏提示、客户端实际绘制、地图图标或其他脚本直接传入实体的情况。

### 专服复测方法

使用上文的空白离线地表分片，每次只选择一种提示模组。启用 Quick Pick 1.4.0、Increased Stack size 2.3 和防卡两招_新 1.24，显式打开防卡两招的 `stack`。将 [物品测试脚本](../tests/integration/items.lua) 放在隔离目录的 `mods/server-world.lua`，按前文方法执行。Insight 保留工坊目录名。

- Quick Pick 加快植物采集，脚本检查草的 `quickpick` 标志。该标志不能代表角色会自动捡起附近物品。
- 观战前、跟随中、退出后分别生成两堆各 30 个金块，调用掉落组件。空服处于暂停状态，脚本手动执行掉落时登记的堆叠回调，检查地上仅剩一堆 60 个金块且没有持有者。再让目标角色接收整堆，检查数量和归属。该实验不测回调延时、拾取动画或独立的自动拾取模组。
- 绕开鼠标选取直接调用提示处理函数，分别提供兔子、普通角色和隐藏角色引用。只记录结果长度。直接查询有响应不代表普通玩家能在屏幕上看到角色。

### 专服结果

构建 770015，Pure Spectator 0.8.0-dev。验收时检查三行 `PSS merge` 的末列均为 60，提示处理有对应的输出，最后出现 `PSS result true nil 0`，没有 Lua 错误。空服直接调用服务器函数，无真实网络客户端。

- Show Me(New) 组通过。金块上限 80，三次均由目标接收 60 个，观战者没有获得金块。直接查询兔子、普通角色和隐藏角色均返回非空内容。
- Insight 组通过。金块上限和三次归属检查结果相同。三个查询对象均返回非空提示，普通角色与隐藏角色的主提示长度相同。长度相同不能说明内容相同。

Insight 测试需为没有真实连接的请求方创建配置上下文。首次直接使用服务器配置时，兔子能正常返回，角色查询在饥饿信息处报数值和字符串比较错误。专服配置中部分选项使用字符串 `undefined` 表示交由客户端选择。测试脚本按客户端约定读取 `original_default`（包括布尔值 false），并检查饥饿显示级别为数值。通过临时角色的 `SetEntityData` 截获生成的响应，不验证传输或 UI。这次初测不计为通过。

第二次构造配置时缺少 `external.combined_status`，导致生命描述函数报错。即使未启用 Combined Status，客户端也会创建这个空表。另一次在单独启用 Show Me 的环境直接读取未声明的 Insight 全局变量，触发了引擎严格检查。复测脚本补齐空表，并通过 `rawget` 识别可选模组。上述脚本错误均不计入通过次数。

## 传送、装备与复活请求

在独立离线地表分片中使用 [传送测试脚本](../tests/integration/travel.lua)，启动与执行方式同上。测试使用 0.8.0-beta.1，构建 770015。每次启用 [复活按钮和传送按钮](https://steamcommunity.com/sharedfiles/filedetails/?id=2753774601) 3.0.2，打开两个按钮，关闭传送消耗和复活冷却。分别配合 Extra Equip Slots 1.8.0 或 Extra Equip Slot Plus + 1.0.7（开启背包栏），不同时加载两套装备栏。

1. 观战者同时穿木甲、背背包，在包内第一格放一颗红宝石。检查两个装备栏和容器中的对象身份。
2. 进入跟随后，让目标通过传送按钮的服务器处理函数从约 50 单位外传到观战者起点，再传回原处。空服暂停期间手动调用观战定时器的回调。两次都要跟上，保存记录仍要指向原始起点。
3. 发送一次模拟死亡通知，再补一次旧跟随回调。检查角色可见、控制器启用、归位、背包和木甲仍在原栏、宝石仍在原格。没有扣减生命，不检验死亡掉落。
4. 用另一名临时角色检查复活按钮。存活时不应发出复活事件，加上幽灵标签后不得进入观战，调用对应的服务器处理函数应只产生一次复活请求。该检查没有走完整的死亡动画、幽灵转换和复活流程。

只验证专服内的处理逻辑，不覆盖鼠标点击、传送面板、网络延迟或其他传送模组。

第二组额外启用 [木牌传送（皮肤版）](https://steamcommunity.com/sharedfiles/filedetails/?id=3353852416) 1.5.6。生成两块木牌，从组件的目的地列表取得另一块木牌的索引，调用该模组的传送处理函数。由于世界暂停，取消它登记的倒计时并直接执行到达回调。确认目标落在目的地旁、观战者跟上、装备不变，再通过按钮返回。此项不测等待时长和中途取消。

两组各通过一次，无 Lua 错误。两组都记录了 `PSS travel ok`、`PSS gear restored`、`PSS revive request ok` 和 `PSS result true nil 0`，第二组另有 `PSS sign ok`。第一组运行时脚本尚未加入可选木牌检查。两次均清空临时角色。

## 大型模组专项 · 0.8.0-beta.1

使用 Windows 构建 770015 和发布包相同的五个 Lua 文件。以下各组独立启动，使用空白离线地表分片、模拟玩家和暂停的服务器。按上文方式将对应脚本作为 `mods/server-world.lua` 运行，每次只运行一次，用完丢弃测试世界。所有第三方模组保留 `workshop-数字ID` 目录名。

### 永不妥协 · 暴风雪存在交互

[Uncompromising Mode](https://steamcommunity.com/sharedfiles/filedetails/?id=2039181790) 1.5.5.0 · [复测脚本](../tests/integration/weather.lua)

观战者从约 60 单位外跟随目标。按暴风雪组件相同的 50 单位玩家查询，进入前只找到目标，跟随中还找到了隐藏的观战者，退出后又只剩目标。手动调用观战者的暴风雪组件更新时，三个阶段都能登记积雪任务。测试结束时控制恢复，临时玩家清零。

这会改变按附近玩家数计算的积雪概率。观战者本人的积雪任务也可能以镜头附近为中心。不能把观战视为完全不影响天气玩法。未统计自然风暴下的积雪量。脚本的成功标记仅表示完成观测，具体差异见三行 `PSS snow`。专服加载时另有资源预载警告，未确认其与观战的关联。

**受控复现，确认存在额外积雪来源。** 首次尝试正常切季时，暂停世界未立即进入冬季，该轮未通过。后续仅在一次性存档中临时设置冬季状态和暴风雪标签，手动调用观战者自己的积雪任务，未调用队友的任务。在跟随中第 3 次调用时，出现一个距隐藏角色约 23.43 单位的雪堆。进入前和退出后也都能生成。脚本在每个阶段最多尝试 60 次，首次发现新雪堆就停止。次数和距离是本次观测值，不能用来推算自然风暴频率。

建议对冬季难度敏感的房间在暴风雪期间暂时退出观战。单独抑制观战者的积雪任务仍无法纠正其他玩家周围的人数查询。测试没有更改任何模组的发布代码。

### 更多物品堆叠与 Lag Remover · 指定清理规则通过

[More Items Stack](https://steamcommunity.com/sharedfiles/filedetails/?id=3007715893) 2.3.0 与 [Lag Remover](https://steamcommunity.com/sharedfiles/filedetails/?id=3050607025) 2.8.26 · [复测脚本](../tests/integration/cleanup-stack.lua)

**会实际清理世界实体，严禁在正式存档执行。** 前者启用 `STACK_OTHER_OBJECTS=true, rabbit=true`，后者配置 `AUTO_CLEAN=true, TEST_MODE=true, frog=0`。脚本根据任务来源和周期找到模组的清理任务，在暂停世界中直接驱动清理和延迟回调。没有测试自然等待的时间。

观战前、跟随中、退出后三次，测试青蛙均被移除，确认清理确实执行。背包中两只合并的兔子数量不变，持有者仍是目标，观战者没有取得兔子。双方实体仍有效，退出后观战者可见且恢复控制。未覆盖其他物种、野外道具和自定义清理白名单。

### 棱镜 · 双首领选敌、盾牌与存档通过

[Legion](https://steamcommunity.com/sharedfiles/filedetails/?id=1392778117) 7.7.3 · [复测脚本](../tests/integration/legion.lua)

在目标两侧分别生成 `siving_foenix` 和 `siving_moenix`。两者都带有 `siving_boss` 标签。两个战斗组件均允许选择普通目标并拒绝隐藏的观战者。初次测试误把标签当实体名，未生成首领，该次不计通过。未测完整战斗、范围技能、转阶段和结算。

观战者装备 `shield_l_log`，在临时角色身上设置幸运值和盾牌计时测试数据。进入前、观战中和退出后，手上仍是同一面盾、同一组件，盾牌可攻击条件均为真。观战中玩家控制器仍被禁用。三次存档记录均保留起点、测试幸运值和有效的计时字段。未实际格挡、消耗幸运值或重载存档。
