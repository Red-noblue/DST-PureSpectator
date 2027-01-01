-- Opt in only on an empty, disposable, unpaused offline shard. Enable one
-- content mod at a time. This probe uses the installed prefabs, not copies.
assert(TheNet:IsDedicatedOfflineCluster() and TheNet:GetServerName()=="PureSpectator_Local_Test"
    and #AllPlayers==0, "requires an empty offline test shard")
local um,legion=Prefabs.walterbonus_buff~=nil,Prefabs.buff_l_moveup~=nil
assert(um~=legion,"enable either Uncompromising Mode or Legion")
local list=um and {
    {"walterbonus_buff","walterbonus_timer",{duration=4}},
    {"umdebuff_moonburn","moonburnduration",4},
    {"umdebuff_pyre_toxin","pyretoxinduration",4},
    {"shockstundebuffimmunity","immunityover"},
    {"wixie_stinkdebuff","stinkyover"},
} or {
    {"buff_l_moveup","buffover"},
    {"buff_l_hungerretarder","buffover"},
    {"buff_l_planarattack","buffover"},
    {"buff_l_attack","buffover"},
}
local request=assert(GetModRPCHandler("PureSpectatorServer","request"))
local p
local function finish(ok,err)
    if p and p:IsValid() then
        if p:HasTag("pss_watching") then request(p,"exit") end
        for i=#AllPlayers,1,-1 do
            if AllPlayers[i]==p then table.remove(AllPlayers,i) end
        end
        p.userid=""
        p:Remove()
    end
    print("PSS result",ok,err,#AllPlayers)
end

local function later(dt,fn)
    TheWorld:DoTaskInTime(dt,function()
        local ok,err=pcall(fn)
        if not ok then finish(false,err) end
    end)
end

local function check(expected,paused)
    for _,v in ipairs(list) do
        local name,key=v[1],v[2]
        local buff=p.components.debuffable:GetDebuff(name)
        if expected then
            assert(buff and buff==v.effect,name.." replaced or removed")
            local timer=buff.components.timer
            local remaining=timer:GetTimeLeft(key)
            local saved=timer:OnSave().timers[key]
            print("PSS duration",name,remaining,timer:IsPaused(key),saved.paused)
            assert(math.abs(remaining-expected)<.25 and timer:IsPaused(key)==paused,name)
            assert(not saved.paused and math.abs(saved.timeleft-remaining)<.1,name.." save")
        else
            assert(not buff,name.." did not expire")
        end
    end
end

later(.5,function()
    assert(#AllPlayers==0)
    p=assert(SpawnPrefab("wilson"))
    p.persists=false
    p.userid="probe_effects"
    p.entity:SetCanSleep(false)
    p.Physics:Teleport(TheWorld.components.playerspawner:GetAnySpawnPoint())
    if not table.contains(AllPlayers,p) then table.insert(AllPlayers,p) end
    local c=p.components
    if not c.playercontroller then p:AddComponent("playercontroller") end
    c.playercontroller:Enable(true)
    p.sg:GoToState("idle")
    for _,v in ipairs(list) do
        local buff=assert(c.debuffable:AddDebuff(v[1],v[1],v[3]),v[1])
        assert(buff.components.debuff.target==p and buff.components.timer:TimerExists(v[2]),v[1])
        buff.components.timer:SetTimeLeft(v[2],3)
        v.effect=buff
    end
    local hp,temp,sanity=c.health.currenthealth,c.temperature.current,c.sanity.current
    request(p,"free")
    assert(p:HasTag("pss_watching"),"entry")
    check(3,true)
    later(6,function()
        assert(p:HasTag("pss_watching"),"early return")
        print("PSS change",c.health.currenthealth-hp,c.temperature.current-temp,c.sanity.current-sanity)
        assert(c.health.currenthealth==hp and c.temperature.current==temp and c.sanity.current==sanity,"stat drift")
        check(3,true)
        request(p,"exit")
        assert(not p:HasTag("pss_watching") and c.playercontroller:IsEnabled(),"exit")
        later(1,function()
            check(2,false)
            later(3,function()
                check(nil)
                if um then assert(not p:HasTag("electricstunimmune"),"lingering immunity") end
                print("PSS expired",#list)
                finish(true)
            end)
        end)
    end)
end)
