# Contributing · 参与开发

[Open an issue](https://github.com/Red-noblue/DST-PureSpectator/issues/new/choose) in English or Chinese. Search for duplicates first. Include the smallest reproduction you can. Remove names, IP addresses, account IDs, local paths and tokens from logs. Never upload game files, world saves or third-party mod sources.

欢迎中文或英文反馈。先搜索已有问题，尽量提供最小复现步骤。请遮盖姓名、IP、账号、路径和令牌。请勿上传游戏本体、存档或其他模组的源码。

## Test with Lua 5.1 · 离线测试

Run from the repository root. These tests use simulated game objects.

```sh
luac5.1 -p server/*.lua
luac5.1 -p tests/integration/*.lua
lua5.1 tests/server-state.lua
lua5.1 experiments/vision-layers-test.lua
lua5.1 experiments/character-clocks-test.lua
lua5.1 tests/server-camera.lua
lua5.1 tests/server-panel.lua
lua5.1 tests/server-config.lua
lua5.1 tests/server-cost.lua
lua5.1 tests/soak-run.lua
lua5.1 tests/server-isolation.lua
lua5.1 tests/server-snapshot.lua
lua5.1 tests/soak-run.lua panel
lua5.1 tests/soak-run.lua recovery
lua5.1 tests/nearby-focus.lua
lua5.1 tests/bookmark.lua
lua5.1 tests/server-domain.lua
lua5.1 tests/server-cleanup.lua
lua5.1 tests/server-effects.lua
lua5.1 tests/server-character.lua
lua5.1 tests/server-reconnect.lua
lua5.1 tests/upgrade-policy.lua server/policy.lua
lua5.1 tests/server-retention.lua
lua5.1 tests/server-marks.lua
lua5.1 tests/server-creature.lua
lua5.1 tests/server-transitions.lua
lua5.1 tests/soak-run.lua boat
lua5.1 tests/soak-run.lua mixed fast 2
```

Windows users can use Lua 5.1's lua.exe and check each file separately with luac.exe. No Steam account is needed for these tests.

The soak commands above run accelerated replays. See [timing and limitations](docs/compatibility-070.md) for paced mode. CI also packages the committed server directory and checks the ZIP with `tests/check-package.py`. Integration scripts get a syntax check only. See the [CI workflow](.github/workflows/test.yml) for the exact commands.

以上耐久测试均用加速回放，真实计时方法见[复跑说明](docs/compatibility-070.md)。CI 还会将已提交的 server 目录打包，用 `tests/check-package.py` 检查 ZIP。专服测试脚本只做语法检查，实验目录不随模组分发。具体命令见 [CI 工作流](.github/workflows/test.yml)。

## Multiplayer checks · 双人验证

- Verify default denial, Tab grant, revocation and reconnect. 检查默认拒绝、授权、撤销和重连。
- At 10, 50, 100, 200 and 500 units, compare a dropped item, pickup and nearby moving creatures. 对比远近不同距离下的掉落、拾取与生物移动。
- Check boat following, camera rotation, HUD, death, return position and hunger. 检查船旁跟随、旋转、界面、死亡、返回位置和饥饿。
- Check effects on other players with and without other mods. 对比关闭与开启其他模组时的世界影响。

Open a focused PR and state which checks you ran. For UI changes, include a screenshot with private information removed. Keep permissions and position checks on the server.

每个 PR 聚焦一个改动，写明已测及未测项目。界面改动可附脱敏截图。权限及位置校验由服务端负责。

### Candidate checks · 候选版本验证

Run `lua5.1 tests/soak-run.lua mixed fast 10` to simulate ten hours with one Lua state. The clock is accelerated. To check a trusted previous release, export its policy to a temporary file and pass that path to `lua5.1 tests/upgrade-policy.lua`.

用 `lua5.1 tests/soak-run.lua mixed fast 10` 在同一个 Lua 环境内加速模拟十小时。升级测试会执行传入的 Lua 文件，只使用可信旧版本。将对应标签的策略文件导出到临时目录，再运行 `lua5.1 tests/upgrade-policy.lua <旧版策略文件路径>`。

## Dedicated server checks · 隔离专服测试

The optional [Workshop compatibility probe](docs/workshop-compatibility.md) uses a disposable offline world and requires a local game installation. CI checks its Lua syntax only. Keep saves, third-party mods and raw logs out of Git.

[热门模组共存测试](docs/workshop-compatibility.md)需要本地游戏和隔离离线存档。CI 只检查脚本语法。请勿提交存档、第三方模组或原始日志。

The [effect lifetime probe](tests/integration/effect-lifetimes.lua) needs the simulation clock to run. Use a fresh loopback-only offline shard named `PureSpectator_Local_Test`, with no clients, `pause_when_empty = false`, and `admins=false` in Pure Spectator. Load either Uncompromising Mode or Legion by itself alongside Pure Spectator. Copy the probe to `mods/effect-lifetimes.lua` outside the mod package. Once the world has loaded, run `kleiloadlua("../mods/effect-lifetimes.lua")()` once in the server console. Wait for `PSS result true nil 0` before discarding the world.

[增益计时测试](tests/integration/effect-lifetimes.lua)需要游戏时钟运行。新建仅绑定回环地址的离线地表服 `PureSpectator_Local_Test`，保持无人连接，设置 `pause_when_empty = false`，观战权限设为 `admins=false`。每轮只搭配《永不妥协》或《棱镜》中的一款。把脚本放在模组包外的 `mods/effect-lifetimes.lua`，世界加载后在专服控制台执行一次上面的命令。确认最终输出 `PSS result true nil 0`，然后丢弃这份测试存档。
