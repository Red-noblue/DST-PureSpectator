local player,request,_,advance,move=assert(loadfile("tests/server-state.lua"))("benchmark")
local stamp,kind
function SendModRPCToClient(_,_,_,_,_,_,version,_,name)
    if version and version~="" then stamp,kind=version,name end
end
local p,t,v=player("a",0),player("b",100),player(nil,121)
AllPlayers={p,t}
v.GUID,v.prefab,v.Network=133,"rabbit",true
Ents={[133]=v}
function v:IsAsleep() return self.asleep end
function v.components.health:IsDead() return v.dead end
local function act(op,id,rev)
    advance(1)
    request(p,op,id,rev or stamp)
end
act("watch","b")
local first=stamp
act("creature",v)
assert(p.x==100 and kind=="")
v.x=112
for _,bad in ipairs({133,{}, {GUID=133},"rabbit",t}) do
    act("creature",bad)
    assert(p.x==100 and p.update)
end
act("creature",v)
assert(p.x==112 and kind=="rabbit")
v.x=612
p.update(p)
assert(p.x==612 and p:GetSaveRecord().x==0)
for i=1,40 do advance(.1) move(p,1,0,100,stamp) end
assert(p.x>612 and p.x<=624 and v.x==612)
act("creature","",first)
assert(kind=="rabbit")
act(2)
assert(p.x==100 and kind=="")
for _,field in ipairs({"dead","asleep","INLIMBO","NOCLICK","invisible"}) do
    v.x=110
    act("creature",v)
    assert(kind=="rabbit")
    v[field],v.x=true,900
    p.update(p)
    assert(kind=="" and p.x==110)
    v[field]=nil
    act(2)
end
v.x=110
act("creature",v)
Ents[133]=nil
p.update(p)
assert(kind=="")
act("exit")
assert(p.x==0 and not p.update)
print("PASS nearby creature identity, long follow, offset, stale release, lost entity, resume and restore")

local boat=player(nil,120)
boat.prefab,boat.GUID,boat.Network="boat",201,true
boat.IsAsleep=v.IsAsleep
function boat.components.health:IsDead() return boat.dead end
boat.components.walkableplatform={platform_radius=4}
boat.components.hullhealth={}
Ents[201]=boat
local map=TheWorld.Map
function map:IsOceanAtPoint(x,_,z,allow_boats)
    return x>90 and (allow_boats or not self:GetPlatformAtPoint(x,z))
end
function map:GetPlatformAtPoint(x,z)
    if (x-boat.x)^2+z^2<=16 then return boat end
end
act("watch","b")
-- Check distance to the hull centre, not the offset on the far side.
act("creature",boat)
assert(kind=="boat" and p.x==126)
local reads=0
local originalPosition=boat.Transform.GetWorldPosition
function boat.Transform:GetWorldPosition()
    reads=reads+1
    return originalPosition(self)
end
for i=1,100 do boat.x=boat.x+1 p:update() assert(p.x==boat.x+6) end
assert(reads==100,"expected one hull position read per tick, got "..reads)
boat.Transform.GetWorldPosition=originalPosition
print("PASS moving hull uses one fresh centre per tick")
boat.dead=true
p:update()
assert(kind=="" and p.update and p.x==226)
act(2)
assert(p.x==100)
boat.dead=nil
boat.x=85
act("creature",boat)
assert(kind=="")
boat.x=115
boat.components.hullhealth=nil
act("creature",boat)
assert(kind=="")
boat.components.hullhealth={}
act("creature",boat)
assert(kind=="boat")
PSSPolicy.rules.ocean=false
p:update()
assert(not p.update and p.x==0)
print("PASS direct boat tracking, passenger exclusion, dead hull, return and ocean restriction")

PSSPolicy.rules.ocean=true
act("watch","b")
boat.asleep=true
act("creature",boat)
assert(kind=="")
boat.asleep=nil
local platform=map.GetPlatformAtPoint
map.GetPlatformAtPoint=function(_,x) if x==boat.x then return {} end end
act("creature",boat)
assert(kind=="")
map.GetPlatformAtPoint=platform
boat.x=121
act("creature",boat)
assert(kind=="")
boat.x=115
act("creature",boat)
assert(kind=="boat")
Ents[201]=nil
p:update()
assert(kind=="" and p.update)
act("exit")
assert(p.x==0)
print("PASS sleeping boat, mismatched platform, selection radius and removal")

-- Losing the original player must not send the camera back to a stale body.
boat.x=115
Ents[201]=boat
act("watch","b")
act("creature",boat)
assert(kind=="boat")
t:OnDespawn()
AllPlayers={p}
advance(1)
p:update()
assert(p.update and kind=="boat")
local last=p.x
act(2)
assert(p.update and p.x==last)
PSSPolicy.rules.access="admin"
advance(1)
p:update()
assert(not p.update and p.x==0 and not p.components.health:IsInvincible())
print("PASS original player departure during direct tracking and later observer revocation")

PSSPolicy.rules.access="all"
t=player("b",100)
AllPlayers={p,t}
act("watch","b")
act("creature",boat)
assert(kind=="boat")
local old=p.x
map.IsPointInCharlieBossArena=function(_,x) return x>=150 end
boat.x=155
p:update()
assert(kind=="" and p.x==old and p.update)
act(2)
assert(p.x==100)
act("exit")
assert(not p.update and p.x==0)
print("PASS boat entering a restricted arena cannot carry the viewer inside")
