-- Player-facing behaviour of character clocks under the real spectator requests.
local player,request,_,advance=assert(loadfile("tests/server-state.lua"))("benchmark")
local function character(prefab)
    local p=player(prefab,10)
    p.prefab=prefab
    AllPlayers={p}
    advance(1)
    return p
end

local function woodie(current)
    local p=character("woodie")
    local w={current=current,rate=-2,draining=current>0}
    p.components.wereness=w
    function w:DoDelta(n) self.current=math.max(0,self.current+n) end
    function w:OnUpdate(dt) if self.draining then self:DoDelta(self.rate*dt) end end
    -- SetPercent writes the value before notifying listeners via DoDelta.
    function w:SetPercent(n) self.current=100*n self:DoDelta(0) end
    function w:GetPercent() return self.current/100 end
    function w:GetWereMode() return self.mode end
    function w:StartDraining() self.draining=self.current>0 end
    return p,w
end

do
    local p,w=woodie(15)
    request(p,"free")
    assert(p.update)
    w:OnUpdate(30)
    assert(w.current==15,"drained during observation")
    w:DoDelta(-10)
    w:SetPercent(1)
    assert(w.current==15 and w.draining)
    request(p,"exit")
    w:OnUpdate(2)
    assert(w.current==11)
    w:SetPercent(.5)
    assert(w.current==50)
    print("PASS Woodie's active form retains its meter and resumes at the native rate")
end

-- A full moon that starts and ends while watching must not leave a pending
-- transformation. If it is still active, release the native transformation
-- only after the player is back at their origin and has control.
for _,moonStillUp in ipairs({true,false}) do
    local p,w=woodie(0)
    TheWorld.state={isfullmoon=false}
    request(p,"free")
    assert(p.update)
    TheWorld.state.isfullmoon=true
    p.fullmoontriggered=true
    w.mode="fullmoon"
    w:SetPercent(1,true)
    w:StartDraining()
    assert(w.current==0 and not w.draining)
    if not moonStillUp then
        TheWorld.state.isfullmoon=false
        w.mode=nil
        p.fullmoontriggered=nil
        w:SetPercent(0,true)
    end
    request(p,"exit")
    assert(w.draining==moonStillUp and w.current==(moonStillUp and 100 or 0),"missed or stale full moon")
end
print("PASS Woodie defers a full moon only while observation is active")

do
    local p,w=woodie(0)
    TheWorld.state={isfullmoon=false}
    request(p,"free")
    TheWorld.state.isfullmoon=true
    p.fullmoontriggered=true
    w.mode="fullmoon"
    w:SetPercent(1,true)
    assert(not p:GetSaveRecord().data.fullmoontriggered and p.fullmoontriggered,
        "save must not mark a deferred moon as handled")
    p:OnDespawn()
    assert(not p.fullmoontriggered and w.current==0 and not p.pss_watching)
    print("PASS a pending moon remains eligible after a snapshot or disconnect")
end

-- Delayed damage is its own clock. Blocking only health:DoDelta would
-- discard that debt instead of resuming it when Wanda returns.
for _,debt in ipairs({6,-6,0}) do
    local p=character("wanda")
    local a={year_timer=.125,damage_remaining=debt}
    p.components.oldager=a
    function a:OnUpdate(dt)
        self.year_timer=self.year_timer+dt/40
        if self.damage_remaining~=0 then
            self.damage_remaining=self.damage_remaining+(self.damage_remaining<0 and dt or -dt)
        end
    end
    function a:LongUpdate(dt) self:OnUpdate(dt) end
    function a:OnTakeDamage(n) self.damage_remaining=self.damage_remaining-n return true end
    function a:FastForwardDamageOverTime() self.damage_remaining=0 end
    request(p,"free")
    assert(p.update)
    a:OnUpdate(1)
    a:LongUpdate(3)
    a:FastForwardDamageOverTime()
    assert(a:OnTakeDamage(-2))
    assert(a.year_timer==.125 and a.damage_remaining==debt,"Wanda's age or queued damage drifted")
    p.events.houndwarning(p)
    a:OnUpdate(1)
    assert(a.year_timer==.15 and a.damage_remaining==debt+(debt<0 and 1 or debt>0 and -1 or 0))
end
print("PASS Wanda resumes natural aging, pending damage and pending healing on return")

for _,key in ipairs({"wereness","oldager"}) do
    local p=character(key=="wereness" and "woodie" or "wanda")
    local function step() return 17 end
    local old={OnUpdate=step}
    p.components[key]=old
    request(p,"free")
    assert(p.update and old:OnUpdate()==nil)
    local new={OnUpdate=function() return 29 end}
    p.components[key]=new
    p:update()
    assert(not p.update and old:OnUpdate()==17 and new:OnUpdate()==29)
end
print("PASS replacing a character clock returns the player without modifying its replacement")
