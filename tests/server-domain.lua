local player,request,_,advance=assert(loadfile("tests/server-state.lua"))("benchmark")
local p,t=player("p",28),player("t",0)
AllPlayers={p,t}
local z=0
p.Physics.Teleport=function(_,x,_,nz) p.x,z=x,nz end
p.Transform.GetWorldPosition=function() return p.x,0,z end
local members={}
local boss={prefab="alterguardian_phase4_lunarrift",components={},Transform=t.Transform,_playersindomain=members}
TheSim.FindEntities=function(_,x,y,z,r,tags)
    return tags and tags[1]=="epic" and {boss} or {}
end
local function watch()
    advance(1)
    request(p,"watch","t")
end
members[t]=true
members[p]=true
watch()
assert(not p.update and p.x==28 and members[p] and members[t])
members[p]=false
watch()
assert(not p.update and members[p]==false)
members[p]=nil
p.x=100
watch()
assert(p.update and p.x^2+z^2>=26^2 and p.x^2+z^2<30^2)
members[p]=true
p:update()
assert(not p.update and p.x==100 and members[p] and members[t])
members[p]=nil
p.x=28
advance(1)
request(p,"free")
assert(p.update)
members[p]=true
p:update()
assert(not p.update and p.x==28)
print("PASS lunar domain entry hysteresis, pending membership and independent observer checks")
