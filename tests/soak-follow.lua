-- Load once, then call the returned function every 100 ms or replay in a tight loop.
local player,request,_,advance=assert(loadfile("tests/server-state.lua"))("benchmark")
local users={}
for i=1,10 do users[i]=player("u"..i,i*10) end
AllPlayers=users
local tick=0
return function()
    tick=tick+1
    advance(.1)
    local phase=(tick-1)%300
    users[1].x=500+tick%200
    users[2].x=-500-tick%200
    for i=3,10 do
        local p=users[i]
        if phase==0 then request(p,"watch","u1")
        elseif phase==80 then request(p,"watch","u2")
        elseif phase==150 then request(p,"free")
        elseif phase==165 then request(p,"jump","u1")
        elseif phase==180 then request(p,2)
        elseif phase==250 then request(p,"watch","u2")
        elseif phase==290 then
            if i%2==0 then p:OnDespawn() else request(p,"exit") end
            assert(not p.update and not p.pss_watching and not p.components.health.invincible and p.x==i*10)
            if i%2==0 then users[i]=player(p.userid,p.x) end
        end
        if phase<290 then
            assert(p.update and p.pss_watching)
            p:update()
            assert(p.update and p:GetSaveRecord().x==i*10)
            if phase<80 or phase>=180 and phase<220 or phase==165 then assert(p.x==users[1].x)
            elseif phase>=80 and phase<150 or phase>=250 then assert(p.x==users[2].x)
            else assert(p.x==p.last) end
            p.last=p.x
        end
    end
    if phase==219 then users[1].dead=true end
    if phase==240 then users[1].dead=false end
    if phase==299 then collectgarbage() return collectgarbage("count") end
end
