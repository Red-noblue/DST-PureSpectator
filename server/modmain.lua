local G = GLOBAL
local ns = "PureSpectatorServer"
local access = GetModConfigData("admins")
local grants = {}
local speed = GetModConfigData("speed")
if speed ~= 6 and speed ~= 15 then speed = 10 end
local sessions = {}
local function reply(p, id, msg)
    SendModRPCToClient(GetClientModRPC(ns, "state"), p.userid, id or "", msg)
end

local function alive(p)
    return p and p:IsValid() and not p._despawning and p.userid and p.userid ~= ""
        and p.components.health and not G.IsEntityDeadOrGhost(p)
end

local function land(p)
    local x,y,z = p.Transform:GetWorldPosition()
    return not p:GetCurrentPlatform() and G.TheWorld.Map:IsPassableAtPoint(x,0,z)
        and not G.TheWorld.Map:IsOceanAtPoint(x,0,z)
end

-- Hidden players still count in virtual rooms. Never enter one.
local function allowed(x,z)
    local m = G.TheWorld.Map
    return m:IsInMapBounds(x,0,z) and not m:GetVirtualRoomSetNameAtPoint(x,0,z)
        and not m:IsPointInCharlieBossArena(x,0,z)
        and not m:IsPointInWagPunkArenaAndBarrierIsUp(x,0,z) and not m:IsPointInAnyVault(x,0,z)
        and (m:IsPassableAtPoint(x,0,z) or m:IsOceanAtPoint(x,0,z))
end

local function position(t)
    local x,_,z = t.Transform:GetWorldPosition()
    if not allowed(x,z) then return end
    local m = G.TheWorld.Map
    local boat = m:GetPlatformAtPoint(x,z)
    if not boat then return x,z end
    -- Keep the network origin off the passenger list. Camera stays on target.
    local bx,_,bz = boat.Transform:GetWorldPosition()
    local platform = boat.components.walkableplatform
    local radius = (platform and platform.platform_radius or 4) + 2
    for i=0,7 do
        local angle = i * G.math.pi / 4
        local px,pz = bx+radius*G.math.cos(angle),bz+radius*G.math.sin(angle)
        if allowed(px,pz) and not m:GetPlatformAtPoint(px,pz) then return px,pz end
    end
end

local function eligible(p)
    return alive(p) and not sessions[p] and not p:HasTag("pss_watching")
        and p.entity:IsVisible() and position(p) ~= nil
end

local function choose(p, old, step)
    local list = {}
    for _,v in G.ipairs(G.AllPlayers) do
        if v ~= p and eligible(v) then list[#list+1] = v end
    end
    G.table.sort(list, function(a,b) return a.userid < b.userid end)
    for i,v in G.ipairs(list) do
        if v == old then return list[(i-1+step)%#list+1] end
    end
    return list[step < 0 and #list or 1]
end

-- Never detach companions, extinguish equipment or redirect an existing fight.
local function hasFollowers(c)
    return (c.leader and (c.leader:GetNumFollowers()>0 or (c.leader.numitemfollowers or 0)>0))
        or (c.petleash and c.petleash:GetNumPets()>0)
end

local function lit(v)
    return v.Light and v.Light:IsEnabled()
end

local function carried(v)
    return hasFollowers(v.components) or lit(v) or (v._light and v._light:IsValid() and lit(v._light))
end

local function risk(p,entering)
    local c = p.components
    local h = G.TheWorld.components and G.TheWorld.components.hounded
    if h and (h:GetWarning() or h:GetAttacking()) then return "猎犬预警或袭击期间暂停观战" end
    if hasFollowers(c) then return "有随从或宠物跟随，暂不能观战" end
    if lit(p) or p:HasTag("HASHEATER") or p:HasTag("fire") then return "角色正在发光、燃烧或散热，暂不能观战" end
    local inv = c.inventory
    for _,v in G.pairs(inv.equipslots or {}) do
        if carried(v) or v:HasTag("lighter") or v.prefab=="lantern" or v.prefab=="minerhat" then
            return "请先收起照明或召唤装备"
        end
    end
    if inv.FindItem and inv:FindItem(carried) then return "请先存放发光或带有随从的物品" end
    local x,y,z = p.Transform:GetWorldPosition()
    -- Fire and lantern FX can be parented directly, outside EntityScript.children.
    for _,v in G.ipairs(G.TheSim:FindEntities(x,y,z,3)) do
        if v~=p and lit(v) then
            local parent = v.entity:GetParent()
            if parent==p or (parent and parent.entity:GetParent()==p) then
                return "请先关闭随身光源"
            end
        end
    end
    if entering then
        for _,v in G.ipairs(G.TheSim:FindEntities(x,y,z,64,{"_combat"},{"INLIMBO"})) do
            if v.components.combat and v.components.combat.target==p then
                return "正在被锁定，请脱离战斗后再观战"
            end
        end
    end
end

-- Scope changes to this observer's component instances. Preserve later overrides.
local function mute(s,obj,key,value)
    if obj and G.type(obj[key])=="function" then
        local old = G.rawget(obj,key)
        local replacement = function() return value end
        obj[key] = replacement
        s.undo[#s.undo+1] = function()
            if obj[key]==replacement then obj[key]=old end
        end
    end
end

local function isolate(p,s)
    local c = p.components
    mute(s,c.sanityaura,"GetAura",0)
    mute(s,c.sanityaura,"GetBaseAura",0)
    mute(s,c.globalposition,"OnUpdate")
    mute(s,c.maprevealer,"RevealMapToPlayer")
    local map = p.player_classified and p.player_classified.MapExplorer
    if map then
        map:EnableUpdate(false)
        s.undo[#s.undo+1] = function()
            if alive(p) and p.player_classified and p.player_classified.MapExplorer==map then
                map:EnableUpdate(true)
            end
        end
    end
end

local function stop(p, msg)
    local s = sessions[p]
    if not s then return end
    sessions[p] = nil
    if s.task then s.task:Cancel() end
    if not p:IsValid() then return end
    local c = p.components
    p.Physics:Teleport(s.x,s.y,s.z)
    for _,undo in G.ipairs(s.undo) do
        local ok,err = G.pcall(undo)
        if not ok then G.print("[PureSpectator] restore failed",err) end
    end
    p.Physics:SetActive(true)
    p:Show()
    for _,tag in G.ipairs(s.tags) do p:RemoveTag(tag) end
    if c.hunger and s.resume then c.hunger:Resume() end
    if c.health and not s.invincible then c.health:SetInvincible(false) end
    if c.playercontroller and not p._despawning then c.playercontroller:Enable(true) end
    if msg and not p._despawning then reply(p,nil,msg) end
end

-- A direction is the only movement input. Distance is budgeted on the
-- server clock, so a burst of packets cannot accelerate the observer.
AddModRPCHandler(ns,"move",function(p,dx,dz)
    local s = sessions[p]
    if not s or G.type(dx) ~= "number" or G.type(dz) ~= "number" then return end
    local length = G.math.sqrt(dx*dx+dz*dz)
    if not (length > .001 and length <= 2) then return end
    local now = G.GetTime()
    local dt = G.math.min(.1, now - (s.lastmove or (now - .066)))
    if dt < .03 then return end
    s.lastmove, s.free = now, true
    local x,_,z = p.Transform:GetWorldPosition()
    local distance = speed * dt / length
    x,z = x+dx*distance,z+dz*distance
    local map = G.TheWorld.Map
    if p.components.health:IsInvincible() and allowed(x,z)
        and not map:GetPlatformAtPoint(x,z) then
        p.Physics:Teleport(x,0,z)
    end
end)

local function follow(p)
    local s = sessions[p]
    if not s then return end
    if not alive(p) or not p.components.health:IsInvincible() or not eligible(s.target) then
        stop(p,"观战结束，已返回原位")
        return
    end
    if G.GetTime() >= s.scan then
        s.scan = G.GetTime()+.5
        local reason = risk(p,false)
        if reason then stop(p,reason) return end
    end
    if s.free then
        local px,_,pz = p.Transform:GetWorldPosition()
        if not allowed(px,pz) then stop(p,"已离开可观战区域") return end
        if not G.TheWorld.Map:GetPlatformAtPoint(px,pz) then return end
    end
    local x,z = position(s.target)
    p.Physics:Teleport(x,0,z)
end

local function tick(p)
    local ok,err = G.pcall(follow,p)
    if not ok then
        G.print("[PureSpectator] follow failed",err)
        stop(p,"跟随异常，已返回原位")
    end
end

local function enter(p,t)
    local c = p.components
    local x,y,z = p.Transform:GetWorldPosition()
    local s = {x=x,y=y,z=z,target=t,tags={},undo={},scan=G.GetTime()+.5,invincible=c.health.invincible,
        resume=c.hunger and not c.hunger:IsPaused()}
    sessions[p] = s
    c.playercontroller:Enable(false)
    p:ClearBufferedAction()
    c.locomotor:Stop()
    p.Physics:Stop()
    for _,tag in G.ipairs({"pss_watching","ignorewalkableplatforms","ignorewalkableplatformdrowning","notarget","noattack","invisible","NOCLICK"}) do
        if not p:HasTag(tag) then
            s.tags[#s.tags+1] = tag
            p:AddTag(tag)
        end
    end
    if s.resume then c.hunger:Pause() end
    if not s.invincible then c.health:SetInvincible(true) end
    p:Hide()
    p.Physics:SetActive(false)
    isolate(p,s)
    s.task = p:DoPeriodicTask(.1,tick)
end

local function request(p,step)
    if step == 2 then
        local s = sessions[p]
        if s and s.free then
            s.free = false
            follow(p)
            if sessions[p] then reply(p,s.target.userid,"已恢复跟随 "..(s.target.name or s.target.userid)) end
        end
        return
    end
    if step ~= 0 and step ~= 1 and step ~= -1 then return end
    local s = sessions[p]
    if s and step == 0 then stop(p,"已返回原位") return end
    if not alive(p) or (not s and step ~= 0) then return end
    local now = G.GetTime()
    if p._pss_next and now < p._pss_next then return end
    p._pss_next = now + .25
    if access ~= false and not (access=="grant" and grants[p]==p.userid) then
        local user = G.TheNet:GetClientTableForUser(p.userid)
        if not (user and user.admin) then
            if s then stop(p) end
            return reply(p,nil,access=="grant" and "请联系同分片管理员在 Tab 玩家列表授予观战" or "仅管理员可观战")
        end
    end
    local c = p.components
    if not s and (not land(p) or not eligible(p) or p:HasTag("spawnprotection") or p:HasTag("busy")
        or p.sg:HasStateTag("busy") or p:HasTag("sleeping") or p:HasTag("riding")
        or not c.playercontroller:IsEnabled() or c.inventory:GetActiveItem()
        or (c.rider and c.rider:IsRiding()) or p.entity:GetParent()) then
        return reply(p,nil,"请在陆地站稳，放下鼠标物品后重试")
    end
    if not s then
        local reason = risk(p,true)
        if reason then return reply(p,nil,reason) end
    end
    local t = choose(p,s and s.target,step)
    if not t then
        if s then stop(p) end
        return reply(p,nil,"同一分片没有可观战的玩家")
    end
    if s then s.target,s.free = t,false else enter(p,t) end
    follow(p)
    if sessions[p] then reply(p,t.userid,"正在观战 "..(t.name or t.userid).." · 移动键自由观察，Shift+空格跟随，Shift+↑ 退出") end
end

AddModRPCHandler(ns,"request",function(p,step)
    local ok,err = G.pcall(request,p,step)
    if not ok then
        G.print("[PureSpectator] request failed",err)
        if p then stop(p,"观战异常，已退出") end
    end
end)

AddPlayerPostInit(function(p)
    if not G.TheWorld.ismastersim then return end
    -- Serialize the return point even for snapshots taken during a session.
    local save = p.GetSaveRecord
    p.GetSaveRecord = function(inst,...)
        local record,refs = save(inst,...)
        local s = sessions[inst]
        if s then
            record.x,record.y,record.z = s.x,s.y,s.z
            record.puid,record.rx,record.ry,record.rz = nil,nil,nil,nil
        end
        return record,refs
    end
    local despawn = p.OnDespawn
    p.OnDespawn = function(inst,...)
        grants[inst] = nil
        stop(inst)
        return despawn(inst,...)
    end
    local function died(inst) stop(inst,"角色状态改变，已退出观战") end
    p:ListenForEvent("death",died)
    p:ListenForEvent("ms_becameghost",died)
    p:ListenForEvent("onremove",function(inst) sessions[inst], grants[inst] = nil,nil end)
end)

-- Separate feedback from camera state: notices must never reset a live view.
AddClientModRPCHandler(ns,"notice",function(msg)
    if G.ChatHistory then G.ChatHistory:OnSystemMessage("[观战] "..msg) end
end)
local function notice(p,msg)
    SendModRPCToClient(GetClientModRPC(ns,"notice"),p.userid,msg)
end

local function action(name,label,enable)
    AddUserCommand(name,{
        prettyname=label, desc=enable and "仅授予本次同分片在线期间的观战权限。" or "撤销后将立即结束该玩家的观战。",
        permission=G.COMMAND_PERMISSION.ADMIN, usermenu=true, servermenu=false,
        confirm=true, slash=true, vote=false, cantargetadmin=false, cantargetself=false,
        params={"user"}, hasaccessfn=function() return access=="grant" end,
        serverfn=function(params,caller)
            if access~="grant" or not caller or not caller.userid then return end
            local admin=G.TheNet:GetClientTableForUser(caller.userid)
            if not (admin and admin.admin) then return end
            local p=G.UserToPlayer(params.user)
            if not p or not p:IsValid() or p._despawning or not p.userid or p.userid=="" then
                return notice(caller,"请选取当前分片内的在线玩家")
            end
            local user=G.TheNet:GetClientTableForUser(p.userid)
            if not user or user.admin or p.userid==caller.userid then return end
            grants[p]=enable and p.userid or nil
            if not enable and sessions[p] then
                stop(p,"权限已撤销，已结束观战")
            else
                notice(p,enable and "已获准观战，按 Shift+↑ 开始" or "观战权限已撤销")
            end
            notice(caller,label.." · "..(p.name or p.userid))
        end,
    })
end
action("oballow","授予观战 / Grant",true)
action("obdeny","撤销观战 / Revoke",false)

modimport("camera.lua")