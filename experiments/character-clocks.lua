-- Server lab only. Append to a disposable copy of modmain.lua so this
-- survival clock shares the actual session, save hook and reverse-order cleanup.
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
        if not install(s,age,"PauseAging",transfer,function()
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

    local effects=freezeEffects
    freezeEffects=function(p,s)
        effects(p,s)
        if sessions[p]==s then survival(p,s,p.components.age) end
    end
end
