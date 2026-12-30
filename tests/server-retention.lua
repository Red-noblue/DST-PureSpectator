-- The observer, its periodic task and cached panel should all become
-- collectible after the game drops its references to that player.
local player,request,panel,advance=assert(loadfile("tests/server-state.lua"))("benchmark")
local target=player("target",100)
TheWorld.HasTag=function() return false end
TheNet={GetClientTableForUser=function(_,id) return {admin=id=="target"} end}
json={encode=function() return "snapshot" end}
PSSPolicy.rules.access="grant"
local weak=setmetatable({},{__mode="k"})
local function roundtrip(batch)
    AllPlayers={target}
    for i=1,31 do
        local p=player("viewer"..i,i)
        AllPlayers[i+1]=p
        assert(PSSPolicy.grant(p)=="none" and PSSPolicy.change(target,p,"temp"))
        request(p,"watch","target")
        assert(p.update and p.x==target.x)
        weak[p],weak[p.update]=true,true
    end
    for i=2,32 do
        local p=AllPlayers[i]
        panel(p,"read")
        weak[assert(p._pss_panel)]=true
        local mode=(batch+i)%4
        if mode==0 then request(p,"exit")
        elseif mode==1 then p.events.death(p)
        elseif mode==2 then p:OnDespawn() end
        p.events.onremove(p)
        assert(not p.update and PSSPolicy.grant(p)=="none")
    end
    AllPlayers={target}
    advance(1)
end
local function sweep()
    collectgarbage("collect")
    collectgarbage("collect")
    assert(next(weak)==nil,"retired observer, task or panel retained")
end
for batch=1,100 do
    roundtrip(batch)
    if batch%10==0 then sweep() end
end
print("PASS 3100 observer removals release players, tasks, panels and temporary grants")
