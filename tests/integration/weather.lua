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
        local u,v=x+60*math.cos(a),z+60*math.sin(a)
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
    local function sample(stage)
        local nearby=TheSim:FindEntities(tx,0,tz,50,nil,nil,{"player"})
        local watcher=assert(c.snowstormwatcher,"snowstorm watcher missing")
        watcher:OnUpdate(.1)
        print("PSS snow",stage,#nearby,table.contains(nearby,p),watcher.task~=nil)
        if watcher.task then watcher.task:Cancel() watcher.task=nil end
    end
    -- Only in a disposable shard. Drive the installed snow placement
    -- callback in isolation, not the whole season or its random schedule.
    local function placement(stage)
        local watcher=c.snowstormwatcher
        local function piles()
            local found={}
            for _,v in pairs(Ents) do
                if v.prefab=="snowpile" then found[v]=true end
            end
            return found
        end
        local before=piles()
        for i=1,60 do
            watcher:StartSnowPileTask()
            local task=assert(watcher.task,"missing snow task")
            local fn=task.fn
            fn(p,watcher)
            for v in pairs(piles()) do
                if not before[v] then
                    local dist=math.sqrt(p:GetDistanceSqToInst(v))
                    print("PSS pile",stage,i,dist,p:HasTag("pss_watching"))
                    v:Remove()
                    return
                end
            end
        end
        error("no snow pile: "..stage)
    end
    rawset(TheWorld.state,"iswinter",true)
    assert(TheWorld.state.iswinter,"winter not active")
    TheWorld:AddTag("snowstormstart")
    sample("before")
    placement("before")
    request(p,"watch",t.userid)
    assert(p:HasTag("pss_watching") and p:GetDistanceSqToInst(t)<4,"watch")
    sample("watch")
    placement("watch")
    request(p,"exit")
    assert(not p:HasTag("pss_watching") and p.entity:IsVisible() and c.playercontroller:IsEnabled(),"return")
    sample("after")
    placement("after")
    TheWorld:RemoveTag("snowstormstart")
end
local previous=rawget(TheWorld.state,"iswinter")
assert(not TheWorld:HasTag("snowstormstart"),"storm already active")
local ok,err=pcall(run)
rawset(TheWorld.state,"iswinter",previous)
TheWorld:RemoveTag("snowstormstart")
for i=#spawned,1,-1 do
    local inst=spawned[i]
    for j=#AllPlayers,1,-1 do if AllPlayers[j]==inst then table.remove(AllPlayers,j) end end
    if inst:IsValid() then
        if inst.userid then inst.userid="" end
        inst:Remove()
    end
end
print("PSS result",ok,err,#AllPlayers)
