# Changelog · 更新记录

## Unreleased · 观战视野实验

- 角色冻结专项（本地整合版 0.8.0-integration-dev.2）。处理观战刚开始或正在保存时被打断的情况，避免角色、物品和临时增益退出后仍然停表。
- 观战时保留伍迪的变身值，隐藏误导性的下降箭头。退出时如果仍是满月，伍迪会执行待触发的变身。旺达的年龄、延迟伤害和治疗也会暂停，退出后继续。
- 保护本次观战暂停的增益倒计时，避免原生计时器跳时扣除剩余时间。玩家技能、无关计时器和其他来源的暂停仍交给原逻辑处理。
- 观战期间独立显示夜景，不再沿用自己的夜视。退出时恢复仍有效的个人效果，受支持的已有增益在退出后继续计时。
- 失去管理权限时，自动返回队友名单第一页，清除管理页的选中项。
- 查询目标视觉状态连续出错时，旧数据过期后仍可使用服务器信息。

- Keep the toolbar in place as messages appear and fade. 聊天不再移动操作栏，点「移位」或拖动即可切换上下位置。

- 按住方向键从跟随进入自由移动时，不再因服务器确认而停住。聊天提示出错也能正常释放镜头。
- 自由观战时恢复设置入口，底部浮条按展开行数留出空间。切换视野保留目标状态卡，重复保存相同的服务器配置不再打断其他人的操作。
- 目标视觉组件消失后撤销其夜视和护目镜效果。被冻结的角色属性组件更换时安全退出。减少同一次跟随中的重复可见性检查和禁用移动时的输入查询。

- 进入观战途中被打断时停止冻结和地图隔离。物品在两名观战者之间转移后，最后一人退出时还原物品方法。
- 视野查询出错后间隔一秒重试，切换目标立即解除等待。移动指令绑定当前视角，避免旧按键打断新跟随。开发版协议已更新，客户端与服务器须同时升级至 0.8.0-integration-dev.1。

- 修复天气组件提前销毁可能中断观战退出的问题。视觉组件重建后重新应用当前视野，角色异常移除时释放随身物品的临时保护。

- 在折叠设置中增加自由移速调节。观战期间暂停常规角色属性变化与入场时携带物品的部分消耗，退出时撤销。详见[实验边界](docs/vision-layers.md)。

- 用原生与完全两种视野替换三档夜视。默认进入原生视野，尝试同步目标的夜视与护目镜标志。完全视野可在「设置」调节亮度，退出时清理。本地偏好仅保留到当前游戏实例结束。
- Development only. Native mode mirrors two target vision flags. Full mode adds a local brightness slider and suppresses selected overlays and weather emitters. See [experiment notes](docs/vision-layers.md).

## 0.8.0-rc1 · Local candidate · 本地候选版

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
