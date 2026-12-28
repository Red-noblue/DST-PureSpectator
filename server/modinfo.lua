name = "纯观战 | Pure Spectator [Beta]"
description = "Tab 打开观战面板，支持同分片跟随、独立自由观战、权限管理及设置。默认实时授权。从陆地按 Shift+↑ 开始或退出，Shift+←/→ 切人，WASD 自由移动，Shift+空格恢复跟随。\nSame-shard spectator mode. Admins grant access via Tab. Start on land. Shift+Up toggles, Shift+Left/Right cycles, WASD roams, Shift+Space follows. Test world recommended."
author = "PureSpectator"
version = "0.7.0-dev"
api_version = 10
dst_compatible = true
client_only_mod = false
all_clients_require_mod = true
server_only_mod = false
configuration_options = {
    {name="admins", label="观战权限 / Access", options={
        {description="实时授权 / Grant", data="grant"},
        {description="仅管理员 / Admins", data=true},
        {description="所有玩家 / Everyone", data=false}
    }, default="grant"},
    {name="speed", label="自由移动 / Speed", options={
        {description="6", data=6}, {description="10", data=10}, {description="15", data=15}
    }, default=10},
}