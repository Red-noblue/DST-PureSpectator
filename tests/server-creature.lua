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
for i=1,40 do advance(.1) move(p,1,0) end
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
