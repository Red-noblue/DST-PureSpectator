-- Server lab only. Append to a disposable copy of modmain.lua so these
-- adapters share the actual session, save hook and reverse-order cleanup.
-- Do not modimport this file or put it in a Workshop build.
do
    local function survival(p,s,age)
        if not age or (age.inst and age.inst~=p) or age.last_pause_time~=nil
            or not age.OnSave or not age.PauseAging or not age.ResumeAging then return end

        -- PauseAging is idempotent. Even a second call in the same tick can
        -- mean that a death handler now owns the pause.
        local pause,raw=age.PauseAging,G.rawget(age,"PauseAging")
        local ours=false
        local function transfer(self,...)
            if self==age then ours=false end
            return pause(self,...)
        end
        local function owns()
            return ours and p:IsValid() and p.components.age==age
                and age.last_pause_time~=nil and not G.IsEntityDeadOrGhost(p)
        end
        local function save(_,data)
            if ours and data then data.ispaused=nil end
        end
        if not install(s,s.effectUndo,age,"PauseAging",transfer,function()
            if age.PauseAging==transfer then age.PauseAging=raw end
        end) then return end
        if holdEffect(s,age,owns,save,function() age:ResumeAging() end)
            and age.last_pause_time==nil and p.components.age==age then
            ours=true
            pause(age)
            -- A forwarding mod can end observation before calling the native method.
            if s.closed and owns() then age:ResumeAging() end
        end
    end

    -- All native warming and cooling meals use one expiry task, regardless
    -- of recipe. Keep the effect itself in place and suspend only its end.
    local function meal(p,s,temp)
        if not temp or (temp.inst and temp.inst~=p) or not temp.OnSave
            or not temp.SetTemperatureInBelly then return end
        local task,delta,due=temp.bellytask,temp.bellytemperaturedelta,temp.bellytime
        if not task or not task.Cancel or delta==nil or not due then return end
        local left=G.GetTaskRemaining(task)
        if not left or left<=0 then return end
        local function owns()
            return p:IsValid() and p.components.temperature==temp and temp.bellytask==nil
                and temp.bellytime==due and temp.bellytemperaturedelta==delta
        end
        local function save(_,data)
            -- An exit can happen between the native copy and this callback.
            -- Patch only a copy that still contains the old deadline.
            if data and data.bellytemperaturedelta==delta and data.bellytime==due-G.GetTime() then
                data.bellytime=left
            end
        end
        local function resume() temp:SetTemperatureInBelly(delta,left) end
        if holdEffect(s,temp,owns,save,resume) and temp.bellytask==task then
            temp.bellytask=nil
            task:Cancel()
        end
    end

    local effects=freezeEffects
    freezeEffects=function(p,s)
        effects(p,s)
        if sessions[p]==s then survival(p,s,p.components.age) end
        if sessions[p]==s then meal(p,s,p.components.temperature) end
    end
end
