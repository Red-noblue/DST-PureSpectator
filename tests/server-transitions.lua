-- Follow a passenger, then verify that landing and target loss do not
-- accidentally reattach the viewer to a revived character.
local player,request,_,advance=assert(loadfile("tests/server-state.lua"))("benchmark")
local p,t=player("p",0),player("t",100)
AllPlayers={p,t}
local hull={components={walkableplatform={platform_radius=4}}}
local map=TheWorld.Map
local x,blocked
local z=0
function p.Transform:GetWorldPosition() return p.x,0,z end
function p.Physics:Teleport(px,_,pz) p.x,z=px,pz end
hull.Transform={GetWorldPosition=function() return x,0,0 end}
function map:GetPlatformAtPoint(px,pz)
    if x and (px-x)^2+pz^2<=16 then return hull end
    if blocked and px==x+6 then return blocked end
end
local function tick()
    advance(.1)
    p:update()
end
local function watch()
    advance(1)
    request(p,"watch","t")
    assert(p.update and p.x==t.x)
end
watch()
for i=1,20 do
    t.x=i%2==0 and 100 or 500
    tick()
    assert(p.x==t.x)
end
for i=1,40 do
    x=150+i
    t.x=x+2
    tick()
    assert(p.x==x+6 and p.ignorewalkableplatforms)
end
blocked={}
tick()
assert(p.x~=x+6 and p.update and not map:GetPlatformAtPoint(p.x,z))
blocked=nil
tick()
assert(p.x==x+6 and z==0)
t.x=500
tick()
assert(p.x==500)
t.dead=true
tick()
t.dead=false
t.x=250
for i=1,10 do tick() end
assert(p.x==500 and p:GetSaveRecord().x==0)
watch()
PSSPolicy.rules.roam=false
t.dead=true
tick()
assert(not p.update and p.x==0 and not p.ignorewalkableplatforms)
assert(not p.components.health:IsInvincible())
print("PASS passenger, new adjacent deck, disembark, death, manual reselect and no-roam return")
