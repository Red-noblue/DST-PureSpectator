local lens=dofile("experiments/nearby-focus.lua")
local player=assert(loadfile("tests/server-state.lua"))("benchmark")
local p,b,v=player("p",0),player("b",5),player(nil,20)
v.GUID,v.Network,v.prefab=133,true,"rabbit"
v.IsAsleep=function(self) return self.asleep end
function v.components.health:IsDead() return v.dead end
local s={owner=p,target=b,stamp="2:1"}
local entities={[133]=v}
local api={
    session=function(a) if a==p then return s end end,
    lookup=function(id) return entities[id] end,
    canObserve=function(a) return not a.revoked end,
    validPlayer=function(a) return a and not a.offline end,
    allowed=function(a,x,z) return not a.restricted and x==a.x and z==0 end,
}
local input={GetHUDEntityUnderMouse=function(self) return self.hud end,
    GetWorldEntityUnderMouse=function() return v end}
assert(lens.hover(input,true)==v and not lens.hover(input,false))
input.hud=true
assert(not lens.hover(input,true))
local function select() return lens.selectTarget(api,p,"2:1",133) end
for _,id in ipairs({"133",{},-1,0,1.2,0/0,math.huge,2^32,134}) do
    assert(not lens.selectTarget(api,p,"2:1",id))
end
assert(not lens.selectTarget(api,b,"2:1",133))
assert(not lens.selectTarget(api,p,"old",133))
local h=assert(select())
for _,name in ipairs({"rabbit","glommer","chester","beefalo","dragonfly"}) do
    v.prefab=name
    assert(select() and lens.check(api,h)=="focus")
end
for _,name in ipairs({"boat","wilson","alterguardian_phase3","unknown"}) do
    v.prefab=name
    assert(not select() and lens.check(api,h)=="player")
end
v.prefab="rabbit"
for _,key in ipairs({"dead","asleep","INLIMBO","NOCLICK","invisible","player","restricted"}) do
    v[key]=true
    assert(not select() and lens.check(api,h)=="player")
    v[key]=nil
end
for _,x in ipairs({-16,20.01,math.huge,0/0}) do
    v.x=x
    assert(not select() and lens.check(api,h)=="player")
end
v.x=20
entities[133]=nil
assert(lens.check(api,h)=="player")
entities[133]={GUID=133}
assert(lens.check(api,h)=="player")
entities[133]=v
for _,change in ipairs({{b,"offline"},{s,"free"},{p,"revoked"}}) do
    change[1][change[2]]=true
    assert(not select() and lens.check(api,h)=="discard")
    change[1][change[2]]=nil
end
s.stamp="2:2"
assert(lens.check(api,h)=="discard" and p.x==0 and b.x==5)
print("PASS bounded lens, short range, ID reuse, death, removal and revoked session")
