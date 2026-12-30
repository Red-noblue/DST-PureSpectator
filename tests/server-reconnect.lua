local player,request,panel,advance=assert(loadfile("tests/server-state.lua"))("benchmark")
local old,t=player("a",25),player("b",150)
AllPlayers={old,t}
request(old,"watch","b")
local late=assert(old.update)
old:OnDespawn()
advance(1)
request(old,"free")
assert(not old.update,"late request reopened a retired player")
local fresh=player("a",25)
AllPlayers={old,fresh,t}
request(t,"watch","a")
assert(t.update and t.x==25,"old player masked reconnect")
TheWorld.HasTag=function() return false end
TheNet={GetClientTableForUser=function() return {admin=true} end}
local rows
json={encode=function(data) rows=data.rows return "encoded" end}
panel(old,"read")
assert(not rows)
panel(fresh,"read")
assert(#rows==2)
request(t,"exit")
request(fresh,"watch","b")
late(old)
old.events.onremove(old)
assert(fresh.update and fresh.x==150)
request(fresh,"exit")
print("PASS reconnect skips old entity, rejects stale RPC and lists one player per connection")

local p=player("viewer",33)
AllPlayers={p,t}
advance(1)
request(p,"watch","b")
local seen=p.x
-- The native serializer calls component hooks after capturing the position.
local triggered=false
local record,refs=p:GetSaveRecord(function()
    triggered=true
    request(p,"exit")
end)
assert(triggered and not p.update and seen==150 and p.x==33)
assert(record.x==33 and not record.puid and refs=="refs","snapshot leaked camera position")
print("PASS snapshot retains return point across synchronous exit")

advance(1)
request(p,"free")
p.events.onremove(p)
assert(not p.update,"direct removal left timer active")
print("PASS direct removal retires timer without a despawn event")
