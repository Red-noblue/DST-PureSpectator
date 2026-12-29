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

p,c=fixture()
local tick=p.update
local rec=p:GetSaveRecord()
assert(rec.x==25 and not rec.puid)
p:OnDespawn({worldid="secondary",portalid=1,player=p})
restored(p,c)
assert(not c.hunger.paused and p._pss_migrating and p.x==25)
assert(p:GetSaveRecord().x==25)
advance(2)
tick(p)
request(p,"watch","b")
assert(not p.update and p.x==25)
local replacement=player(p.userid,77)
AllPlayers[1]=replacement
advance(1)
request(replacement,"watch","b")
assert(replacement.update and replacement.x==150)
tick(p)
assert(replacement.update)
request(replacement,"exit")
assert(replacement.x==77)
print("PASS migration restores before serialization and delayed callbacks ignore the replacement")

-- A synchronous event raised by a component hook can end entry before
-- the remaining protection and visibility changes have been applied.
for _,hook in ipairs({"ClearBufferedAction","Hide","Pause","SetInvincible"}) do
    local v=player("entering",50)
    AllPlayers={v}
    local parts=v.components
    local function cancel() v.events.death(v) end
    if hook=="Pause" then
        parts.hunger={IsPaused=function() return false end,Pause=cancel,Resume=function() end}
    elseif hook=="SetInvincible" then
        parts.health.SetInvincible=function(self,value)
            self.invincible=value
            if value then cancel() end
        end
    else v[hook]=cancel end
    local active=true
    v.Physics.SetActive=function(_,on) active=on end
    advance(1)
    request(v,"free")
    assert(active and not v.update and not v.pss_watching and not parts.health.invincible,hook)
end
print("PASS synchronous interruption during observation entry leaves no protection or timer")

-- Both the native HUD and Global Positions consult this tag before
-- tracking a nearby, off-screen player. Respect an existing owner.
for _,prior in ipairs({false,true}) do
    for _,ending in ipairs({"exit","death","despawn","interrupted"}) do
        local v=player("indicator",50)
        AllPlayers={v}
        if prior then v:AddTag("noplayerindicator") end
        if ending=="interrupted" then v.Hide=function() v.events.death(v) end end
        advance(1)
        request(v,"free")
        if ending~="interrupted" then
            assert(v.update and v:HasTag("noplayerindicator"))
            if ending=="death" then v.events.death(v)
            elseif ending=="despawn" then v:OnDespawn()
            else request(v,"exit") end
        end
        assert(not v.update and (not not v:HasTag("noplayerindicator"))==prior,ending)
    end
end
print("PASS offscreen indicator suppression and restoration with pre-existing tags")
