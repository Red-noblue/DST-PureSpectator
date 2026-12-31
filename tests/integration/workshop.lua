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
    local hat=temporary("strawhat")
    c.inventory:Equip(hat)
    local paused,protected=c.hunger:IsPaused(),c.health:IsInvincible()
    local request=GetModRPCHandler("PureSpectatorServer","request")
    local frog,item=temporary("frog"),temporary("goldnugget")
    local tx,_,tz=t.Transform:GetWorldPosition()
    frog.Physics:Teleport(tx+1,0,tz)
    local hits,stolen,drops=0,0,0
    t:ListenForEvent("attacked",function(_,d) if d.attacker==frog then hits=hits+1 end end)
    t:ListenForEvent("onitemstolen",function(_,d) if d.item==item then stolen=stolen+1 end end)
    item:ListenForEvent("ondropped",function() drops=drops+1 end)
    for i=1,2 do
        t.components.inventory:GiveItem(item)
        assert(item.components.inventoryitem.owner==t,"target pickup")
        if i==2 then
            request(p,"watch",t.userid)
            assert(p:HasTag("pss_watching") and not p.entity:IsVisible(),"entry")
            assert(p:GetDistanceSqToInst(t)<4 and not c.playercontroller:IsEnabled(),"follow")
            assert(c.health:IsInvincible() and c.hunger:IsPaused(),"protection")
            local save=p:GetSaveRecord()
            assert(math.abs(save.x-x)<.1 and math.abs(save.z-z)<.1,"saved origin")
            print("PSS follow and save ok")
        end
        frog.components.combat:DoAttack(t)
        print("PSS combat",i,hits,stolen,drops)
        assert(hits==i and stolen==i and drops==i and not item.components.inventoryitem.owner,"combat")
    end
    request(p,"exit")
    local px,_,pz=p.Transform:GetWorldPosition()
    assert(math.abs(px-x)<.1 and math.abs(pz-z)<.1,"return")
    assert(not p:HasTag("pss_watching") and p.entity:IsVisible() and c.playercontroller:IsEnabled(),"controls")
    assert(c.hunger:IsPaused()==paused and c.health:IsInvincible()==protected,"protection restore")
    assert(c.inventory:GetEquippedItem(EQUIPSLOTS.HEAD)==hat,"equipment")
    print("PSS restore ok")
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
