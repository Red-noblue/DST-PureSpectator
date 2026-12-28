-- Replay delayed same-player timeouts and competing exit causes at 10 Hz.
local player,request,_,advance=assert(loadfile("tests/server-state.lua"))("benchmark")
local views={}
function SendModRPCToClient(_,id,target,msg,roam,jump,stamp)
    if stamp then views[id]={id=target,stamp=stamp} end
end
local t=player("target",200)
AllPlayers={t}
for i=2,9 do AllPlayers[i]=player("observer"..i,i*5) end
local old,late={},{}
local n,stale,exits=0,0,0
return function()
    n=n+1
    advance(.1)
    t.x=200+n%50
    local phase=(n-1)%100
    for i=2,9 do
        local p=AllPlayers[i]
        local function enter()
            request(p,"watch",t.userid)
            assert(p.update and p.pss_watching)
            return views[p.userid]
        end
        if phase==0 then
            old[i]=enter()
            late[i]=p.update
        elseif phase==20 then
            request(p,"exit")
        elseif phase==30 then
            local second=enter()
            assert(second.stamp~=old[i].stamp)
        elseif phase==40 then
            local held=p.x
            late[i](p)
            assert(p.x==held)
            request(p,"missing",old[i].id,old[i].stamp)
            assert(p.update)
            stale=stale+1
        elseif phase==50 then
            old[i]=views[p.userid]
            request(p,"free")
        elseif phase==60 then
            enter()
            request(p,"missing",old[i].id,old[i].stamp)
            assert(p.update)
            stale=stale+1
        elseif phase==80 then
            local kind=(math.floor(n/100)+i)%4
            if kind==0 then
                local view=views[p.userid]
                request(p,"missing",view.id,view.stamp)
            elseif kind==1 then p.components.health.invincible=false p:update()
            elseif kind==2 then p:OnDespawn()
            else p.events.death(p) end
            request(p,"exit")
            assert(not p.update and p.x==i*5 and not p.pss_watching and not p.components.health.invincible)
            if kind==2 then AllPlayers[i]=player(p.userid,p.x) end
            exits=exits+1
        end
        if p.update then
            p:update()
            assert(p:GetSaveRecord().x==i*5)
            if phase<50 or phase>=60 then assert(p.x==t.x) end
        else assert(p.x==i*5) end
    end
    if phase==99 then
        collectgarbage()
        return collectgarbage("count"),stale,exits
    end
end
