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
    local bag,armor,gem=temporary("backpack"),temporary("armorwood"),temporary("redgem")
    local slot=assert(EQUIPSLOTS.BACK,"back slot")
    c.inventory:Equip(armor)
    c.inventory:Equip(bag)
    bag.components.container:GiveItem(gem,1)
    local function verify()
        assert(c.inventory:GetEquippedItem(slot)==bag,"bag")
        assert(c.inventory:GetEquippedItem(EQUIPSLOTS.BODY)==armor,"armor")
        assert(bag.components.container:GetItemInSlot(1)==gem,"gem")
    end
    verify()
    local transfer=assert(GetModRPCHandler("rt_buttons","sync_transfer_info"),"transfer")
    local revive=assert(GetModRPCHandler("rt_buttons","revive"),"revive")
    local old,step=p.DoPeriodicTask
    p.DoPeriodicTask=function(self,period,fn,...)
        if period==.1 then step=fn end
        return old(self,period,fn,...)
    end
    request(p,"watch",t.userid)
    p.DoPeriodicTask=nil
    assert(p:HasTag("pss_watching") and step and p:GetDistanceSqToInst(t)<4,"entry")
    local function jump(u,v)
        transfer(t,"TRANSFER",1,"probe",u,0,v)
        local a,_,b=t.Transform:GetWorldPosition()
        assert(math.abs(a-u)<.1 and math.abs(b-v)<.1,"transfer")
        step(p)
        assert(p:HasTag("pss_watching") and p:GetDistanceSqToInst(t)<4,"follow")
        verify()
    end
    jump(x,z)
    jump(tx,tz)
    if MOD_RPC.FastSkinTravel then
        local src,dst=temporary("teleportation"),temporary("teleportation")
        src.Transform:SetPosition(tx,0,tz)
        dst.Transform:SetPosition(x,0,z)
        local sign=assert(src.components.skintravelable,"sign")
        sign:ListDestination(t)
        local index
        for i,v in ipairs(sign.destinations) do if v==dst then index=i end end
        assert(index,"missing destination")
        local tasks,original={},src.DoTaskInTime
        src.DoTaskInTime=function(inst,delay,fn,...)
            local task=original(inst,delay,fn,...)
            tasks[task]=fn
            return task
        end
        GetModRPCHandler("FastSkinTravel","SkinTravel")(t,src,index)
        src.DoTaskInTime=nil
        local arrival=assert(tasks[sign.skintraveltask],"sign timer")
        sign.skintraveltask:Cancel()
        arrival(src)
        local a,_,b=t.Transform:GetWorldPosition()
        assert(math.abs(a-x+1)<.1 and math.abs(b-z)<.1,"sign arrival")
        step(p)
        assert(p:HasTag("pss_watching") and p:GetDistanceSqToInst(t)<4,"sign follow")
        verify()
        jump(tx,tz)
        print("PSS sign ok")
    end
    local save=p:GetSaveRecord()
    assert(math.abs(save.x-x)<.1 and math.abs(save.z-z)<.1,"save")
    print("PSS travel ok",slot)
    -- Simulate a forced death notification, without dropping real inventory.
    p:PushEvent("death")
    step(p)
    local px,_,pz=p.Transform:GetWorldPosition()
    assert(math.abs(px-x)<.1 and math.abs(pz-z)<.1,"return")
    assert(not p:HasTag("pss_watching") and p.entity:IsVisible() and c.playercontroller:IsEnabled(),"cleanup")
    verify()
    print("PSS gear restored")
    local ghost=player("probe_ghost")
    local count=0
    ghost:ListenForEvent("respawnfromghost",function() count=count+1 end)
    revive(ghost)
    assert(count==0,"live revive")
    ghost:AddTag("playerghost")
    request(ghost,"watch",t.userid)
    assert(not ghost:HasTag("pss_watching"),"ghost entered")
    revive(ghost)
    assert(count==1,"revive event")
    print("PSS revive request ok")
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
