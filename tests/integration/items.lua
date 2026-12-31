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
    local plant=temporary("grass")
    plant.Transform:SetPosition(tx,0,tz)
    assert(plant.components.pickable.quickpick,"Quick Pick inactive")
    local function check(n)
        local a,b=temporary("goldnugget"),temporary("goldnugget")
        a.Transform:SetPosition(tx,0,tz)
        b.Transform:SetPosition(tx,0,tz)
        local stack=a.components.stackable
        assert(stack.maxsize>=60,"stack size")
        stack:SetStackSize(30)
        b.components.stackable:SetStackSize(30)
        -- The empty shard is paused. Capture only the scheduled merge,
        -- then exercise the installed mod's callback synchronously.
        local original,merge=a.DoTaskInTime
        a.DoTaskInTime=function(item,delay,fn,...)
            if delay==.5 then merge=fn end
            return original(item,delay,fn,...)
        end
        local frog=temporary("frog")
        frog.Physics:Teleport(tx,0,tz)
        frog.components.lootdropper:FlingItem(a)
        a.DoTaskInTime=nil
        assert(merge,"merge not scheduled")
        merge(a)
        assert(a:IsValid()~=b:IsValid(),"expected one stack")
        local item=a:IsValid() and a or b
        assert(not item.components.inventoryitem.owner and item.components.stackable:StackSize()==60,"ground total")
        t.components.inventory:GiveItem(item)
        assert(item.components.inventoryitem.owner==t and item.components.stackable:StackSize()==60,"target pickup")
        assert(not c.inventory:Has("goldnugget",1),"spectator pickup")
        print("PSS merge",n,stack.maxsize,item.components.stackable:StackSize())
        t.components.inventory:RemoveItem(item,true)
        item:Remove()
    end
    local control=player("probe_control")
    control.Physics:Teleport(tx+1,0,tz)
    check(1)
    request(p,"watch",t.userid)
    assert(p:HasTag("pss_watching") and not p.entity:IsVisible() and p:GetDistanceSqToInst(t)<4,"entry")
    assert(not c.playercontroller:IsEnabled(),"controller")
    check(2)
    local probe=temporary("rabbit")
    probe.Physics:Teleport(tx,0,tz)
    local Insight=rawget(_G,"Insight")
    local hint=not Insight and GetModRPCHandler("ShowMeSHint","Hint")
    if hint then
        for _,item in ipairs({probe,control,p}) do
            hint(t,item.GUID,item)
            local reply=t.player_classified.net_showme_hint2:value()
            assert(reply:find(tostring(item.GUID)..";",1,true)==1,"stale hint")
            print("PSS hint",item==control and "control" or item.prefab,#reply-#tostring(item.GUID)-1)
        end
    elseif Insight then
        local ns=Insight.env.modname
        local cfg={}
        for _,option in ipairs(Insight.env.modinfo.configuration_options) do
            if option.name then
                local value=option.default
                -- The dedicated server uses a sentinel for client choices.
                if value=="undefined" then value=option.original_default end
                cfg[option.name]=value
            end
        end
        assert(type(cfg.display_hunger)=="number","client hunger setting")
        cfg.language="en"
        if not t.components.insight then t:AddComponent("insight") end
        local configure=GetModRPCHandler(ns,"ProcessConfiguration")
        configure(t,json.encode({configs={vanilla=cfg,external={combined_status={}},complex={}},etc={locale="en"}}))
        assert(Insight.API.V1.GetPlayerContext(t),"missing context")
        local info=GetModRPCHandler(ns,"RequestEntityInformation")
        local component=t.components.insight
        local original=component.SetEntityData
        local response
        component.SetEntityData=function(_,entity,data) response=data end
        for _,item in ipairs({probe,control,p}) do
            response=nil
            info(t,tostring(item.GUID)..";0",item)
            assert(response and response.GUID==item.GUID,"missing reply")
            print("PSS insight",item==control and "control" or item.prefab,#response.information,#response.alt_information)
        end
        component.SetEntityData=original
    else
        error("missing tooltip mod")
    end
    request(p,"exit")
    assert(c.playercontroller:IsEnabled() and p.entity:IsVisible() and not p:HasTag("pss_watching"),"exit")
    check(3)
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
