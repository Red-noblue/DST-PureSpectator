-- Exercise the optional extension in the very same Lua scope as the server.
-- No test entry points, extra files or debug library in the installable mod.
local function read(path)
    local f=assert(io.open(path,"r"))
    local text=f:read("*a")
    f:close()
    return text
end
local fixture=assert(loadfile("tests/server-state.lua"))
local function run(path)
    if path~="server/modmain.lua" then return dofile(path) end
    local code=read(path).."\n"..read("experiments/character-clocks.lua")
    return assert(loadstring(code,"@clock-lab"))()
end
setfenv(fixture,setmetatable({dofile=run},{__index=_G,__newindex=_G}))
local make,request,_,advance=fixture("benchmark")
function GetTaskRemaining(t) return t.at-GetTime() end

local function player()
    local p=make("clock",0)
    AllPlayers={p}
    local age={inst=p,offset=0}
    function age:GetAge() return (self.last_pause_time or GetTime())-self.offset end
    function age:PauseAging() self.last_pause_time=self.last_pause_time or GetTime() end
    function age:ResumeAging()
        if self.last_pause_time then
            self.offset=self.offset+(GetTime()-self.last_pause_time)
            self.last_pause_time=nil
        end
    end
    function age:OnSave()
        return {age=self:GetAge(),ispaused=self.last_pause_time and true},"age refs"
    end
    local temp={inst=p}
    function temp:SetTemperatureInBelly(delta,duration)
        if self.bellytask then self.bellytask:Cancel() end
        self.bellytemperaturedelta=delta
        self.bellytime=GetTime()+duration
        self.bellytask={at=self.bellytime,Cancel=function(t) t.cancelled=true end}
    end
    function temp:OnSave()
        return {bellytemperaturedelta=self.bellytemperaturedelta,
            bellytime=self.bellytime and self.bellytime-GetTime()},"meal refs"
    end
    p.components.age,p.components.temperature=age,temp
    return p,age,temp
end

for _,kind in ipairs({"exit","houndwarning","despawn"}) do
    local p,a,t=player()
    local save,pause,saveMeal=a.OnSave,a.PauseAging,t.OnSave
    local before=a:GetAge()
    t:SetTemperatureInBelly(-3,5)
    local old=t.bellytask
    request(p,"free")
    advance(12)
    assert(p.update and a:GetAge()==before and old.cancelled and not t.bellytask)
    local age,ref=a:OnSave()
    local meal,extra=t:OnSave()
    assert(age.age==before and not age.ispaused and ref=="age refs")
    assert(meal.bellytime==5 and meal.bellytemperaturedelta==-3 and extra=="meal refs")
    if kind=="exit" then request(p,"exit")
    elseif kind=="despawn" then p:OnDespawn()
    else p.events.houndwarning(p) end
    assert(not p.update and a.OnSave==save and a.PauseAging==pause and t.OnSave==saveMeal)
    advance(1)
    assert(a:GetAge()==before+1 and GetTaskRemaining(t.bellytask)==4)
end
print("PASS clock lab: cold food and survival time across exit, warning and despawn")

do
    local p,a,t=player()
    a:PauseAging()
    local old=a.last_pause_time
    request(p,"free")
    advance(5)
    request(p,"exit")
    assert(a.last_pause_time==old and a:OnSave().ispaused and not t.bellytask)
    print("PASS clock lab: existing pause and empty stomach untouched")
end

do
    local p,a,t=player()
    t:SetTemperatureInBelly(1,3)
    request(p,"free")
    a:PauseAging() -- Second owner, same simulation tick.
    t:SetTemperatureInBelly(1,9)
    local replacement=t.bellytask
    advance(1)
    assert(a:OnSave().ispaused and t:OnSave().bellytime==8)
    request(p,"exit")
    assert(a.last_pause_time and t.bellytask==replacement and not replacement.cancelled)
    print("PASS clock lab: same-tick pause takeover and same-strength meal refresh")
end

do
    local p,a,t=player()
    t:SetTemperatureInBelly(1,3)
    local old=t.OnSave
    function t:OnSave()
        local data,refs=old(self)
        request(p,"exit")
        return data,refs
    end
    request(p,"free")
    advance(7)
    local data,refs=t:OnSave()
    assert(not p.update and data.bellytime==3 and refs=="meal refs")
    assert(GetTaskRemaining(t.bellytask)==3 and not a.last_pause_time)
    print("PASS clock lab: exit inside native serializer")
end

do
    local p,a,t=player()
    t:SetTemperatureInBelly(1,3)
    request(p,"free")
    p.dead=true
    p.events.death(p)
    assert(a.last_pause_time and not p.update)
    local q,b,u=player()
    u:SetTemperatureInBelly(-1,4)
    request(q,"free")
    q.components.age,q.components.temperature={},{}
    request(q,"exit")
    assert(b.last_pause_time and not u.bellytask)
    print("PASS clock lab: native death pause and replacement components win")
end

do
    local p,a=player()
    local pause=a.PauseAging
    function a:PauseAging()
        p.events.houndwarning(p)
        pause(self)
    end
    request(p,"free")
    assert(not p.update and not a.last_pause_time, "pause completed after exit")
    print("PASS clock lab: exit while the native pause is being installed")
end

do
    local p,a,t=player()
    local save=a.OnSave
    function a:OnSave()
        local data,refs=save(self)
        request(p,"exit")
        return data,refs
    end
    t:SetTemperatureInBelly(4,7)
    request(p,"free")
    advance(4)
    local data,refs=a:OnSave()
    assert(not p.update and not data.ispaused and not a.last_pause_time and refs=="age refs")
    assert(GetTaskRemaining(t.bellytask)==7)
    print("PASS clock lab: exit during survival-time serialization")
end
