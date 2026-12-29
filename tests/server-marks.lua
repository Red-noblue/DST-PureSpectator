local player,request,_,advance=assert(loadfile("tests/server-state.lua"))("benchmark")
local stamp,slots
function SendModRPCToClient(_,_,_,_,_,_,version,marks)
    if version then stamp,slots=version,marks end
end
local p,t=player("a",10),player("b",110)
AllPlayers={p,t}
local function act(op,id,version)
    advance(1)
    request(p,op,id,version or stamp)
end
act("free")
local first=stamp
for i=1,3 do
    p.x=i*100
    act("mark",i)
end
assert(slots=="111")
act("mark",4)
act("mark","1")
act("recall",0/0)
act("recall",1,first)
assert(p.x==300)
act("recall",1)
assert(p.x==100)
request(p,"recall",2,stamp)
assert(p.x==100)
p.x=250
act("mark",2)
act("watch","b")
act("recall",3)
assert(p.x==110)
act("free")
act("recall",2)
assert(p.x==250 and p:GetSaveRecord().x==10)
local map=TheWorld.Map
map.GetPlatformAtPoint=function(_,x) return x==300 end
act("recall",3)
assert(p.x==250 and slots=="110")
PSSPolicy.rules.jump=false
act("recall",1)
assert(p.x==250)
PSSPolicy.rules.jump=true
map.IsOceanAtPoint=function(_,x) return x==100 end
PSSPolicy.rules.ocean=false
act("recall",1)
assert(p.x==250 and slots=="010")
act("exit")
assert(p.x==10)
act("free")
act("recall",2)
assert(p.x==10 and slots=="")
act("mark",1)
local previous=TheWorld
TheWorld={Map=map,ismastersim=true}
act("recall",1)
assert(slots=="000")
TheWorld=previous
act("mark",1)
p.x=50
map.IsPointInAnyVault=function(_,x) return x==50 end
act("recall",1)
assert(not p.update and p.x==10)
print("PASS three session slots, stale and malformed requests, ship, ocean, shard, unsafe origin and exit")
