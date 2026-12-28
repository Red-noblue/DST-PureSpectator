-- Couple the real snapshot handler to a deterministic, occasionally lossy
-- panel receiver. This measures protocol behaviour, not transport bandwidth.
local player,request,panel,advance=assert(loadfile("tests/server-state.lua"))("benchmark")
TheWorld.HasTag=function() return false end
local p=player("p",10)
local admin=true
TheNet={GetClientTableForUser=function(_,id) return {admin=id=="p" and admin} end}
AllPlayers={p}
for i=2,32 do AllPlayers[i]=player("u"..i,i*10) end
local ack,seen,sent,drops,reads= nil,nil,0,0,0
json={encode=function(data) return data end}
function SendModRPCToClient(_,id,data)
    if type(data)~="table" then return end
    assert(id=="p" and (data.rank==2)==admin)
    if not admin then
        for _,r in ipairs(data.rows) do assert(not r.rank and not r.serial and not r.target) end
    end
    sent=sent+1
    if sent%7==0 then
        drops=drops+1
        return
    end
    ack,seen=data.receipt,data
end
local function read()
    reads=reads+1
    panel(p,"read",ack)
end
local tick=0
return function()
    tick=tick+1
    local phase=(tick-1)%600
    advance(.1)
    AllPlayers[2].x=500+tick%200
    if phase==0 then admin=true end
    if phase==300 then admin=false end
    for i=3,32 do
        local v=AllPlayers[i]
        if phase==0 then request(v,"watch","u2")
        elseif phase==150 then request(v,"free")
        elseif phase==185 then request(v,"watch","u2")
        elseif phase==450 then request(v,"exit") end
        if phase<450 then
            assert(v.update)
            v:update()
            if phase<150 or phase>=185 then assert(v.x==AllPlayers[2].x) end
        else assert(not v.update and v.x==i*10) end
    end
    if phase%20==0 and phase<550 then read() end
    if phase==20 then assert(seen and seen.rank==2 and #seen.rows==32) end
    if phase==320 then assert(seen and seen.rank==0 and #seen.rows==1) end
    if phase==540 then assert(seen and seen.rank==0 and #seen.rows==31) end
    if phase==550 then
        panel(p,"close",ack)
        ack,seen=nil,nil
    end
    if phase==599 then
        collectgarbage()
        assert(sent<reads)
        return collectgarbage("count"),reads,sent,drops
    end
end
