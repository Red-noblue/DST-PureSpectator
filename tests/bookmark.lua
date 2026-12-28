local act=dofile("experiments/bookmark.lua")
local player,request,_,advance=assert(loadfile("tests/server-state.lua"))("benchmark")
local p,b=player("p",10),player("b",200)
AllPlayers={p,b}
local world={}
local s={free=true,stamp="one"}
local api={
    session=function(a) if a==p then return s end end,world=function() return world end,
    canObserve=function() return not p.revoked end,canUse=function() return not p.unsafe end,
    roam=function() return not p.noRoam end,jump=function() return not p.noJump end,
    locked=function() return p.locked end,
    safe=function(x) return x~=p.boat and x~=p.ocean and x~=p.arena end,
    conflict=function(x) return x==p.boss end,
}
request(p,"free")
local function action(op) return act(api,p,"one",op) end
assert(act(api,b,"one","mark")=="stale")
assert(act(api,p,"old","return")=="stale")
assert(action("return")=="empty")
p.x=100
assert(action("mark")=="marked")
p.x=120
assert(act(api,p,"one","mark",9000,1)=="marked" and s.mark.x==120)
advance(1)
request(p,"watch","b")
s.free=false
assert(p.x==200 and action("return")=="blocked")
advance(1)
request(p,"free")
s.free=true
assert(action("return")=="returned" and p.x==120 and p:GetSaveRecord().x==10)
for _,key in ipairs({"noJump","unsafe","locked","revoked","noRoam"}) do
    p[key]=true
    local result=action("return")
    assert(result==((key=="revoked" or key=="noRoam") and "exit" or "blocked"))
    p[key]=nil
end
for _,key in ipairs({"boat","boss","arena","ocean"}) do
    p.x=120
    assert(action("mark")=="marked")
    p[key]=120
    assert(action("return")=="exit")
    p.x=150
    assert(action("return")=="invalid" and p.x==150 and not s.mark)
    p[key]=nil
end
assert(action("mark")=="marked")
world={}
assert(action("return")=="invalid")
p.x=0/0
assert(action("mark")=="exit")
p.x=100
assert(action("mark")=="marked")
request(p,"exit")
assert(p.x==10 and not p.update)
s={free=true,stamp="two"}
assert(act(api,p,"two","return")=="empty")
print("PASS single transient bookmark, current and saved position checks, separate exit and shard")
