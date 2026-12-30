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
    -- No connected clients on this shard. Bind a real GPS publisher without
    -- waiting for the owner handshake, and mark only the receiver as ready.
    local receiver=player("probe_receiver")
    receiver._PostActivateHandshakeState_Server=POSTACTIVATEHANDSHAKE.READY
    local map=assert(receiver.player_classified.MapExplorer,"receiver map")
    if not c.globalposition then p:AddComponent("globalposition") end
    local gps=c.globalposition
    if gps.inittask then gps.inittask:Cancel() gps.inittask=nil end
    gps.globalpositions=assert(TheWorld.net.components.globalpositions,"GPS network")
    gps.classified=gps.globalpositions:AddServerEntity(p)
    local share=assert(c.maprevealer,"map publisher")
    local function publish()
        gps:OnUpdate(.1)
        share:RevealMapToPlayer(receiver)
        return map:GetSeeableTileCount()
    end
    local function snapshot()
        local u,_,v=t.Transform:GetWorldPosition()
        local a,b=TheWorld.Map:GetTileXYAtPoint(x,0,z)
        local d,e=TheWorld.Map:GetTileXYAtPoint(u,0,v)
        local record=map:RecordMap()
        print("PSS map",map:IsTileSeeable(a,b),map:IsTileSeeable(d,e),type(record),type(record)=="string" and #record)
        return record
    end
    local before=map:GetSeeableTileCount()
    local initial=snapshot()
    local start=publish()
    print("PSS tiles initial",before,start)
    local first=snapshot()
    local request=GetModRPCHandler("PureSpectatorServer","request")
    request(p,"watch",t.userid)
    assert(p:HasTag("pss_watching") and p:GetDistanceSqToInst(t)<4,"follow")
    assert(p:HasTag("noplayerindicator"),"indicator tag")
    for i=1,12 do
        assert(publish()==start,"observer revealed map")
        local mx,_,mz=gps.classified.Transform:GetWorldPosition()
        assert(math.abs(mx-x)<.1 and math.abs(mz-z)<.1,"marker drift")
    end
    print("PSS tiles watching",map:GetSeeableTileCount())
    local watched=snapshot()
    request(p,"exit")
    assert(not p:HasTag("pss_watching") and not p:HasTag("noplayerindicator"),"exit")
    assert(p:GetDistanceSqToInst(t)>2401,"return")
    -- A legitimate visit to exactly the same destination must now reveal it.
    p.Physics:Teleport(t.Transform:GetWorldPosition())
    local finish=publish()
    print("PSS tiles recovered",finish)
    local last=snapshot()
    print("PSS snapshot",initial==first,first==watched,watched==last)
    assert(gps.classified:GetDistanceSqToInst(t)<1,"no marker recovery")
    assert(type(first)=="string" and first~=initial and first==watched and last~=first,"map controls")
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
