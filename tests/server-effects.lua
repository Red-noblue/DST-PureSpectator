-- Regression probes for attached effects. No client or game assets required.
local make,request=assert(loadfile("tests/server-state.lua"))("benchmark")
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
