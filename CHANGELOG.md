# Changelog · 更新记录

## 0.8.1-dev.1 · Public Beta · 公开测试版

- **看得清。** 「原生视野」按正在跟随的队友获取夜视状态。自由观战时使用现场光照。「完全视野」可调亮度，减少部分风暴遮挡和雨雪粒子，不改变服务器天气。切回游戏后恢复自身仍有效的视野效果。
- **操作更稳。** 聊天出现和淡出不移动操作栏。用「移位」切换上下停靠，「设置」可调整自由移动速度和亮度。按住移动键离开跟随时不再因服务器确认而中断移动。切换视野保留目标状态卡。
- **归位后继续。** 入场和保存中途退出时，属性、物品和增益按同一流程恢复。已有的食物冷热效果、夜视果实、受支持的增益、伍迪变身值和旺达的年龄与待结算伤害或治疗暂停。随身热食在持有期间保温。原有的暂停、替换或移除仍由游戏处理。个人生存时间和世界时间照常推进。
- **多人和模组兼容。** 切换目标后忽略旧移动请求。管理权限变更后回到名单首页。单独识别已验证的第三方效果计时器，保留技能冷却和无关任务。详见[冻结与兼容范围](docs/vision-layers.md#角色状态冻结专项)。
- **从 GitHub Beta 1 升级。** 本版也包含工坊 RC1 的六人名单、收藏、最近跟随、昵称搜索和「生物与船」入口。

- Native vision follows a teammate’s night vision. Full vision adds brightness control and reduces selected weather effects locally.
- Chat leaves the toolbar in place. Dock it manually and use Settings for brightness and roaming speed.
- Existing meal effects and supported buffs resume after spectating. Carried hot food stays warm. Woodie’s form meter and Wanda’s age and queued damage or healing pause. Personal survival time, world time and unrelated cooldowns still run.
- This build includes the Workshop RC1 roster with six teammates per page, favourites and name search.

**兼容提示 · Compatibility** 观战请求格式有变化，手动安装时请确保房主、各分片和所有玩家使用同一版本。[专服配置与回退](docs/hosting.md)

Spectator messages have changed. For manual installs, use the same version on the host, all shards and all clients. [Dedicated server setup and rollback](docs/hosting.md)

## 0.8.0-rc1 · Workshop candidate · 工坊候选版

- Show up to six players per page with smaller portraits. 玩家名单改为三列两行，末行居中，生物与船仍在观战浮条中选择。
- Simplify the roster, allow editing a search and combine creature and boat selection. 普通玩家直达名单，支持修改搜索词，统一生物与船入口，展开时固定退出位置。
- Show roster page and match counts in the personal panel. 多页名单显示人数与页码，搜索后显示匹配人数。
- Add local favourites, recent targets and name search for larger rosters. 「我的观战」支持本机收藏、本局最近跟随和多人名单搜索。
- Keep the bottom toolbar clear of native chat messages. 底部浮条自动避让原生聊天消息，淡出后归位。
- Rename collapse and dock controls. 「收起」和「移位」替代原符号与单字按钮。

## 0.8.0-beta.1 · Public beta · 公开测试版

- Use native icons and flag target health at 30% or below. 状态卡使用原生图标，目标生命不高于 30% 时显示静默提醒。
- Drag the spectator toolbar between top and bottom docks. 标准模式下拖动「移」可上下停靠，客户端记住方向，可从个人面板恢复顶部。
- Keep target stats on the second toolbar row with a translucent backdrop. 目标状态移至操作栏第二行，增加半透明深色底。
- Add optional target percentages with per-shard access control. 目标状态卡默认关闭，服主可仅开放生命或开放生命、饥饿和理智。
- Add session-local standard and cinematic spectator layouts with independent toolbar collapse. Restore the standard HUD from the personal panel. 新增[沉浸式观战](docs/immersive-080.md)，可在悬浮栏直接切换标准和电影模式，独立收起操作栏，在「我的观战」恢复标准界面。

## 0.7.1-rc1 · Unreleased candidate · 未发布候选版

[候选版测试记录 · Local candidate checks](docs/rc1-071.md)

- Respect the native prediction setting for free-camera lead. Discard stale camera writes on exit. 自由观战时尊重原生延迟补偿偏好，退出后丢弃本帧尚未完成的观战镜头写入。
- Freeze tracking on identity mismatch and reuse the target position within a camera frame. 目标身份变化时停止旧镜头更新，同帧复用坐标并保留其他模组的偏移回调契约。
- Read the hull centre once per direct boat tracking update. 直接跟船时每次更新只读取一次船心坐标，仍会重新检查相邻船只和禁区。
- Keep session durations running across tab switches and pagination. 观战管理计时从收到名单起算，延迟打开、翻页和弹窗返回后都补上经过的时间。
- Sample the game clock once per panel request and once per visible timer frame. 管理面板的计时项共用时间采样，同一秒内无需重复更新文本。
- Clear lingering ActionQueue RB3 highlights on confirmed spectating even after its selection thread ends. 确认观战后清除 ActionQueue RB3 遗留的物品高亮，覆盖框选线程已结束的情况。
- Skip departed players when resolving targets and panel entries. 同账号重新加入后，已离场的旧角色不再遮挡新角色。
- Preserve the return point when observation ends inside a save hook. 保存途中结束观战仍写入归位坐标。
- Cancel the follow timer on direct entity removal. 角色被直接移除时主动取消跟随任务。

## 0.7.0-rc1 · Workshop Beta · 工坊公开测试版

- [Installation, controls and rollback · 安装、操作和回退](docs/rc1-070.md)
- On target disconnect, fall back to free view when allowed and safe, or return to the start. 目标离开后，规则与落点允许时转自由观战，否则归位。
- Use the same seven settings on hosted and dedicated worlds. 建房和专服统一七项配置，可按分片恢复开服设置。

- Suppress off-screen player indicators during observation and preserve an existing suppression tag. 观战时隐藏屏幕边缘的玩家方向提示，保留原有隐藏设置。
- Keep zoom and rotation across focus changes. 交接镜头时保留缩放与朝向。
- Recheck event zones, boss ranges and landing terrain. 检查事件场地、首领范围及归位地形。
- Reject stale timeout messages and isolate recovery failures. 忽略过期同步超时，分步恢复角色状态。
- Recheck permissions on each panel read while skipping unchanged replies. 每次轮询复核权限，确认内容未变时省略重复回复。
- Keep Shift shortcuts opt-in and use the native scoreboard and HUD. 默认沿用原生玩家列表和悬浮栏，可手动开启 Shift 组合键。
- Follow supported creatures and boats, save three temporary views and toggle night vision. 支持跟随指定生物和普通木船、三处临时机位及观战夜视。
- Interrupt active ActionQueue RB3 and Auto Walking tasks on confirmed entry. 确认观战后停止本人的排队与寻路任务，退出后不自动续跑。
- Stop entry when a synchronous event ends the session. Ignore retired camera callbacks. 进入过程中被事件打断时停止后续修改，旧镜头回调不再影响新会话。
- [Development test guide · 联测指南](docs/acceptance-070.md)

## 0.6.0 — Public beta · 公开测试版

- Tab shortcut, spectator panel and collapsible HUD. 玩家列表快捷入口、分栏面板和可收起的观战条。
- Direct targeting, solo roaming and one-time jumps. 指定目标、独立自由观战与单次传送。
- Shard-local roles, persistent access, live settings and session controls. 分片内观战管理员、持久授权、实时设置和会话管理。
- Smoother following and immediate camera alignment on long jumps. 跟随镜头平滑，远距跳变立即定位。
- Preserve active follow through brief wormhole, staff and drowning transitions. 修复虫洞、传送法杖及落水过渡导致的观战中断。

## 0.5.0 — Public beta source · 公开测试源码

- Live spectator grants and revocation via the native player menu. 原生玩家菜单实时授权和撤销。
- Same-shard following, roaming on land and sea, recall and exit restoration. 同分片跟随、海陆自由移动、回到目标和退出恢复。
- Configurable access and speed, with safeguards for combat, light and companions. 权限与速度配置，以及战斗、光源和随从检查。
- [Steam Workshop · Steam 创意工坊](https://steamcommunity.com/sharedfiles/filedetails/?id=3864144182) (3864144182)
