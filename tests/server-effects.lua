-- Regression probes for attached effects. No client or game assets required.
local make,request,_,advance=assert(loadfile("tests/server-state.lua"))("benchmark")
function GetTaskRemaining(task) return task.left end
local function task(left)
    return {left=left,Cancel=function(self) self.cancelled=true end}
end
local function fixture()
    local p=make("v",0)
    AllPlayers={p}
    local d={debuffs={}}
    function d:GetDebuff(name) return self.debuffs[name] and self.debuffs[name].inst end
    p.components.debuffable=d
    local function attach(name)
        local buff={prefab=name,components={},IsValid=function() return true end}
        d.debuffs[name]={inst=buff}
        return buff
    end
    local night=attach("nightvision_buff")
    night.task=task(30)
    function night:OnLoad(data) self.task=task(data.remaining) end
    function night:OnSave(data) if self.task then data.remaining=self.task.left end end
    local food=attach("buff_attack")
    local timer={timers={buffover={paused=false},regenover={paused=true},other={paused=false}}}
    food.components.timer=timer
    function timer:PauseTimer(key) self.timers[key].paused=true end
    function timer:ResumeTimer(key) self.timers[key].paused=false end
    function timer:OnSave()
        local data={timers={}}
        for k,t in pairs(self.timers) do data.timers[k]={paused=t.paused} end
        return data,"refs"
    end
    return p,night,timer,d
end
for _,reason in ipairs({"exit","death","houndwarning","onremove"}) do
    local p,b,t=fixture()
    local old,save,serialize=b.task,b.OnSave,t.OnSave
    request(p,"free")
    assert(p.update and old.cancelled and not b.task)
    local data={} b:OnSave(data)
    local record,refs=t:OnSave()
    assert(data.remaining==30 and refs=="refs")
    assert(t.timers.buffover.paused and not record.timers.buffover.paused)
    assert(record.timers.regenover.paused and not t.timers.other.paused)
    if reason=="exit" then request(p,"exit") else p.events[reason](p) end
    assert(b.task.left==30 and b.OnSave==save and t.OnSave==serialize)
    assert(not t.timers.buffover.paused and t.timers.regenover.paused)
end
print("PASS effect save, resume, warning, death and player teardown")
do
    local p,b,t,d=fixture()
    request(p,"free")
    d.debuffs.nightvision_buff=nil
    t.timers.buffover={paused=true}
    request(p,"exit")
    assert(not b.task and t.timers.buffover.paused)
    print("PASS removed effects and replacement timers stay untouched")
end
do
    local p,b,t=fixture()
    request(p,"free")
    b.task=task(90)
    local save=b.OnSave
    local function other(self,data) save(self,data) end
    b.OnSave=other
    local record={} b:OnSave(record)
    assert(record.remaining==90)
    request(p,"exit")
    assert(b.task.left==90 and b.OnSave==other)
    print("PASS refreshed night vision and later save hook survive exit")
end

-- A different save hook can end observation after taking its copy but
-- before returning that copy to the game.
for _,kind in ipairs({"timer","night"}) do
    local p,b,t=fixture()
    local obj=kind=="timer" and t or b
    local original=obj.OnSave
    function obj:OnSave(...)
        local data,refs=original(self,...)
        p.events.houndwarning(p)
        return data,refs
    end
    request(p,"free")
    assert(p.update)
    if kind=="timer" then
        local data,refs=t:OnSave()
        assert(not data.timers.buffover.paused and data.timers.regenover.paused and refs=="refs",
            "temporary pause escaped into the record")
    else
        local record={}
        b:OnSave(record)
        assert(record.remaining==30,"night vision lost its saved duration")
    end
    assert(not p.update and not t.timers.buffover.paused and b.task.left==30)
end
print("PASS a warning inside the save hook preserves both saved and live durations")

for _,early in ipairs({true,false}) do
    local p,b,t=fixture()
    t.timers.regenover.paused=false
    local save,pause=t.OnSave,t.PauseTimer
    local count=0
    function t:PauseTimer(key)
        count=count+1
        if early then p.events.death(p) end
        pause(self,key)
        if not early then p.events.death(p) end
    end
    request(p,"free")
    assert(not p.update and not p.pss_watching)
    assert(count==1 and t.OnSave==save and not t.timers.buffover.paused and not t.timers.regenover.paused,
        "timer still paused after interrupted entry")
    assert(b.task and b.task.left==30)
end
print("PASS exit during a pause releases the active timer and skips the next one")

do
    local p,b=fixture()
    local cancel=b.task.Cancel
    function b.task:Cancel()
        cancel(self)
        p.events.houndwarning(p)
    end
    request(p,"free")
    assert(not p.update and b.task and not b.task.cancelled and b.task.left==30)
    print("PASS cancelling night vision cannot erase the replacement installed on exit")
end

-- Only the expiration event on the attached effect belongs to this pause.
-- The same name on a player, an unrelated prefab or a different target is
-- not enough to identify an effect.
for _,case in ipairs({
    {"umdebuff_moonburn","moonburnduration"},
    {"umdebuff_pyre_toxin","pyretoxinduration"},
    {"walterbonus_buff","walterbonus_timer"},
    {"shockstundebuff","stunover"},
    {"shockstundebuffimmunity","immunityover"},
    {"wixie_stinkdebuff","stinkyover"},
}) do
    local p,b,t,d=fixture()
    local name,key=case[1],case[2]
    local buff=d:GetDebuff("buff_attack")
    buff.prefab=name
    buff.components.debuff={target=p}
    t.inst=buff
    t.timers={[key]={paused=false},cooldown={paused=false},explode={paused=false}}
    request(p,"free")
    assert(p.update and t.timers[key].paused,name)
    assert(not t.timers.cooldown.paused and not t.timers.explode.paused)
    assert(not t:OnSave().timers[key].paused)
    request(p,"exit")
    assert(not t.timers[key].paused)
end
print("PASS verified attached custom lifetimes pause without freezing cooldowns or unrelated events")

for _,foreign in ipairs({"player","timer","target","unrelated","self"}) do
    local p,b,t,d=fixture()
    local buff=d:GetDebuff("buff_attack")
    t.inst=buff
    buff.prefab="umdebuff_moonburn"
    buff.components.debuff={target=p}
    if foreign=="player" then p.components.timer=t
    elseif foreign=="timer" then t.inst={}
    elseif foreign=="target" then buff.components.debuff.target={}
    elseif foreign=="self" then
        d.debuffs.buff_attack.inst=p
        p.components.timer=t
        t.inst=p
    else
        buff.prefab="another_mod"
        t.timers={moonburnduration={paused=false}}
    end
    request(p,"free")
    assert(p.update)
    for key,slot in pairs(t.timers) do
        if key~="regenover" then assert(not slot.paused,foreign) end
    end
    request(p,"exit")
end
print("PASS effect aliases do not pause player, foreign or unrelated timers")

do
    local p,b,t=fixture()
    t.timers.buffover.timeleft=30
    t.timers.other.timeleft=80
    t.timers.regenover.timeleft=90
    function t:GetTimeLeft(name) return self.timers[name].timeleft end
    function t:SetTimeLeft(name,left) self.timers[name].timeleft=math.max(left,0) end
    -- The native timer advances even a paused slot during a time skip.
    function t:LongUpdate(dt)
        for name in pairs(self.timers) do self:SetTimeLeft(name,self:GetTimeLeft(name)-dt) end
    end
    local update=t.LongUpdate
    request(p,"free")
    t:LongUpdate(40)
    assert(t:GetTimeLeft("buffover")==30 and t:GetTimeLeft("other")==40,"skip consumed a frozen buff")
    assert(t.timers.regenover.paused and t:GetTimeLeft("regenover")==50,"changed someone else's pause")
    t:SetTimeLeft("buffover",45)
    t:LongUpdate(10)
    request(p,"exit")
    assert(t.LongUpdate==update and not t.timers.buffover.paused and t:GetTimeLeft("buffover")==45)
    t:LongUpdate(5)
    assert(t:GetTimeLeft("buffover")==40)
    print("PASS native time skips spare only held slots and keep explicit duration changes")
end

do
    local p,b,t=fixture()
    local calls=0
    function t:SetTimeLeft(name,value) self.timers[name].timeleft=value end
    function t:LongUpdate(dt)
        calls=calls+1
        if calls==1 then error("third-party time skip error") end
        self:SetTimeLeft("buffover",0)
        return "continued"
    end
    request(p,"free")
    assert(not pcall(t.LongUpdate,t,60))
    t:SetTimeLeft("buffover",70)
    assert(t.timers.buffover.timeleft==70,"stale skip after error")
    local skip=t.LongUpdate
    local function later(self,dt) return skip(self,dt) end
    t.LongUpdate=later
    t.timers.buffover={paused=true,timeleft=35}
    assert(t:LongUpdate(1)=="continued" and t.timers.buffover.timeleft==0,"replacement timer blocked")
    request(p,"exit")
    assert(t.timers.buffover.paused and t.LongUpdate==later)
    assert(t:LongUpdate(2)=="continued")
    print("PASS failed skips, replaced slots and later hooks stay independent")
end

-- If another save hook replaces a paused slot before serializing it, the
-- replacement's own pause must not be converted to a running countdown.
do
    local p,b,t=fixture()
    local save=t.OnSave
    function t:OnSave()
        self.timers.buffover={paused=true,timeleft=90}
        return save(self)
    end
    request(p,"free")
    assert(t:OnSave().timers.buffover.paused,"a replaced timer lost its saved pause")
    request(p,"exit")
    assert(t.timers.buffover.paused)
    print("PASS a replacement made inside a save hook retains its own paused state")
end

-- A meal expires independently from the player's current temperature.
-- Its lifetime must be protected without also stopping survival statistics.
local function mealPlayer(delta)
    local p=make("meal",0)
    AllPlayers={p}
    local temp={inst=p,current=25}
    function temp:SetTemperatureInBelly(strength,duration)
        self.bellytime=GetTime()+duration
        self.bellytemperaturedelta=strength
        self.bellytask=task(duration)
    end
    function temp:OnSave()
        return {current=self.current,bellytemperaturedelta=self.bellytemperaturedelta,
            bellytime=self.bellytime-GetTime()},"meal refs"
    end
    p.components.temperature=temp
    p.components.age={PauseAging=error,OnSave=error,ResumeAging=error}
    temp:SetTemperatureInBelly(delta,3)
    return p,temp
end
for _,delta in ipairs({-40,40}) do
    local p,temp=mealPlayer(delta)
    local old,save=temp.bellytask,temp.OnSave
    request(p,"free")
    assert(p.update and old.cancelled and not temp.bellytask,"meal countdown is still running")
    advance(5)
    local data,refs=temp:OnSave()
    assert(data.bellytime==3 and data.bellytemperaturedelta==delta and refs=="meal refs")
    request(p,"exit")
    assert(temp.OnSave==save and temp.bellytask.left==3 and temp.bellytemperaturedelta==delta)
end
print("PASS ordinary spectator entry holds both food temperatures and resumes their original lifetimes")

do
    local p=make("carrying",0)
    AllPlayers={p}
    local owner=p
    local hot={temperaturedelta=40,chill=0}
    function hot:AddChill(n) self.chill=self.chill+n end
    local original=hot.AddChill
    local food={components={edible=hot,inventoryitem={GetGrandOwner=function() return owner end}}}
    local bag={components={container={ForEachItem=function(_,visit) visit(food) end}}}
    p.components.inventory.ForEachItem=function(_,visit) visit(bag) end
    request(p,"free")
    hot:AddChill(.25)
    assert(hot.chill==0,"the stored hot meal cooled despite its frozen freshness")
    owner=nil
    hot:AddChill(.25)
    assert(hot.chill==.25)
    owner=p
    request(p,"exit")
    hot:AddChill(.25)
    assert(hot.chill==.5 and hot.AddChill==original)
    print("PASS hot food stays warm in a held bag but cools on the ground and after exit")
end

-- A content mod can use a native prefab name but supply its own scheduler.
-- Unsupported clocks must not abort entry or receive a synthetic duration.
do
    local p,b,t=fixture()
    local n=b.task
    n.left=0/0
    request(p,"free")
    assert(p.update and b.task==n and not n.cancelled,"took over an invalid expiry")
    assert(t.timers.buffover.paused)
    request(p,"exit")
    local q,temp=mealPlayer(40)
    local old=temp.bellytask
    old.left="custom"
    request(q,"free")
    assert(q.update and temp.bellytask==old and not old.cancelled)
    request(q,"exit")
    print("PASS incompatible night and meal clocks stay with their original scheduler")
end

do
    local p,t=mealPlayer(40)
    local original=t.OnSave
    function t:OnSave()
        self:SetTemperatureInBelly(40,18)
        return original(self)
    end
    request(p,"free")
    advance(5)
    local record=t:OnSave()
    local replacement=t.bellytask
    assert(record.bellytime==18 and record.bellytemperaturedelta==40)
    request(p,"exit")
    assert(t.bellytask==replacement and not replacement.cancelled)
    print("PASS a warmed meal refreshed within the save callback keeps the new duration")
end

do
    local p,t=mealPlayer(40)
    local previous=t.bellytask
    function previous:Cancel()
        self.cancelled=true
        p.events.houndwarning(p)
    end
    request(p,"free")
    assert(not p.update and previous.cancelled and t.bellytask~=previous and t.bellytask.left==3)
    print("PASS interrupted meal suspension resumes the original lifetime exactly once")
end
