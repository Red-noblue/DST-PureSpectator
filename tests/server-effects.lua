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
