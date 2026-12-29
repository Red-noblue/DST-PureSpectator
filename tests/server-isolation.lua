local player,request,_,advance=assert(loadfile("tests/server-state.lua"))("benchmark")
local p,t=player("a",10),player("b",150)
AllPlayers={p,t}
local function enter()
    advance(1)
    request(p,"watch",t.userid)
    assert(p.update and p.x==t.x)
end
local function returned()
    assert(not p.update and p.x==10 and not p.pss_watching)
end
local function mark(self,observer,extra)
    self.count=(self.count or 0)+1
    return self.inst.x,observer,extra
end
local methods={OnUpdate=mark}
local gps=setmetatable({inst=p},{__index=methods})
local other=setmetatable({inst=t},{__index=methods})
local share={inst=p,RevealMapToPlayer=mark}
p.components.globalposition=gps
t.components.globalposition=other
p.components.maprevealer=share
enter()
assert(not gps:OnUpdate() and not share:RevealMapToPlayer(t))
assert(other:OnUpdate()==150)
-- A later hook may hold our function even after it replaces the field.
local wrapped=gps.OnUpdate
gps.OnUpdate=function(self,...) return wrapped(self,...) end
local hook=gps.OnUpdate
p:update()
returned()
local x,who,extra=gps:OnUpdate(t,42)
assert(x==10 and who==t and extra==42 and gps.OnUpdate==hook)
assert(share:RevealMapToPlayer(t)==10)
print("PASS instance isolation, later wrappers preserve the original result after exit")
p.components.globalposition=nil
enter()
p.components.globalposition=other
p:update()
returned()
assert(other:OnUpdate()==150)
advance(1)
request(p,"watch",t.userid)
returned()
assert(other:OnUpdate()==150)
p.components.globalposition=gps
share.inst=t
advance(1)
request(p,"free")
returned()
assert(share:RevealMapToPlayer(t)==t.x)
share.inst=p
enter()
share.inst=t
p:update()
returned()
assert(share:RevealMapToPlayer(t)==t.x)
share.inst=p
print("PASS foreign publisher refused before entry and ownership changes restored")
enter()
p.components.maprevealer=nil
p:update()
returned()
assert(other:OnUpdate()==150 and share:RevealMapToPlayer(t)==10)
enter()
p.player_classified={MapExplorer={EnableUpdate=error}}
p:update()
returned()
print("PASS newly attached, removed and replaced map paths stop the session")

-- A second viewer leaving must not resume the first viewer's publisher.
local a,b=player("first",20),player("second",30)
AllPlayers={a,b,t}
for _,v in ipairs({a,b}) do
    v.components.globalposition=setmetatable({inst=v},{__index=methods})
    v.components.maprevealer={inst=v,RevealMapToPlayer=mark}
end
local function verify(v,watching,source)
    local g,r=v.components.globalposition,v.components.maprevealer
    assert(g:OnUpdate()==source and r:RevealMapToPlayer(t)==source)
    assert((v.update~=nil)==watching)
    if not watching then assert(rawget(g,"OnUpdate")==nil and r.RevealMapToPlayer==mark) end
end
for i=1,100 do
    advance(1)
    request(a,"watch",t.userid)
    request(b,"watch",t.userid)
    verify(a,true,nil) verify(b,true,nil)
    t.x=t.x+1
    a:update() b:update()
    assert(a.x==t.x and b.x==t.x and other:OnUpdate()==t.x)
    request(b,"exit")
    verify(a,true,nil) verify(b,false,30)
    request(a,"exit")
    verify(a,false,20)
end
print("PASS 100 paired observer cycles preserve independent marker and reveal lifetimes")
