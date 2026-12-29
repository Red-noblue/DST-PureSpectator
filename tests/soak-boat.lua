-- One moving passenger and 31 observers. No entity or permissions cache
-- is shared between observers. Alternate sea and land each trip.
local player,request,_,advance=assert(loadfile("tests/server-state.lua"))("benchmark")
local target=player("passenger",500)
local boat={Transform=target.Transform,components={walkableplatform={platform_radius=4}}}
local map=TheWorld.Map
local afloat=false
function map:GetPlatformAtPoint(x,z)
    if afloat and (x-target.x)^2+z^2<=16 then return boat end
end
function map:IsOceanAtPoint(x) return x>400 end
AllPlayers={target}
for i=2,32 do AllPlayers[i]=player("ob"..i,i) end
local tick=0
return function()
    local phase=tick%300
    tick=tick+1
    advance(.1)
    afloat=phase<210
    target.x=afloat and (500+phase*.4) or 250
    local count=0
    for i=2,32 do
        local p=AllPlayers[i]
        if phase==0 then request(p,"watch",target.userid) end
        if phase==290 then
            request(p,"exit")
            assert(not p.update and p.x==i and not p.pss_watching)
        elseif phase<290 then
            p:update()
            assert(p.pss_watching and p.x==target.x+(afloat and 6 or 0))
            if phase%50==0 then assert(p:GetSaveRecord().x==i) end
            count=count+1
        end
    end
    if tick%3000==0 then
        assert(count==0)
        collectgarbage()
        return collectgarbage("count"),count
    end
end
