-- Run from the console of a disposable, paused, loopback-only test shard.
-- Requires the default spectator permissions to be set to everyone.
assert(TheNet:IsDedicatedOfflineCluster() and TheNet:GetServerName()=="PureSpectator_Local_Test"
    and #AllPlayers==0, "requires an empty offline test shard")
local spawned={}
local function temporary(prefab)
    local inst=assert(SpawnPrefab(prefab),prefab)
    inst.persists=false
    table.insert(spawned,inst)
    return inst
end
local function player(id)
    local p=temporary("wilson")
    p.userid=id
    p.Physics:Teleport(TheWorld.components.playerspawner:GetAnySpawnPoint())
    if not table.contains(AllPlayers,p) then table.insert(AllPlayers,p) end
    p.sg:GoToState("idle")
    return p
end
local function run()
    local p,t=player("probe_viewer"),player("probe_target")
    local x,_,z=p.Transform:GetWorldPosition()
    for i=0,359 do
        local a=i*DEGREES
        local u,v=x+50*math.cos(a),z+50*math.sin(a)
        if TheWorld.Map:IsPassableAtPoint(u,0,v) and not TheWorld.Map:IsOceanAtPoint(u,0,v) then
            t.Physics:Teleport(u,0,v)
            break
        end
    end
    assert(p:GetDistanceSqToInst(t)>2401,"no distant land")
    local c=p.components
    if not c.playeractionpicker then p:AddComponent("playeractionpicker") end
    if not c.playercontroller then p:AddComponent("playercontroller") end
    c.playercontroller:Enable(true)
    local request=GetModRPCHandler("PureSpectatorServer","request")
    local tx,_,tz=t.Transform:GetWorldPosition()
    -- Test mode schedules its world cleaner every ten seconds. Never run
    -- a generic timer or select one by period alone.
    local trigger
    for task in pairs(TheWorld.pendingtasks or {}) do
        if task.period==10 and task.fn and debug.getinfo(task.fn,"S").source:find("3050607025/scripts/auto_clean.lua",1,true) then
            assert(not trigger,"ambiguous cleaner")
            trigger=task.fn
        end
    end
    assert(trigger,"missing cleaner")
    local function clean()
        local old,callback=TheWorld.DoTaskInTime
        TheWorld.DoTaskInTime=function(inst,delay,fn,...)
            local task=old(inst,delay,fn,...)
            if delay==5 then callback=fn task:Cancel() end
            return task
        end
        local ok,err=pcall(trigger,TheWorld)
        TheWorld.DoTaskInTime=nil
        assert(ok,err)
        assert(callback,"clean not scheduled")
        callback(TheWorld)
    end
    local function check(stage)
        local frog=temporary("frog")
        frog.Physics:Teleport(tx+1,0,tz)
        local a,b=temporary("rabbit"),temporary("rabbit")
        a.Physics:Teleport(tx,0,tz)
        b.Physics:Teleport(tx,0,tz)
        local stack=assert(a.components.stackable,"rabbit stacking disabled")
        stack:Put(b)
        assert(stack:StackSize()==2 and not b:IsValid(),"merge")
        t.components.inventory:GiveItem(a)
        clean()
        assert(not frog:IsValid(),"frog not removed")
        assert(p:IsValid() and t:IsValid() and a:IsValid() and a.components.inventoryitem.owner==t,"cleanup")
        assert(stack:StackSize()==2 and not c.inventory:Has("rabbit",1),"ownership")
        print("PSS cleanup",stage,stack:StackSize())
        t.components.inventory:RemoveItem(a,true)
        a:Remove()
    end
    check("before")
    request(p,"watch",t.userid)
    assert(p:HasTag("pss_watching") and p:GetDistanceSqToInst(t)<4,"watch")
    check("watch")
    request(p,"exit")
    assert(not p:HasTag("pss_watching") and p.entity:IsVisible() and c.playercontroller:IsEnabled(),"exit")
    check("after")
end
local ok,err=pcall(run)
for i=#spawned,1,-1 do
    local inst=spawned[i]
    for j=#AllPlayers,1,-1 do if AllPlayers[j]==inst then table.remove(AllPlayers,j) end end
    if inst:IsValid() then
        if inst.userid then inst.userid="" end
        inst:Remove()
    end
end
print("PSS result",ok,err,#AllPlayers)
