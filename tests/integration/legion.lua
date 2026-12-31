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
    local saver=assert(c.playersaverlegion,"Legion player data")
    local shield=temporary("shield_l_log")
    local guard=assert(shield.components.shieldlegion,"shield component")
    c.inventory:Equip(shield)
    local function verify(stage)
        assert(c.inventory:GetEquippedItem(EQUIPSLOTS.HANDS)==shield,"shield ownership")
        assert(shield.components.shieldlegion==guard,"shield replaced")
        local save=p:GetSaveRecord()
        assert(math.abs(save.x-x)<.1 and math.abs(save.z-z)<.1,"save origin")
        local data=assert(save.data.playersaverlegion,"missing player data")
        assert(data.legion_luckdata.probe==3 and data.legion_shieldtime.probe>0,"lost timers")
        print("PSS shield",stage,guard:CanAttack(p))
    end
    -- Seed two fields understood by the installed serializer on a disposable player.
    p.legion_luckdata={probe=3}
    p.legion_shieldtime={probe=GetTime()+60}
    local boss=temporary("siving_foenix")
    boss.Transform:SetPosition(tx+2,0,tz)
    local other=temporary("siving_moenix")
    other.Transform:SetPosition(tx-2,0,tz)
    assert(other:HasTag("siving_boss") and boss:HasTag("siving_boss"),"boss tags")
    local combat=assert(boss.components.combat,"boss combat")
    assert(combat:CanTarget(t),"target control")
    verify("before")
    request(p,"watch",t.userid)
    assert(p:HasTag("pss_watching") and p:GetDistanceSqToInst(t)<4,"follow")
    assert(not c.playercontroller:IsEnabled(),"control")
    verify("watch")
    print("PSS targeting",combat:CanTarget(t),combat:CanTarget(p))
    local second=other.components.combat
    print("PSS second",second:CanTarget(t),second:CanTarget(p))
    assert(second:CanTarget(t) and not second:CanTarget(p),"second isolation")
    assert(combat:CanTarget(t) and not combat:CanTarget(p),"target isolation")
    request(p,"exit")
    assert(not p:HasTag("pss_watching") and c.playercontroller:IsEnabled(),"exit")
    verify("after")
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
