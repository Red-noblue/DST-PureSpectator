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
