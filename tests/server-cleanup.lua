local player,request,_,advance=assert(loadfile("tests/server-state.lua"))("benchmark")
local function fixture()
    local p=player("a",25)
    AllPlayers={p,player("b",150)}
    local c=p.components
    c.hunger={IsPaused=function(s) return s.paused end,Pause=function(s) s.paused=true end,
        Resume=function(s) assert(s.paused) s.paused=false end}
    c.playercontroller.Enable=function(s,on) s.control=on end
    p.Hide=function(s) s.hidden=true end
    p.Show=function(s) s.hidden=false end
    p.Physics.SetActive=function(s,on) s.enabled=on end
    local publisher={OnUpdate=function() return "visible" end}
    c.globalposition=publisher
    request(p,"watch","b")
    assert(p.update and p.hidden and not p.Physics.enabled and c.hunger.paused and c.health.invincible)
    return p,c
end
local function restored(p,c)
    assert(not p.update and not p.hidden and p.Physics.enabled and not p.pss_watching)
    assert(c.playercontroller.control and not c.health.invincible)
    assert(c.globalposition:OnUpdate()=="visible")
end
local function fault() error("deliberate compatibility error") end
local p,c=fixture()
c.hunger.Resume=fault
request(p,"exit")
restored(p,c)
assert(p.x==25)
p,c=fixture()
p.Physics.Teleport=fault
request(p,"exit")
restored(p,c)
assert(not c.hunger.paused)
p,c=fixture()
c.hunger.Resume=fault
p:OnDespawn()
restored(p,c)
assert(p.x==25)
print("PASS restoration continues after individual failures, including despawn")
p,c=fixture()
c.health={invincible=true,SetInvincible=fault}
c.hunger={Resume=fault,paused=true}
c.playercontroller={Enable=fault,control=false}
request(p,"exit")
assert(p.x==25 and not p.pss_watching and not p.hidden and c.health.invincible)
assert(not c.playercontroller.control and c.hunger.paused)
print("PASS component replacements retain their own controller, health and hunger state")

p,c=fixture()
local pos=p.Transform
function pos:SetPosition(x) p.x=x end
p.Physics.Teleport=fault
request(p,"exit")
assert(p.x==25)
restored(p,c)

p,c=fixture()
local oldTick=p.update
request(p,"exit")
advance(1)
request(p,"watch","b")
assert(p.update)
AllPlayers[2].x=160
oldTick(p)
assert(p.x==150,"retired callback affected a new session")
p:update()
assert(p.x==160)
request(p,"exit")
restored(p,c)
print("PASS transform fallback and retired callbacks cannot affect another session")

advance(1)
local touched=false
c.locomotor.Stop=fault
c.hunger.Resume=function() touched=true end
c.health.SetInvincible=function() touched=true end
p.Show=function() touched=true end
p.Physics.SetActive=function() touched=true end
request(p,"watch","b")
assert(not touched and c.playercontroller.control and not p.update and p.x==25)
print("PASS failed entry restores only steps attempted")
