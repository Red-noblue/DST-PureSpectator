local player,request,panel,advance=assert(loadfile("tests/server-state.lua"))("benchmark")
TheWorld.HasTag=function() return false end
local admin=true
TheNet={GetClientTableForUser=function(_,id) return {admin=id=="admin" and admin} end}
local p,t,b=player("admin",5),player("t",500),player("b",100)
AllPlayers={p,t,b}
local sent,last=0
json={encode=function(data) sent=sent+1 last=data return "encoded" end}
local function read(a,token,expect,dt)
    advance(dt or 2)
    local n=sent
    panel(a,"read",token)
    assert(sent-n==expect,"unexpected full reply at "..GetTime())
    return assert(last.receipt)
end
local token=read(p,nil,1)
for i=1,4 do read(p,token,0) end
local renewed=read(p,token,1)
assert(renewed~=token)
-- Repeated stale acknowledgements repair a dropped full response.
token=read(p,token,1)
read(p,token,0)
local peer=read(t,token,1)
assert(peer~=token and last.rank==0 and last.rows[1].rank==nil)
read(p,token,0)
request(b,"watch","t")
token=read(p,token,1)
read(p,token,0)
request(b,"free")
token=read(p,token,1)
request(b,"exit")
token=read(p,token,1)
t.dead=true
token=read(p,token,1)
admin=false
token=read(p,token,1)
assert(last.rank==0)
for _,row in ipairs(last.rows) do assert(not row.rank and not row.serial) end
read(p,token,0)
read(p,nil,1)
read(p,{},1)
print("PASS acknowledged snapshots, expiry, loss, observer changes and role downgrade")
local fresh=last.receipt
panel(p,"close",token)
read(p,fresh,0)
panel(p,"close",fresh)
assert(not p._pss_panel)
read(p,fresh,1)
print("PASS stale close ignored, matched close releases snapshot and reopening resends")

-- A single read must not fetch the viewer's role again for their own row.
admin=true
t.dead=false
AllPlayers={p,t}
for i=1,30 do
    local v=player("viewer"..i,i)
    AllPlayers[#AllPlayers+1]=v
    request(v,"watch","t")
    assert(v.update)
end
local clock,lookup=GetTime,TheNet.GetClientTableForUser
local clocks,lookups=0,0
GetTime=function() clocks=clocks+1 return clock() end
TheNet.GetClientTableForUser=function(...)
    lookups=lookups+1
    return lookup(...)
end
advance(3)
panel(p,"read")
assert(#last.rows==32 and last.rank==2)
assert(lookups==32 and clocks==1,lookups.." lookups, "..clocks.." clock reads")
for _,row in ipairs(last.rows) do
    if row.serial then assert(row.elapsed==3) end
end
admin=false
PSSPolicy.rules.access="admin"
clocks,lookups=0,0
advance(2)
panel(p,"read",last.receipt)
assert(not last.can and clocks==1 and lookups==1)
assert(last.rank==0 and #last.rows==1 and not last.rows[1].rank)
print("PASS panel uses one clock and one role lookup per player, rechecks next read")
