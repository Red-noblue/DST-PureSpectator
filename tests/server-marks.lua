local player,request,_,advance,move=assert(loadfile("tests/server-state.lua"))("benchmark")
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

map.IsPointInAnyVault=function() return false end
map.IsOceanAtPoint=function() return false end
map.GetPlatformAtPoint=function() return nil end
PSSPolicy.rules.ocean=true
act("free")
act("mark",1)
local old=stamp
for i=1,5 do
    act("watch","b")
    act("free")
    assert(p.x==110)
    act("recall",1)
    assert(p.x==10)
end
p.x=60
act("mark",1)
p.x=110
act("recall",1,old)
assert(p.x==110)
act("recall",1)
assert(p.x==60 and p:GetSaveRecord().x==10)
PSSPolicy.rules.access="admin"
act("recall",1)
assert(not p.update and p.x==10)
PSSPolicy.rules.access="all"
act("free")
act("recall",1)
assert(p.x==10 and slots=="")
p.x=110
local steps=0
while p.x>10.01 and steps<110 do
    advance(.1)
    move(p,-1,0,100,stamp)
    steps=steps+1
end
assert(steps==101 and math.abs(p.x-10)<1)
PSSPolicy.rules.access="admin"
move(p,1,0,100,stamp)
assert(not p.update and p.x==10,"revoked movement must restore immediately")
print("PASS mark reuse, overwrite, old requests, return after revocation and free travel comparison")

PSSPolicy.rules.access="all"
PSSPolicy.rules.ocean=true
map.IsOceanAtPoint=function(_,x) return x==300 end
act("free")
p.x=300
act("mark",3)
p.x=10
map.GetPlatformAtPoint=function(_,x) return x==300 end
act("recall",3)
assert(p.x==10 and slots=="000")
map.GetPlatformAtPoint=function() return nil end
act("recall",3)
assert(p.x==10)
p.x=300
act("mark",2)
local snapshot=p:GetSaveRecord()
local obsolete=stamp
p:OnDespawn()
assert(not p.update and snapshot.x==10)
p=player("a",snapshot.x)
AllPlayers={p,t}
act("free")
assert(slots=="")
act("recall",2,obsolete)
act("recall",2)
assert(p.x==10 and slots=="")
act("exit")
print("PASS platform departure cannot resurrect discarded slot, same-user reconnect keeps only home")
