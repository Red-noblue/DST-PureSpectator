-- 32 simulated peers. Half of the observers stay connected throughout,
-- the rest make 120 staggered visits each per hour while the same two targets move.
local hours=(...) or 1
assert(type(hours)=="number" and hours>=1 and hours%1==0)
local finish=36000*hours
local player,request,_,advance=assert(loadfile("tests/server-state.lua"))("benchmark")
local peers={}
for i=1,32 do peers[i]=player("peer"..i,i) end
AllPlayers=peers
local tick,visits,switches=0,0,0
local function leave(p,i)
    request(p,"exit")
    assert(not p.update and p.x==i and not p.pss_watching and not p.noplayerindicator)
    assert(not p.components.health.invincible)
end
return function()
    tick=tick+1
    advance(.1)
    peers[1].x=100+tick%200
    peers[2].x=-100-tick%200
    for i=3,32 do
        local p=peers[i]
        local steady=i<=17
        local phase=(tick-1)%300
        local start=steady and 0 or (i-18)*4
        local stop=steady and 300 or 230+start
        if (steady and tick==1) or (not steady and phase==start) then
            request(p,"watch",peers[1].userid)
            visits=visits+1
        elseif phase==start+100 then
            request(p,"watch",peers[2].userid)
            switches=switches+1
        elseif steady and phase==200 then
            request(p,"watch",peers[1].userid)
            switches=switches+1
        elseif phase==stop then
            leave(p,i)
        end
        if phase>=start and phase<stop then
            assert(p.update and p.pss_watching and p.noplayerindicator)
            p:update()
            local second=phase>=start+100 and (not steady or phase<200)
            assert(p.x==peers[second and 2 or 1].x and p:GetSaveRecord().x==i)
        else
            assert(not p.update and p.x==i)
        end
        if tick==finish and steady then leave(p,i) end
    end
    if tick==finish then
        assert(visits==15+1800*hours and switches==5400*hours)
        for i=3,32 do assert(not peers[i].update and peers[i].x==i) end
    end
    if tick%3000==0 then
        collectgarbage()
        return collectgarbage("count"),visits,switches
    end
end
