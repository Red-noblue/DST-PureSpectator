local G = GLOBAL
local ns = "PureSpectatorServer"
modimport("policy.lua")
local policy = PSSPolicy
local rules = policy.rules
local serial = 0
local sessions = {}
local function reply(p, id, msg, stamp, slots, creature)
    SendModRPCToClient(GetClientModRPC(ns, "state"), p.userid, id or "", msg, rules.roam, rules.jump, stamp or "", slots or "", creature or "", rules.vitals)
end

-- Separate feedback from camera state: notices must never reset a live view.
AddClientModRPCHandler(ns,"notice",function(msg)
    PSSMessage(msg)
end)
local function notice(p,msg)
    SendModRPCToClient(GetClientModRPC(ns,"notice"),p.userid,msg)
end

local function connected(p)
    return p and p:IsValid() and not p._despawning and not p._pss_departed
        and p.userid and p.userid ~= ""
end

local function alive(p)
    return connected(p)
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
    return (rules.ocean or not m:IsOceanAtPoint(x,0,z)) and m:IsInMapBounds(x,0,z) and not m:GetVirtualRoomSetNameAtPoint(x,0,z)
        and not m:IsPointInCharlieBossArena(x,0,z)
        and not m:IsPointInWagPunkArenaAndBarrierIsUp(x,0,z) and not m:IsPointInAnyVault(x,0,z)
        and (m:IsPassableAtPoint(x,0,z) or m:IsOceanAtPoint(x,0,z))
end

-- Only offset the hidden network origin. Never replace the boss's target
-- selector, move its real target, or change the global player population.
local function exclusion(b,observer)
    local name = b.prefab
    if name=="alterguardian_phase3" then
        local rsq=G.TUNING and G.TUNING.ALTERGUARDIAN_PHASE3_SUMMONRSQ
        return G.math.sqrt(rsq or 400)+2
    end
    if name=="alterguardian_phase4_lunarrift" then
        -- Already affected players must cross the 32-unit exit boundary.
        -- During the native update false is a pending member, not absence.
        local members=b._playersindomain
        if observer and G.type(members)=="table" and members[observer]~=nil then return 34 end
        return 26 -- new entry: 24
    end
    if name=="klaus" then return (b.chomp_range or 9)+2 end
    if name=="stalker" or name=="stalker_forest" or name=="stalker_atrium" then
        return ((G.TUNING and G.TUNING.STALKER_SNARE_RANGE) or 12)+2
    end
end

local function conflict(bosses,x,z,observer)
    for _,b in G.ipairs(bosses) do
        local r=exclusion(b,observer)
        if r and not (b.components.health and b.components.health:IsDead()) then
            local bx,_,bz=b.Transform:GetWorldPosition()
            if (x-bx)^2+(z-bz)^2 < r*r then return bx,bz,r end
        end
    end
end

local function nearby(x,z)
    return G.TheSim:FindEntities(x,0,z,60,{"epic"},{"INLIMBO"})
end

local function safePoint(x,z)
    return allowed(x,z) and not G.TheWorld.Map:GetPlatformAtPoint(x,z)
end

local function guarded(x,z,px,pz,observer)
    local bosses=nearby(x,z)
    local bx,bz,r=conflict(bosses,x,z,observer)
    if not bx then return x,z end
    -- Keep a valid nearby origin through small target movements. Without
    -- this, crossing the boss centre can flip the body across the arena.
    local delta=(px-x)^2+(pz-z)^2
    if delta<30*30 and delta <= (r+1)^2 and safePoint(px,pz)
        and not conflict(bosses,px,pz,observer) then return px,pz end
    local best,ox,oz=30*30
    for i=0,15 do
        local angle=i*G.math.pi/8
        local px,pz=bx+(r+1)*G.math.cos(angle),bz+(r+1)*G.math.sin(angle)
        local d=(px-x)^2+(pz-z)^2
        if d<best and safePoint(px,pz) and not conflict(bosses,px,pz,observer) then
            best,ox,oz=d,px,pz
        end
    end
    return ox,oz
end

-- Reuse only the centre sampled in this call. A moving hull or another
-- boat can invalidate any candidate on the next tick.
local function offDeck(boat,bx,bz)
    local platform = boat.components.walkableplatform
    local radius = (platform and platform.platform_radius or 4) + 2
    for i=0,7 do
        local angle = i * G.math.pi / 4
        local px,pz = bx+radius*G.math.cos(angle),bz+radius*G.math.sin(angle)
        if safePoint(px,pz) then return px,pz end
    end
end

local function position(t)
    local x,_,z = t.Transform:GetWorldPosition()
    if not allowed(x,z) then return end
    local m = G.TheWorld.Map
    local boat = m:GetPlatformAtPoint(x,z)
    if not boat then return x,z end
    -- Keep the network origin off the passenger list. Camera stays on target.
    local bx,_,bz = boat.Transform:GetWorldPosition()
    return offDeck(boat,bx,bz)
end

local function inTransit(sg)
    if not sg then return false end
    if sg:HasStateTag("drowning") then return true end
    local name = sg.currentstate and sg.currentstate.name
    local mem = sg.statemem
    return mem and ((name=="jumpin" and mem.isteleporting)
        or (name=="forcetele" and mem.teleport_task~=nil))
end

local function targetPoint(p,following)
    if alive(p) and not sessions[p] and not p:HasTag("pss_watching") then
        local visible=p.entity:IsVisible()
        if visible or (following and inTransit(p.sg)) then
            local x,z=position(p)
            return x,z,visible
        end
    end
end

local function eligible(p)
    return targetPoint(p)~=nil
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

-- The spawner belongs to the antlion, not TheWorld. Track each live
-- component so multiple antlions and removals need no world-wide scans.
local spawners={}
AddComponentPostInit("sinkholespawner",function(spawner)
    local inst=spawner.inst
    spawners[inst]=spawner
    inst:ListenForEvent("onremove",function() spawners[inst]=nil end)
end)

local function warned(p)
    for inst,spawner in G.pairs(spawners) do
        if inst.components.sinkholespawner==spawner then
            for _,target in G.ipairs(spawner.targets or {}) do
                if target.player==p or (target.client and target.client.userid==p.userid) then
                    return true
                end
            end
        end
    end
end

-- Seasonal targets are private to the native spawners. A player picked
-- before entering spectator mode would carry that spawn to the camera.
local function seasonalWarning(timer,key)
    if not timer or not timer.GetTimeLeft or not timer.IsPaused or timer:IsPaused(key) then return false end
    local left=timer:GetTimeLeft(key)
    return left~=nil and left<=60
end

local houndMessage="猎犬预警或袭击期间暂停观战"
local function houndRisk()
    local h = G.TheWorld.components and G.TheWorld.components.hounded
    return h and (h:GetWarning() or h:GetAttacking())
end

local function inCharlieArena(p)
    local x,y,z=p.Transform:GetWorldPosition()
    return G.TheWorld.Map:IsPointInCharlieBossArena(x,y,z)
end

local function risk(p,entering)
    local c=p.components
    if entering then
        local timer=G.TheWorld.components and G.TheWorld.components.worldsettingstimer
        if seasonalWarning(timer,"deerclops_timetoattack") then return "独眼巨鹿即将来袭，请稍后再观战" end
        if seasonalWarning(timer,"bearger_timetospawn") then return "熊獾即将来袭，请稍后再观战" end
        if houndRisk() or (p._pss_houndUntil or 0)>G.GetTime() then return houndMessage end
        if warned(p) then return "蚁狮塌陷预警中，暂不能观战" end
        local x,_,z=p.Transform:GetWorldPosition()
        if conflict(nearby(x,z),x,z,p) then return "请先离开首领技能范围再观战" end
    end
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

-- Component setters may synchronously end the session before or after
-- assigning the method. The rollback must be registered first and idempotent.
local function install(s,obj,key,method,undo)
    if s.closed then return end
    s.undo[#s.undo+1]=undo
    obj[key]=method
    if s.closed then undo() return end
    return method
end

-- Scope changes to this observer's component instances. Preserve later overrides.
local function mute(s,obj,key,value)
    if not s.closed and obj and G.type(obj[key])=="function" then
        local old = G.rawget(obj,key)
        local original,muted=obj[key],true
        local function replacement(...)
            if muted then return value end
            return original(...)
        end
        return install(s,obj,key,replacement,function()
            muted=false
            if obj[key]==replacement then obj[key]=old end
        end)
    end
end

-- Never silence a publisher owned by a different player, even if a mod
-- has accidentally installed that same component on both entities.
local function foreignPublisher(p)
    local gps,share=p.components.globalposition,p.components.maprevealer
    return (gps and gps.inst and gps.inst~=p) or (share and share.inst and share.inst~=p)
end

-- Only suspend attached effect lifetimes. Character cooldowns and world
-- timers may use the same component, so never pause a player's whole timer.
local function holdEffect(s,obj,owned,save,finish)
    local previous,raw=obj.OnSave,G.rawget(obj,"OnSave")
    local held=true
    local function snapshot(self,...)
        -- The original serializer may trigger exit after copying the state.
        local patch=held and owned()
        local data,refs=previous(self,...)
        if patch then save(self,data,...) end
        return data,refs
    end
    return install(s,obj,"OnSave",snapshot,function()
        held=false
        if obj.OnSave==snapshot then obj.OnSave=raw end
        if owned() then finish() end
    end)
end

-- Ordinary food and healing effects share two expiry names across mods.
-- Only opt in to nonstandard names when we know the attached prefab too.
-- A single timer could otherwise be a cooldown, an explosion or a pulse.
local customExpiry={
    umdebuff_moonburn="moonburnduration",
    umdebuff_pyre_toxin="pyretoxinduration",
    walterbonus_buff="walterbonus_timer",
    shockstundebuff="stunover",
    shockstundebuffimmunity="immunityover",
    wixie_stinkdebuff="stinkyover",
}

-- Timer:LongUpdate calls SetTimeLeft even on paused timers. Shield only
-- the slots we paused, only during that call. An explicit refresh outside
-- a time skip must still take effect, including on the same timer object.
local function protectTimeSkips(s,timer,slots)
    local update,set=timer.LongUpdate,timer.SetTimeLeft
    if not update or not set then return end
    local depth=0
    local function hook(key,fn)
        local raw=G.rawget(timer,key)
        return install(s,timer,key,fn,function()
            slots=nil
            if timer[key]==fn then timer[key]=raw end
        end)
    end
    local function finish(ok,...)
        depth=depth-1
        if not ok then G.error((...)) end
        return ...
    end
    hook("SetTimeLeft",function(self,name,...)
        if depth>0 and slots and slots[name] and slots[name]() then return end
        return set(self,name,...)
    end)
    hook("LongUpdate",function(self,...)
        if not slots then return update(self,...) end
        depth=depth+1
        return finish(G.pcall(update,self,...))
    end)
end

local function freezeTimer(s,buff,timer,key)
    local slot=timer.timers[key]
    if not slot or slot.paused then return end
    local paused=false
    local function held()
        return paused and buff:IsValid() and buff.components.timer==timer
            and timer.timers[key]==slot and slot.paused
    end
    local function save(_,data)
        local saved=data and data.timers and data.timers[key]
        if saved and timer.timers[key]==slot then saved.paused=false end
    end
    local function resume() timer:ResumeTimer(key) end
    if not holdEffect(s,timer,held,save,resume) or timer.timers[key]~=slot or slot.paused then return end
    paused=true
    timer:PauseTimer(key)
    if not held() then return end
    if s.closed then resume() else return held end
end

-- A one-shot task has no native pause. Leave the attached state intact,
-- remember only the remaining time and let its owner rebuild the callback.
local function holdDeadline(s,obj,key,current,patch,restart)
    local task=obj[key]
    if s.closed or G.type(task)~="table" or G.type(task.Cancel)~="function"
        or G.type(obj.OnSave)~="function" then return end
    local ok,left=G.pcall(G.GetTaskRemaining,task)
    if not ok or G.type(left)~="number" or not (left>0 and left<G.math.huge) then return end
    local function owned() return obj[key]==nil and current() end
    local function save(_,...) patch(left,...) end
    local function resume() restart(left) end
    if holdEffect(s,obj,owned,save,resume) and obj[key]==task and current() then
        obj[key]=nil
        task:Cancel()
    end
end

local function freezeEffect(p,s,debuffs,name,buff)
    if not buff or buff==p or not buff.components then return end
    local attached,timer=buff.components.debuff,buff.components.timer
    if attached and attached.target and attached.target~=p then return end
    if (buff.prefab=="nightvision_buff" or buff.prefab=="ghostvision_buff")
        and buff.task and G.type(buff.OnLoad)=="function" then
        local function current()
            return buff:IsValid() and debuffs:GetDebuff(name)==buff
        end
        local function save(left,_,record)
            if record and record.remaining==nil then record.remaining=left end
        end
        holdDeadline(s,buff,"task",current,save,function(left) buff:OnLoad({remaining=left}) end)
    elseif timer and timer~=p.components.timer and (not timer.inst or timer.inst==buff)
        and timer.timers and timer.OnSave and timer.PauseTimer and timer.ResumeTimer then
        local slots={}
        for _,key in G.ipairs({"buffover","regenover",customExpiry[buff.prefab]}) do
            if s.closed then return end
            slots[key]=freezeTimer(s,buff,timer,key)
        end
        if not s.closed and G.next(slots) then protectTimeSkips(s,timer,slots) end
    end
end

-- All native warming and cooling meals use one expiry task, regardless
-- of recipe. Keep the effect itself in place and suspend only its end.
local function freezeMeal(p,s,temp)
    if not temp or (temp.inst and temp.inst~=p) or not temp.bellytask
        or G.type(temp.SetTemperatureInBelly)~="function" then return end
    local delta,due=temp.bellytemperaturedelta,temp.bellytime
    if G.type(delta)~="number" or G.type(due)~="number" then return end
    local function current()
        return p:IsValid() and p.components.temperature==temp
            and temp.bellytime==due and temp.bellytemperaturedelta==delta
    end
    local function save(left,data)
        -- Exit or refresh can happen between copying the record and returning it.
        if data and data.bellytemperaturedelta==delta and data.bellytime==due-G.GetTime() then
            data.bellytime=left
        end
    end
    holdDeadline(s,temp,"bellytask",current,save,function(left)
        temp:SetTemperatureInBelly(delta,left)
    end)
end

local function freezeEffects(p,s)
    local debuffs=p.components.debuffable
    if not debuffs or not debuffs.debuffs then return end
    for name,entry in G.pairs(debuffs.debuffs) do
        if sessions[p]~=s then return end
        freezeEffect(p,s,debuffs,name,entry.inst)
    end
end

-- Keep the native decay task running so a save never serializes a paused item.
-- A transferred item may outlive two overlapping spectator sessions.
-- Share a wrapper only while it is still the installed method.
local itemOwners=G.setmetatable({}, {__mode="k"})
local function freezeItems(p,s,container,seen)
    if sessions[p]~=s or not container or not container.ForEachItem or seen[container] then return end
    seen[container]=true
    container:ForEachItem(function(item)
        if sessions[p]~=s or seen[item] or not item.components then return end
        seen[item]=true
        local c=item.components
        local function guard(component,key)
            if sessions[p]~=s or not component or G.type(component[key])~="function" then return end
            local wrapper=component[key]
            local guardState=itemOwners[wrapper]
            local shared=guardState~=nil
            if not shared then
                local old=wrapper
                guardState={raw=G.rawget(component,key),owners={}}
                wrapper=function(self,...)
                    if G.next(guardState.owners)==nil then return old(self,...) end
                    local inv=c.inventoryitem
                    if inv and inv.GetGrandOwner and guardState.owners[inv:GetGrandOwner()] then return 0 end
                    return old(self,...)
                end
                itemOwners[wrapper]=guardState
            end
            if s.closed then return end
            guardState.owners[p]=s.serial
            local function release()
                if guardState.owners[p]==s.serial then guardState.owners[p]=nil end
                if G.next(guardState.owners)==nil and component[key]==wrapper then
                    component[key]=guardState.raw
                end
            end
            if shared then s.undo[#s.undo+1]=release
            else install(s,component,key,wrapper,release) end
        end
        guard(c.perishable,"CalcModifier_Internal")
        -- The native perish update cools hot food even at zero decay.
        if c.edible and G.type(c.edible.temperaturedelta)=="number" and c.edible.temperaturedelta>0 then
            guard(c.edible,"AddChill")
        end
        guard(c.fueled,"DoDelta")
        guard(c.finiteuses,"Use")
        guard(c.armor,"TakeDamage")
        freezeItems(p,s,c.container,seen)
    end)
end

-- All temporary methods belong to one session, even when their component
-- outlives its player. Undo in reverse installation order (nested save hooks).
local function releaseChanges(s)
    local ok=true
    local undo=s.undo
    s.undo={}
    for i=#undo,1,-1 do
        local restored,err=G.pcall(undo[i])
        if not restored then
            ok=false
            G.print("[PureSpectator] component restore failed",err)
        end
    end
    return ok
end

local function isolate(p,s)
    local c = p.components
    -- Respect all other area queries and any later wrapper installed by a mod.
    local area=c.areaaware
    if area and area.CurrentlyInTag then
        local old,raw=area.CurrentlyInTag,G.rawget(area,"CurrentlyInTag")
        local function check(self,tag,...)
            if tag=="nohasslers" and sessions[p]==s then return true end
            return old(self,tag,...)
        end
        install(s,area,"CurrentlyInTag",check,function()
            if area.CurrentlyInTag==check then area.CurrentlyInTag=raw end
        end)
    end
    mute(s,c.sanityaura,"GetAura",0)
    mute(s,c.sanityaura,"GetBaseAura",0)
    s.gps,s.revealer=c.globalposition,c.maprevealer
    s.gpsUpdate=mute(s,s.gps,"OnUpdate")
    s.reveal=mute(s,s.revealer,"RevealMapToPlayer")
    local map = p.player_classified and p.player_classified.MapExplorer
    if s.closed then return end
    s.map=map
    if map then
        s.undo[#s.undo+1] = function()
            if alive(p) and p.player_classified and p.player_classified.MapExplorer==map then
                map:EnableUpdate(true)
            end
        end
        map:EnableUpdate(false)
    end
end

local function sync(p,s,msg,keepMove)
    -- Only the first movement changes follow into free view. Allow keys
    -- already in flight until the new view is acknowledged or one second passes.
    s.previousMove=keepMove and s.stamp or nil
    s.moveDeadline=keepMove and G.GetTime()+1 or nil
    s.retrySight=nil
    local id = s.target and s.target.userid or ""
    -- A delayed timeout must not cancel a later view of the same user.
    s.view=(s.view or 0)+1
    s.stamp=s.serial..":"..s.view
    s.viewId=s.free and ("@"..id) or id
    local m=s.marks
    local slots=m and ((m[1] and "1" or "0")..(m[2] and "1" or "0")..(m[3] and "1" or "0"))
    reply(p,s.viewId,msg or "",s.stamp,slots,s.creature and s.creature.prefab)
end

-- Never save a camera coordinate. Recheck terrain on each snapshot and exit.
local function returnLand(x,z)
    local m=G.TheWorld.Map
    return safePoint(x,z) and not m:IsOceanAtPoint(x,0,z)
        and (not m.IsPointNearHole or not m:IsPointNearHole(G.Vector3(x,0,z)))
end

local function landing(s)
    if returnLand(s.x,s.z) then return s.x,s.y,s.z end
    for _,r in G.ipairs({2,4,8,16,32}) do
        for i=0,15 do
            local angle=i*G.math.pi/8
            local x,z=s.x+r*G.math.cos(angle),s.z+r*G.math.sin(angle)
            if returnLand(x,z) then return x,0,z end
        end
    end
    -- Scatter worlds rotate their spawn list. Reuse the first valid fallback.
    if s.fallback and returnLand(s.fallback.x,s.fallback.z) then
        return s.fallback.x,s.fallback.y,s.fallback.z
    end
    local spawn=G.TheWorld.components and G.TheWorld.components.playerspawner
    if spawn then
        local x,y,z=spawn:GetAnySpawnPoint()
        if x and z and returnLand(x,z) then
            s.fallback={x=x,y=y,z=z}
            return x,y,z
        end
    end
    return s.x,s.y,s.z
end

local function returnPoint(s)
    local ok,x,y,z=G.pcall(landing,s)
    if ok then return x,y,z end
    G.print("[PureSpectator] return terrain unavailable",x)
    return s.x,s.y,s.z
end

-- Woodie marks a full moon as handled before calling SetPercent. If the
-- meter was frozen at zero, the native transformation has not happened yet.
local function pendingMoon(p,s)
    local w=s.wereness
    return p.prefab=="woodie" and p.fullmoontriggered and w and w==p.components.wereness
        and G.TheWorld.state.isfullmoon and w.GetWereMode and w.GetPercent
        and w:GetWereMode()=="fullmoon" and w:GetPercent()==0
end

local function resumeMoon(p,s)
    if not pendingMoon(p,s) then return end
    if p._despawning or p._pss_departed then
        p.fullmoontriggered=nil -- native load rechecks the moon on the destination shard
    elseif alive(p) and not p:HasTag("player_lunar_aligned") then
        s.wereness:SetPercent(1,true)
        s.wereness:StartDraining()
    end
end

-- The native setters can dispatch an exit before they finish their write.
-- Check the actual state on both sides and never touch a replacement.
local function resumeHunger(p,s)
    if s.paused and p.components.hunger==s.hunger and s.hunger:IsPaused() then
        s.hunger:Resume()
    end
end

local function releaseImmunity(p,s)
    if s.protected and p.components.health==s.health and s.health.invincible then
        s.health:SetInvincible(false)
    end
end

local function stop(p, msg)
    local s = sessions[p]
    if not s then return end
    sessions[p] = nil
    s.closed=true
    -- Each restoration is independent. A broken component must not leave
    -- the rest of the player hidden, invulnerable or without controls.
    local failed=false
    local function restore(name,fn,...)
        local ok,err=G.pcall(fn,...)
        if not ok then
            failed=true
            G.print("[PureSpectator] restore failed",name,err)
        end
        return ok
    end
    if s.task then restore("timer",s.task.Cancel,s.task) end
    if not p:IsValid() then releaseChanges(s) return end
    local c = p.components
    local x,y,z=returnPoint(s)
    local landed=restore("return",p.Physics.Teleport,p.Physics,x,y,z)
    if not landed and p.Transform.SetPosition then
        landed=restore("transform",p.Transform.SetPosition,p.Transform,x,y,z)
    end
    if msg and (x~=s.x or z~=s.z) then msg="原落点已不可用，已在其他陆地结束观战" end
    -- Keep attributes and map publishing suspended until we have landed.
    if not releaseChanges(s) then failed=true end
    if s.disabled then restore("physics",p.Physics.SetActive,p.Physics,true) end
    if s.hidden then restore("visibility",p.Show,p) end
    for _,tag in G.ipairs(s.tags) do restore(tag,p.RemoveTag,p,tag) end
    restore("hunger",resumeHunger,p,s)
    restore("health",releaseImmunity,p,s)
    if c.playercontroller==s.controller and not p._despawning then
        restore("controls",s.controller.Enable,s.controller,true)
    end
    if s.wereness then restore("full moon",resumeMoon,p,s) end
    if msg and not p._despawning then
        if failed then msg=landed and "恢复未完全成功，请检查角色状态" or "未能归位，请联系管理员" end
        restore("state",reply,p,nil,msg)
    end
end

local function returnReason(p,s)
    if houndRisk() then return houndMessage end
    -- A new publisher could send the hidden body's position. Stop without
    -- overwriting the new component or another mod's replacement method.
    local c=p.components
    if c.sanity~=s.sanity or c.moisture~=s.moisture or c.temperature~=s.temperature
        or c.wereness~=s.wereness or c.oldager~=s.oldager
        or c.playercontroller~=s.controller or c.health~=s.health or c.hunger~=s.hunger then
        return "角色组件已变化，已结束观战"
    end
    if foreignPublisher(p) or c.globalposition~=s.gps or c.maprevealer~=s.revealer
        or (s.gps and s.gps.OnUpdate~=s.gpsUpdate)
        or (s.revealer and s.revealer.RevealMapToPlayer~=s.reveal)
        or (p.player_classified and p.player_classified.MapExplorer)~=s.map then
        return "地图共享组件已变更，已结束观战"
    end
    if alive(p) and (inCharlieArena(p) or (not s.free and alive(s.target) and inCharlieArena(s.target))) then
        return "暗影女王战场禁止观战，已返回原位"
    end
end

-- Keep the original player for resume. A creature never becomes a user.
local species={boat=true,rabbit=true,chester=true,glommer=true,beefalo=true,dragonfly=true}
PSSSpecies=species
local function creaturePoint(p,v)
    if G.type(v)~="table" or not v.GUID or G.Ents[v.GUID]~=v or not species[v.prefab]
        or not v:IsValid() or not v.Network or v:IsAsleep() or not v.entity:IsVisible()
        or v.entity:GetParent() or v:HasTag("INLIMBO") or v:HasTag("NOCLICK")
        or v:HasTag("player") or v:HasTag("invisible") or not v.components.health
        or v.components.health:IsDead() then return end
    local x,_,z=v.Transform:GetWorldPosition()
    if v.prefab=="boat" then
        local map=G.TheWorld.Map
        -- Only the hull check includes water covered by platforms.
        if not rules.ocean or not v.components.walkableplatform or not v.components.hullhealth
            or not map:IsOceanAtPoint(x,0,z,true) or map:GetPlatformAtPoint(x,z)~=v
            or conflict(nearby(x,z),x,z,p) then return end
        if not allowed(x,z) then return end
        local bx,bz=offDeck(v,x,z)
        if bx and not conflict(nearby(bx,bz),bx,bz,p) then return bx,bz,x,z end
        return
    end
    if safePoint(x,z) and not conflict(nearby(x,z),x,z,p) then return x,z,x,z end
end

local function trackCreature(p,s,dx,dz)
    local x,z=creaturePoint(p,s.creature)
    if not x then return false end
    local ox,oz=s.ox+dx,s.oz+dz
    if ox*ox+oz*oz>12*12 then return true end
    local tx,tz=x+ox,z+oz
    if (ox~=0 or oz~=0) and (not safePoint(tx,tz) or conflict(nearby(tx,tz),tx,tz,p)) then
        if dx~=0 or dz~=0 then return true end
        tx,tz,ox,oz=x,z,0,0
    end
    s.ox,s.oz=ox,oz
    local px,_,pz=p.Transform:GetWorldPosition()
    if tx~=px or tz~=pz then p.Physics:Teleport(tx,0,tz) end
    return true
end

-- A direction is the only movement input. Distance is budgeted on the
-- server clock, so a burst of packets cannot accelerate the observer.
AddModRPCHandler(ns,"move",function(p,dx,dz,percent,stamp)
    if percent==nil then percent=100 end
    if G.type(percent)~="number" or not (percent>=10 and percent<=100) then return end
    local s = sessions[p]
    if not s or not stamp then return end
    if stamp~=s.stamp and (stamp~=s.previousMove or G.GetTime()>=s.moveDeadline) then return end
    if warned(p) or not rules.roam or G.type(dx) ~= "number" or G.type(dz) ~= "number" then return end
    local danger=returnReason(p,s)
    if danger then return stop(p,danger) end
    if not policy.can(p) or not alive(p) or not p.components.health:IsInvincible() then
        return stop(p,"观战权限或保护已失效")
    end
    local length = G.math.sqrt(dx*dx+dz*dz)
    if not (length > .001 and length <= 2) then return end
    local now = G.GetTime()
    local dt = G.math.min(.1, now - (s.lastmove or (now - .066)))
    if dt < .03 then return end
    if stamp==s.stamp then s.previousMove=nil end
    s.lastmove = now
    if not s.free then
        s.free = true
        sync(p,s,"自由移动",true)
    end
    local x,_,z = p.Transform:GetWorldPosition()
    local distance = rules.speed * dt / length * (percent/100)
    if s.creature then
        if rules.jump then
            trackCreature(p,s,dx*distance,dz*distance)
        end
        return
    end
    x,z = x+dx*distance,z+dz*distance
    local map = G.TheWorld.Map
    if allowed(x,z)
        and not map:GetPlatformAtPoint(x,z) and not conflict(nearby(x,z),x,z,p) then
        p.Physics:Teleport(x,0,z)
    end
end)

-- The native spawner sets _despawning before a 13-frame fade. OnDespawn
-- receives migration data only after that fade, later than the next follow tick.
AddPrefabPostInit("world",function(w)
    if not w.ismastersim then return end
    w:ListenForEvent("ms_playerdespawnandmigrate",function(_,data)
        local p=G.type(data)=="table" and data.player
        if G.type(p)=="table" and data.worldid and p.userid then
            p._pss_migrationUntil=G.GetTime()+2
        end
    end)
end)
local function lostTarget(t)
    if t._pss_migrating or (t._despawning and G.GetTime()<(t._pss_migrationUntil or 0)) then
        return "目标正在切换分片"
    end
    if not t:IsValid() or t._despawning or t._pss_departed then return "目标已离开当前分片" end
    if G.IsEntityDeadOrGhost(t) then return "被观战玩家已死亡" end
end

local function follow(p)
    local s = sessions[p]
    if not s then return end
    local danger=returnReason(p,s)
    if danger then return stop(p,danger) end
    if not alive(p) or not p.components.health:IsInvincible() then
        stop(p,"角色保护失效，已返回原位")
        return
    end
    local lost=not s.free and lostTarget(s.target)
    if lost or G.GetTime() >= s.scan then
        s.scan = G.GetTime()+.5
        if not policy.can(p) or (s.free and not rules.roam) then
            stop(p,"观战权限或规则已变更") return
        end
        if s.free and s.target and not eligible(s.target) then
            s.target = nil
            sync(p,s,"原目标不可用，继续自由观战")
        end
        local reason = risk(p,false)
        if reason then stop(p,reason) return end
    end
    if lost then
        local x,_,z=p.Transform:GetWorldPosition()
        if not rules.roam or not safePoint(x,z) or conflict(nearby(x,z),x,z,p) then
            return stop(p,lost.."，已返回原位")
        end
        s.target,s.free,s.transitUntil=nil,true,nil
        sync(p,s,lost.."，已切换为自由观战")
    end
    -- Resolve the target after risk checks, once for this observer and tick.
    -- Never cache a boat offset or a permission decision across ticks.
    local x,z,visible
    if not s.free then
        x,z,visible=targetPoint(s.target,true)
        if not x then return stop(p,"目标暂不可观战，已返回原位") end
    end
    -- Hold the warning at its current location instead of carrying it to
    -- another player. Keep validating arena boundaries and exit permissions.
    local locked=warned(p)
    if locked and not s.locked then
        s.free,s.creature=true,nil
        sync(p,s,"蚁狮塌陷锁定，暂停移动。预警结束后可重新跟随")
    elseif s.locked and not locked then
        notice(p,"塌陷锁定已解除，可移动或重新跟随")
    end
    s.locked=locked
    if s.free or not visible then
        local px,_,pz = p.Transform:GetWorldPosition()
        if conflict(nearby(px,pz),px,pz,p) then stop(p,"首领靠近，已返回原位") return end
        if not allowed(px,pz) then stop(p,"已离开可观战区域") return end
        if G.TheWorld.Map:GetPlatformAtPoint(px,pz) then stop(p,"已离开自由观战区域") return end
        if s.creature and (not rules.jump or not rules.roam or not trackCreature(p,s,0,0)) then
            s.creature=nil
            sync(p,s,"目标跟随已停止，继续自由观战")
        end
        if s.free then return end
    end
    -- Drowning, wormholes and teleport staffs temporarily hide players.
    -- Hold the last safe origin, without admitting new hidden targets.
    if not visible then
        s.transitUntil = s.transitUntil or G.GetTime()+6
        if G.GetTime() >= s.transitUntil then stop(p,"目标长时间不可见，已返回原位") end
        return
    end
    s.transitUntil = nil
    local px,py,pz = p.Transform:GetWorldPosition()
    if x then x,z=guarded(x,z,px,pz,p) end
    if not x then stop(p,"首领附近没有安全观战位置，已返回原位") return end
    if px~=x or py~=0 or pz~=z then p.Physics:Teleport(x,0,z) end
end

-- At most one query per watched player per second. Only two public visual
-- flags cross the wire. Never trust a client to name a viewer or a target.
local sightToken=0
local weakComponent={__mode="v"}
local samples=G.setmetatable({}, {__mode="k"})
AddModRPCHandler(ns,"sight",function(p,token,bits)
    local a=samples[p]
    if not a or not a.pending or token~=a.pending or G.GetTime()-a.asked>1 then return end
    local n,g=policy.unpackSight(bits)
    if n==nil then return end
    a.pending=nil
    a.at,a.night,a.goggles=G.GetTime(),n,g
end)
local function askSight(t,token)
    SendModRPCToClient(GetClientModRPC(ns,"askSight"),t.userid,token)
end
local function sampleSight(p,s)
    local t=s.target
    if s.free or not t then return end
    local v=t.components and t.components.playervision
    if not v then
        samples[t]=nil
        if s.night or s.goggles then
            SendModRPCToClient(GetClientModRPC(ns,"sight"),p.userid,s.stamp,0)
            s.night,s.goggles=false,false
        end
        return
    end
    local now=G.GetTime()
    if s.sightStamp==s.stamp and now<(s.nextSight or 0) then return end
    s.nextSight=now+.25
    local a=samples[t]
    if not a or a.component~=v then a=G.setmetatable({component=v},weakComponent) samples[t]=a end
    if not a.asked or now-a.asked>=1 then
        sightToken=sightToken%2147483647+1
        a.asked,a.pending=now,sightToken
        -- Keep the rate limit and continue to server fallback even on send errors.
        if not G.pcall(askSight,t,a.pending) then a.pending=nil end
    end
    local n,g
    if a.at and now-a.at<2 then n,g=a.night,a.goggles
    else n,g=v:HasNightVision()==true,v:HasGoggleVision()==true end
    if s.sightStamp~=s.stamp or n~=s.night or g~=s.goggles then
        s.sightStamp,s.night,s.goggles=s.stamp,n,g
        SendModRPCToClient(GetClientModRPC(ns,"sight"),p.userid,s.stamp,policy.packSight(n,g))
    end
end

local function tick(p)
    local ok,err = G.pcall(follow,p)
    if not ok then
        G.print("[PureSpectator] follow failed",err)
        stop(p,"跟随异常，已返回原位")
    end
end

local function freezePlayer(p,s)
    local c=p.components
    if c.hunger and not c.hunger:IsPaused() then
        s.paused=true
        c.hunger:Pause()
        if sessions[p]~=s then
            if p:IsValid() and not sessions[p] then resumeHunger(p,s) end
            return
        end
    end
    if not c.health.invincible then
        s.protected=true
        c.health:SetInvincible(true)
        if sessions[p]~=s then
            if p:IsValid() and not sessions[p] then releaseImmunity(p,s) end
            return
        end
    end
    for _,key in G.ipairs({"sanity","temperature","moisture","wereness"}) do
        mute(s,c[key],"OnUpdate")
        mute(s,c[key],"LongUpdate")
        mute(s,c[key],"DoDelta",0)
    end
    mute(s,c.wereness,"SetPercent")
    -- Wanda consumes pending damage/healing before calling Health:DoDelta.
    -- Preserve the queue as well as the fraction of the current year.
    mute(s,c.oldager,"OnUpdate")
    mute(s,c.oldager,"LongUpdate")
    mute(s,c.oldager,"OnTakeDamage",true)
    mute(s,c.oldager,"FastForwardDamageOverTime")
    mute(s,c.hunger,"DoDelta",0)
    mute(s,c.health,"DoDelta",0)
    freezeMeal(p,s,c.temperature)
    freezeEffects(p,s)
    freezeItems(p,s,c.inventory,{})
end

local function enter(p,t)
    local c = p.components
    local x,y,z = p.Transform:GetWorldPosition()
    serial = serial+1
    local s = {x=x,y=y,z=z,target=t,free=t==nil,serial=serial,started=G.GetTime(),tags={},undo={},scan=G.GetTime()+.5,
        controller=c.playercontroller,health=c.health,hunger=c.hunger,
        sanity=c.sanity,temperature=c.temperature,moisture=c.moisture,wereness=c.wereness,oldager=c.oldager}
    sessions[p] = s
    -- Hooks may synchronously dispatch death, despawn or a warning.
    -- Never continue mutating a player after stop() has already restored it.
    c.playercontroller:Enable(false)
    if sessions[p]~=s then return end
    p:ClearBufferedAction()
    if sessions[p]~=s then return end
    c.locomotor:Stop()
    if sessions[p]~=s then return end
    p.Physics:Stop()
    if sessions[p]~=s then return end
    for _,tag in G.ipairs({"pss_watching","ignorewalkableplatforms","ignorewalkableplatformdrowning","notarget","noattack","invisible","noplayerindicator","NOCLICK"}) do
        if not p:HasTag(tag) then
            s.tags[#s.tags+1] = tag
            p:AddTag(tag)
            if sessions[p]~=s then return end
        end
    end
    freezePlayer(p,s)
    if sessions[p]~=s then return end
    s.hidden=true
    p:Hide()
    if sessions[p]~=s then return end
    s.disabled=true
    p.Physics:SetActive(false)
    if sessions[p]~=s then return end
    isolate(p,s)
    if sessions[p]~=s then return end
    local task = p:DoPeriodicTask(.1,function(inst)
        if sessions[inst]==s then tick(inst) end
        if sessions[inst]==s and (not s.retrySight or G.GetTime()>=s.retrySight) then
            local ok,err=G.pcall(sampleSight,inst,s)
            if ok then
                s.retrySight=nil
            else
                if not s.retrySight then G.print("[PureSpectator] vision unavailable",err) end
                s.retrySight=G.GetTime()+1
                s.sightStamp=nil
            end
        end
    end)
    if sessions[p]~=s then task:Cancel() return end
    s.task=task
    return s
end

local function find(id)
    if G.type(id)~="string" or id=="" then return end
    for _,p in G.ipairs(G.AllPlayers) do
        if p.userid==id and connected(p) then return p end
    end
end

-- Only a slot number crosses the network. Never overwrite the return point.
local function bookmark(p,s,op,id,stamp)
    if not s or not s.free or not s.stamp or stamp~=s.stamp
        or (id~=1 and id~=2 and id~=3) then return end
    if not rules.roam or not policy.can(p) or not p.components.health:IsInvincible() then
        return stop(p,"观战权限或保护已失效")
    end
    if not rules.jump then return notice(p,"服务器未开放机位传送") end
    local now=G.GetTime()
    if p._pss_next and now<p._pss_next then return end
    p._pss_next=now+.25
    local function safe(x,z)
        return safePoint(x,z) and not conflict(nearby(x,z),x,z,p)
    end
    local x,_,z=p.Transform:GetWorldPosition()
    if not safe(x,z) then return stop(p,"当前位置不安全，已结束观战") end
    s.marks=s.marks or {}
    local m=s.marks[id]
    if op=="mark" then
        s.marks[id]={world=G.TheWorld,x=x,z=z}
        return sync(p,s,"已收藏机位 "..id)
    end
    if not m then return notice(p,"该机位尚未收藏") end
    if m.world~=G.TheWorld or not safe(m.x,m.z) then
        s.marks[id]=nil
        return sync(p,s,"机位 "..id.." 已失效，请重新收藏")
    end
    s.creature=nil
    p.Physics:Teleport(m.x,0,m.z)
    sync(p,s,"已返回机位 "..id)
end

local function request(p,step,id,stamp)
    local s = sessions[p]
    if step=="missing" then
        if s and stamp and s.stamp==stamp and s.viewId==id then
            stop(p,"目标同步超时，已返回原位")
        end
        return
    end
    if step=="exit" or (s and step==0) then return stop(p,"已返回原位") end
    if not alive(p) then return end
    local danger=s and returnReason(p,s)
    if danger then return stop(p,danger) end
    if s and warned(p) then return notice(p,"蚁狮塌陷锁定，暂不能移动") end
    if step=="creature" then
        if not s or not stamp or stamp~=s.stamp or not rules.jump or not rules.roam
            or not p.components.health:IsInvincible() or not policy.can(p) then return end
        local now=G.GetTime()
        if p._pss_next and now<p._pss_next then return end
        p._pss_next=now+.25
        if id=="" and s.creature then
            s.creature=nil
            return sync(p,s,"已解除目标跟随")
        end
        local _,_,x,z=creaturePoint(p,id)
        local px,_,pz=p.Transform:GetWorldPosition()
        if not x or (x-px)^2+(z-pz)^2>400 then return notice(p,"请指向附近可跟随的生物或木船") end
        s.creature,s.free,s.ox,s.oz=id,true,0,0
        follow(p)
        if sessions[p]==s and s.creature then sync(p,s,"目标跟随中，使用移动键调整位置") end
        return
    end
    if step=="mark" or step=="recall" then return bookmark(p,s,step,id,stamp) end
    if step==2 then
        if not s or not s.free then return end
        if not eligible(s.target) then return notice(p,"请先选择观战目标") end
        step,id="watch",s.target.userid
    end
    if step~=0 and step~="watch" and step~="free" and step~="jump"
        and not (s and (step==1 or step==-1)) then return end
    if not policy.can(p) then
        if s then stop(p) end
        return reply(p,nil,"请联系管理员授予观战权限")
    end
    if step=="free" and not rules.roam then return notice(p,"未开放自由观战") end
    if step=="jump" and (not s or not s.free or not rules.jump) then return end
    local now = G.GetTime()
    if p._pss_next and now < p._pss_next then return end
    p._pss_next = now + .25
    if not s and rules.limit>0 then
        local n=0
        for _ in G.pairs(sessions) do n=n+1 end
        if n>=rules.limit then return notice(p,"观战人数已满") end
    end
    local c = p.components
    if not s and (not land(p) or not eligible(p) or p:HasTag("spawnprotection") or p:HasTag("busy")
        or p.sg:HasStateTag("busy") or p:HasTag("sleeping") or p:HasTag("riding")
        or not c.playercontroller:IsEnabled() or c.inventory:GetActiveItem()
        or (c.rider and c.rider:IsRiding()) or p.entity:GetParent()) then
        return reply(p,nil,"请在陆地站稳，放下鼠标物品后重试")
    end
    if not s then
        if foreignPublisher(p) then return reply(p,nil,"地图组件归属异常，暂不能观战") end
        local reason = risk(p,true)
        if reason then return reply(p,nil,reason) end
    end
    local t
    if step=="free" then
        if s then s.free,s.creature=true,nil else s=enter(p,nil) end
        if s then sync(p,s,"自由观战") end
        return
    elseif step=="watch" or step=="jump" then
        t=find(id)
        if alive(t) and inCharlieArena(t) then return notice(p,"目标位于暗影女王战场，暂不能观战") end
        if t==p or not eligible(t) then return notice(p,"目标已离线或当前不可观战") end
    else
        t=choose(p,s and s.target,step)
    end
    if not t then return notice(p,"同一分片没有可观战的玩家") end
    if rules.notify and (not s or s.target~=t or s.free) then
        notice(t,(p.name or p.userid).." 正在观战你")
    end
    if s then s.target,s.free,s.transitUntil,s.creature=t,false,nil,nil elseif not enter(p,t) then return end
    follow(p)
    s=sessions[p]
    if s then
        s.free=step=="jump"
        sync(p,s,(s.free and "已传送至 " or "正在跟随 ")..(t.name or t.userid))
    end
end

AddModRPCHandler(ns,"request",function(p,step,id,stamp)
    local ok,err = G.pcall(request,p,step,id,stamp)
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
        -- A component save hook may end observation after coordinates were captured.
        local s = sessions[inst]
        local moon=s and pendingMoon(inst,s)
        local record,refs = save(inst,...)
        if moon and record.data then record.data.fullmoontriggered=nil end
        s = s or sessions[inst]
        if s then
            record.x,record.y,record.z = returnPoint(s)
            record.puid,record.rx,record.ry,record.rz = nil,nil,nil,nil
        end
        return record,refs
    end
    local despawn = p.OnDespawn
    p.OnDespawn = function(inst,...)
        inst._pss_departed=true
        inst._pss_migrating=G.type((...))=="table"
        policy.forget(inst)
        stop(inst)
        return despawn(inst,...)
    end
    local function died(inst) stop(inst,"角色状态改变，已退出观战") end
    -- Includes delayed individual warnings, which may not set the global flag.
    p:ListenForEvent("houndwarning",function(inst)
        -- Private warning pulses can be up to nine seconds apart.
        if not houndRisk() then inst._pss_houndUntil=G.GetTime()+10 end
        stop(inst,houndMessage)
    end)
    p:ListenForEvent("death",died)
    p:ListenForEvent("ms_becameghost",died)
    p:ListenForEvent("onremove",function(inst)
        -- Removal can bypass OnDespawn. Retire hooks without returning the player.
        inst._pss_departed=true
        local s=sessions[inst]
        sessions[inst]=nil
        if s then s.closed=true releaseChanges(s) end
        policy.forget(inst)
        if s and s.task then G.pcall(s.task.Cancel,s.task) end
    end)
end)

local receipt=0
local function snapshot(p,ack,now)
    local level,can = policy.panelAccess(p)
    local data = {rank=level, version=policy.version(), rules=rules, rows={},
        can=can, cave=G.TheWorld:HasTag("cave"), active=sessions[p]~=nil}
    for _,v in G.ipairs(G.AllPlayers) do
        if connected(v) then
            local row = {id=v.userid,available=v~=p and eligible(v) or false}
            if level>0 then
                row.rank,row.grant = v==p and level or policy.rank(v),policy.grant(v)
                local s=sessions[v]
                if s then
                    row.serial,row.free=s.serial,s.free
                    row.elapsed=G.math.floor(now-s.started)
                    row.target=s.target and s.target.userid
                end
            end
            if level>0 or row.available then data.rows[#data.rows+1]=row end
        end
    end
    G.table.sort(data.rows,function(a,b) return a.id<b.id end)
    -- Always rebuild visibility and permissions. Skip encoding only when this
    -- player acknowledged this very snapshot. No client can opt out of checks.
    local last=p._pss_panel
    if last and ack==last.data.receipt and now<last.expires
        and policy.samePanel(last.data,data) then return end
    receipt=receipt+1
    data.receipt=G.tostring(receipt)
    SendModRPCToClient(GetClientModRPC(ns,"panel"),p.userid,G.json.encode(data))
    p._pss_panel={data=data,expires=now+10}
end

local function roleChange(actor,p,op)
    if not p or not policy.change(actor,p,op) then return false end
    if sessions[p] and not policy.can(p) then
        stop(p,"权限已撤销，已结束观战")
    else
        notice(p,"你的观战权限已更新")
    end
    notice(actor,"已更新权限 · "..(p.name or p.userid))
    return true
end

-- Resolve only the current server-owned target. The client cannot select a
-- user to query, or request a wider scope than the shard permits.
local function percent(component)
    if not (component and component.GetPercent) then return -1 end
    local ok,v=G.pcall(component.GetPercent,component)
    if not ok or G.type(v)~="number" or v~=v then return -1 end
    return G.math.floor(G.math.max(0,G.math.min(1,v))*100+.5)
end
local function readVitals(p,stamp,seq,now)
    local s=sessions[p]
    if not s or s.free or s.creature or not s.stamp or stamp~=s.stamp
        or (rules.vitals~="health" and rules.vitals~="full")
        or G.type(seq)~="number" or seq<1 or seq>2147483647 or seq%1~=0
        or (s.nextVitals and now<s.nextVitals) then return end
    s.nextVitals=now+.9
    local t=s.target
    if not t or t==p or t.userid~=s.viewId or not alive(p) or not policy.can(p)
        or lostTarget(t) or not eligible(t) then return end
    local c=t.components
    local full=rules.vitals=="full"
    SendModRPCToClient(GetClientModRPC(ns,"vitals"),p.userid,stamp,seq,percent(c.health),
        full and percent(c.hunger) or -1,full and percent(c.sanity) or -1)
end

AddModRPCHandler(ns,"panel",function(p,op,id,version)
    if not connected(p) then return end
    local now=G.GetTime()
    if op=="vitals" then return readVitals(p,id,version,now) end
    if op=="close" then
        if p._pss_panel and id==p._pss_panel.data.receipt then p._pss_panel=nil end
        return
    end
    if op=="read" then
        if p._pss_read and now<p._pss_read then return end
        p._pss_read=now+.2
        return snapshot(p,id,now)
    end
    if p._pss_edit and now<p._pss_edit then return end
    p._pss_edit=now+.2
    local v=find(id)
    if (op=="save" and policy.configure(p,version,id))
        or (op=="reset" and policy.restoreDefaults(p,version)) then
        if version==policy.version() then
            notice(p,"设置未变化")
            return snapshot(p,nil,now)
        end
        for _,player in G.ipairs(G.AllPlayers) do
            local s=sessions[player]
            if s then
                s.scan=0
                tick(player)
                if sessions[player] then sync(player,s) end
            end
        end
        notice(p,op=="reset" and "已恢复服务器默认设置" or "已保存当前分片的观战设置")
    elseif op=="stop" and v and v~=p and policy.rank(p)>policy.rank(v)
        and sessions[v] and sessions[v].serial==version then
        stop(v,"管理员已结束本次观战，权限保留")
    elseif not (version==policy.version() and roleChange(p,v,op)) then
        notice(p,"操作未生效，请核对权限、玩家和最新设置")
    end
    snapshot(p,nil,now)
end)

for _,entry in G.ipairs({{"oballow","授予观战 / Grant","temp"},{"obdeny","撤销观战 / Revoke","revoke"}}) do
    local op=entry[3]
    AddUserCommand(entry[1],{
        prettyname=entry[2],desc=op=="temp" and "仅授权至离线或换分片，不替换长期授权。" or "撤销观战授权并结束观战。",
        permission=G.COMMAND_PERMISSION.ADMIN,usermenu=true,servermenu=false,
        confirm=true,slash=true,vote=false,cantargetadmin=false,cantargetself=false,
        params={"user"},hasaccessfn=function() return rules.access=="grant" end,
        serverfn=function(params,caller)
            if not connected(caller) or policy.rank(caller)~=2 then return end
            local p=G.UserToPlayer(params.user)
            if not connected(p) then return end
            if p and op=="temp" and policy.grant(p)=="long" then return end
            roleChange(caller,p,op)
        end,
    })
end
modimport("camera.lua")
modimport("panel.lua")
