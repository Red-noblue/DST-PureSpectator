name = "纯观战 | Pure Spectator [Beta]"
description = "在原生玩家列表（默认 Tab）打开观战面板。使用悬浮栏和原生移动、旋转、缩放操作。Shift 组合键默认关闭，可在观战面板开启。默认由管理员授权。\nOpen the scoreboard (Tab by default) to spectate. Use native movement and camera controls. Shift shortcuts are opt-in. Admins grant access by default."
author = "PureSpectator"
version = "0.8.0-integration-dev.1"
api_version = 10
dst_compatible = true
client_only_mod = false
all_clients_require_mod = true
server_only_mod = false
configuration_options = {
    {name="vitals", label="目标状态 / Target stats", options={
        {description="关闭 / Off", data="off"},
        {description="仅生命 / Health", data="health"},
        {description="生命、饥饿、理智 / All three", data="full"},
    }, default="off"},
    {name="admins", label="观战权限 / Access", options={
        {description="实时授权 / Grant", data="grant"},
        {description="仅管理员 / Admins", data=true},
        {description="所有玩家 / Everyone", data=false}
    }, default="grant"},
    {name="speed", label="自由移动 / Speed", options={
        {description="6", data=6}, {description="10", data=10}, {description="15", data=15}
    }, default=10},
    {name="roam", label="自由移动 / Roam", options={
        {description="开启 / On", data=true}, {description="关闭 / Off", data=false}
    }, default=true},
    {name="ocean", label="海洋移动 / Ocean", options={
        {description="开启 / On", data=true}, {description="关闭 / Off", data=false}
    }, default=true},
    {name="jump", label="传送至目标 / Jump", options={
        {description="开启 / On", data=true}, {description="关闭 / Off", data=false}
    }, default=true},
    {name="notify", label="被观战通知 / Notify", options={
        {description="开启 / On", data=true}, {description="关闭 / Off", data=false}
    }, default=false},
    {name="limit", label="同时观战人数 / Limit", options={
        {description="不限 / Unlimited", data=0},
        {description="1", data=1},
        {description="2", data=2},
        {description="3", data=3},
        {description="4", data=4},
        {description="5", data=5},
        {description="6", data=6},
        {description="8", data=8},
        {description="10", data=10},
        {description="12", data=12},
        {description="16", data=16},
        {description="32", data=32},
    }, default=0},
}
