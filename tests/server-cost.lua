-- Count calls, independent of platform timing and the garbage collector.
local player,request,_,advance=assert(loadfile("tests/server-state.lua"))("benchmark")
local p,t=player("p",1),player("t",50)
AllPlayers={p,t}
local terrain,bosses=0,0
local map=TheWorld.Map
map.IsInMapBounds=function() terrain=terrain+1 return true end
TheSim.FindEntities=function(_,x,y,z,r,tags)
    if tags and tags[1]=="epic" then bosses=bosses+1 end
    return {}
end
request(p,"watch","t")
assert(p.update)
terrain,bosses=0,0
for i=1,600 do
    advance(.1)
    t.x=100+i
    p:update()
    assert(p.x==t.x)
end
print("queries",terrain,bosses)
assert(terrain==600 and bosses==600)
map.IsPointInAnyVault=function() return true end
advance(.1)
p:update()
assert(not p.update and p.x~=t.x)
print("PASS terrain and boss checks once per ordinary follow tick, next-tick restriction")
