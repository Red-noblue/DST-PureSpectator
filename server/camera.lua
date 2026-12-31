local G = GLOBAL
local ns = "PureSpectatorServer"
local owner, focus, target, timer, cameraRoam, viewStamp
local function ready()
    local p = G.ThePlayer
    local h=p and p.HUD
    if not h or G.TheFrontEnd:GetActiveScreen()~=h or h:HasInputFocus() then return false end
    local menu=h.controls and h.controls.craftingmenu
    return not ((menu and menu.focus) or (h.IsCraftingOpen and h:IsCraftingOpen())
        or (h.IsSpellWheelOpen and h:IsSpellWheelOpen()) or (h.IsCommandWheelOpen and h:IsCommandWheelOpen())
        or (G.TheCamera and G.TheCamera.cutscene))
end
PSSInputReady=ready
local waitRelease = false
local function direction()
    local input = G.TheInput
    local function axis(plus,minus)
        return (input:IsControlPressed(plus) and 1 or 0) - (input:IsControlPressed(minus) and 1 or 0)
    end
    local x = axis(G.CONTROL_MOVE_RIGHT,G.CONTROL_MOVE_LEFT)
    local y = axis(G.CONTROL_MOVE_DOWN,G.CONTROL_MOVE_UP)
    if x == 0 and y == 0 then waitRelease=false return end
    if not ready() then waitRelease=true end
    if waitRelease then return end
    local r,d = G.TheCamera:GetRightVec(),G.TheCamera:GetDownVec()
    return r.x*x+d.x*y,r.z*x+d.z*y
end

-- Two low-pass stages soften packet steps. Account for FollowCamera's own
-- linear pan in the third stage, without changing global camera gains.
local function followOffset(v)
    local ax,az,bx,bz,lastDt,alpha
    return function(dt,params,x,z)
        if x==nil or z==nil then
            local y
            x,y,z=v.Transform:GetWorldPosition()
        end
        local cam=G.TheCamera
        local pos=cam.currentpos
        local gain=cam.pangain
        local dx,dz=0,0
        if not ax or dt>=.2 or (x-ax)^2+(z-az)^2>16 then
            ax,az,bx,bz=x,z,x,z
        elseif dt>0 and (not pos or not gain or gain<=0) then
            -- Retain the simple filter for cameras without native pan state.
            local a=1-G.math.exp(-dt/.045)
            ax,az=ax+(x-ax)*a,az+(z-az)*a
            bx,bz=ax,az
            dx,dz=ax-x,az-z
        elseif dt>0 then
            if dt~=lastDt then
                lastDt,alpha=dt,1-G.math.exp(-dt/.066)
            end
            local a=alpha
            ax,az=ax+(x-ax)*a,az+(z-az)*a
            bx,bz=bx+(ax-bx)*a,bz+(az-bz)*a
            dx,dz=bx-x,bz-z
            if gain*dt<1 then
                local k=G.math.min(3,G.math.max(0,a/(gain*dt)-1))
                local ox,oz=(bx-pos.x)*k,(bz-pos.z)*k
                local len2=ox*ox+oz*oz
                if len2>4 then
                    local scale=2/G.math.sqrt(len2)
                    ox,oz=ox*scale,oz*scale
                end
                dx,dz=dx+ox,dz+oz
            end
        end
        return G.Vector3(dx,1.5,dz)
    end
end

-- FocalPoint calls this only for the winning source. Snap reads the
-- installed offset immediately, so it must happen after SetOffset.
local trackedId,allowLead
local function track(f,v,free)
    -- A valid network entity can lose or change its userid between ticks.
    local identity=not free and v.userid or nil
    trackedId=identity
    local lastX,lastZ,leadX,leadZ=nil,nil,0,0
    local updater={}
    local offset=followOffset(v)
    function updater.UpdateFn(dt,params,parent,distSq)
        local cam=G.TheCamera
        if owner~=G.ThePlayer or focus~=f or target~=v or f.current_focus~=params
            or cam.target~=G.TheFocalPoint or not v:IsValid() or (identity and v.userid~=identity) then return end
        local x,_,z=v.Transform:GetWorldPosition()
        local dx,dz=x-(lastX or x),z-(lastZ or z)
        local dist2=dx*dx+dz*dz
        local snap=not lastX or dist2>(G.PLAYER_CAMERA_SEE_DISTANCE_SQ or 1600)
        lastX,lastZ=x,z
        local base=G.FocalPoint_CalcBaseOffset(dt,params,parent,distSq)
        -- Preserve the two-argument contract for offsets wrapped by other mods.
        local off
        if params.offset==offset then off=offset(dt,params,x,z)
        else off=params.offset(dt,params) end
        if free then
            -- Predict only confirmed movement, at most half a world unit.
            -- Decay while stationary, including blocked server moves.
            if not allowLead or snap or dt>=.2 or dist2>4 then
                leadX,leadZ=0,0
            elseif dt>0 then
                local decay=G.math.exp(-dt/.05)
                leadX,leadZ=leadX*decay+dx*.6,leadZ*decay+dz*.6
                local len=G.math.sqrt(leadX*leadX+leadZ*leadZ)
                if len>.5 then leadX,leadZ=leadX*.5/len,leadZ*.5/len end
            end
            off.x,off.z=off.x+leadX,off.z+leadZ
        end
        -- A third-party offset or camera callback can end the session mid-frame.
        if focus~=f or target~=v or f.current_focus~=params or cam~=G.TheCamera then return end
        cam:SetOffset(base+off)
        if snap and focus==f and f.current_focus==params and cam==G.TheCamera then cam:Snap() end
    end
    -- Keep the native source alive during replication gaps. The native base
    -- offset follows redirecttarget, while the updater checks its validity.
    f:StartFocusSource(owner,ns,owner,G.math.huge,G.math.huge,1,updater,offset,v)
end

-- The native stop resets the entire camera when removing its winning
-- source. Our updater only owns the offset. Relinquish that one source
-- before unregistering it, leaving zoom, pitch and other sources alone.
local function release()
    trackedId,allowLead=nil,nil
    if not focus or not focus.inst:IsValid() then return end
    local current=focus.current_focus
    local cam=G.TheCamera
    if current and current.source==owner and current.id==ns and cam and cam.SetDefaultOffset then
        focus.current_focus=nil
        if cam.target==G.TheFocalPoint and G.TheFocalPoint and G.TheFocalPoint.components.focalpoint==focus
            and not cam.cutscene then cam:SetDefaultOffset() end
    end
    focus:StopFocusSource(owner,ns)
end

-- Client only. Never change the followed player's vision or create a light.
local source,vision,viewer={},nil,nil
local automatic,nextLight=false,0
local function clearNight()
    local v,p=vision,viewer
    vision,viewer=nil,nil
    if p and p.RemoveEventCallback then p:RemoveEventCallback("onremove",clearNight) end
    if v then
        local ok,err=G.pcall(v.PopForcedNightVision,v,source)
        if not ok then G.print("[PureSpectator] night vision cleanup failed",err) end
    end
end
PSSNight={
    active=function() return vision~=nil end,
    toggle=function(quiet)
        if vision then clearNight() return end
        if not owner or owner~=G.ThePlayer then return end
        local v=owner.components.playervision
        -- The native last pop clears non-stack overrides, so leave those alone.
        if not v or not v.PushForcedNightVision or not v.PopForcedNightVision
            or not v.forcednightvisionstack or #v.forcednightvisionstack>0
            or v:HasNightVision() or v.overridecctable or v.nonightvisioncc
            or v.forcednightvisionambienttable then
            if not quiet and G.ChatHistory then G.ChatHistory:OnSystemMessage("[观战] 保留当前视野，未额外开启夜视") end
            return
        end
        vision,viewer=v,owner
        if owner.ListenForEvent then owner:ListenForEvent("onremove",clearNight) end
        if not G.pcall(v.PushForcedNightVision,v,source,-1000) then clearNight() end
    end,
}

local function updateLight()
    if not automatic or not owner or owner~=G.ThePlayer or G.GetTime()<nextLight then return end
    nextLight=G.GetTime()+.5
    local watcher=owner.LightWatcher
    local light=watcher and watcher.GetLightValue and watcher:GetLightValue()
    if G.type(light)~="number" or light~=light then clearNight() return end
    if light<.10 and not vision then PSSNight.toggle(true)
    elseif light>.18 and vision then clearNight() end
end
function PSSNight.label()
    return automatic and "自动夜视" or (vision and "常亮" or "夜视关")
end
function PSSNight.cycle()
    if not owner or owner~=G.ThePlayer then return end
    if automatic then
        automatic=false
        if not vision then PSSNight.toggle() end
    elseif vision then clearNight()
    else automatic,nextLight=true,0 updateLight() end
end

-- Cancel existing local automation on confirmed entry. Never remove the
-- third-party components or patch input methods. Avoid repeated stops for
-- stale task handles left by an incompatible version of an optional mod.
local stoppedAction,stoppedSelection,stoppedRoute,staleHighlight
local function interrupt(obj,key)
    local fn=obj[key]
    if G.type(fn)=="function" then G.pcall(fn,obj) end
end
local function stopAutomation(p)
    local c=p.components
    local q=c and c.actionqueuer
    if q and not q.removed and q.inst==p then
        local action,selection=q.action_thread,q.selection_thread or q.clicked
        local changed=(action and action~=stoppedAction) or (selection and selection~=stoppedSelection)
        stoppedAction,stoppedSelection=action,selection
        -- RB3 can leave a selected entity after the selection thread ends.
        -- A left-click entry has value false, so check the key, not the value.
        local entries=q.selected_ents
        local selected=G.type(entries)=="table" and G.next(entries)
        if changed then
            interrupt(q,"ClearSelectionThread")
            interrupt(q,"ClearActionThread")
        end
        if changed or (selected and selected~=staleHighlight) then
            interrupt(q,"ClearSelectedEntities")
        end
        -- Allow an immediate reselection, but never retry a stuck entry every tick.
        staleHighlight=selected and q.selected_ents==entries and entries[selected]~=nil and selected or nil
    else
        staleHighlight=nil
    end
    local path=c and c.ngl_pathfollower
    local route=path and path.inst==p and path.in_updating and (path.dest or path.path)
    local changed=route and route~=stoppedRoute
    stoppedRoute=route
    if changed then interrupt(path,"ForceStop") end
end

local canPick,canResume
local function updateBar(...)
    if not PSSView then return end
    local ok,err=G.pcall(PSSView.state,...)
    if not ok then G.print("[PureSpectator] HUD update failed",err) end
end

local function reset(keepNight)
    if not keepNight then automatic=false clearNight() end
    if timer then timer:Cancel() end
    release()
    owner,focus,target,timer = nil,nil,nil,nil
    if not keepNight then
        stoppedAction,stoppedSelection,stoppedRoute,staleHighlight=nil,nil,nil,nil
        updateBar("")
    end
end

AddClientModRPCHandler(ns,"state",function(id,msg,roam,jump,stamp,slots,creature,vitals)
    if id=="" or owner~=G.ThePlayer then
        stoppedAction,stoppedSelection,stoppedRoute,staleHighlight=nil,nil,nil,nil
        automatic=false
        clearNight()
    end
    canPick=roam and jump and id~=""
    canResume=G.string.sub(id,1,1)=="@" and #id>1
    viewStamp=stamp
    local free = G.string.sub(id,1,1)=="@"
    updateBar(id,roam,jump,stamp,slots,creature,vitals)
    if msg~="" and G.ChatHistory then G.ChatHistory:OnSystemMessage("[观战] "..msg) end
    if id~="" and not free and owner and owner==G.ThePlayer and target and trackedId==id and target.userid==id and target:IsValid()
        and focus and focus.inst:IsValid() and cameraRoam==roam then return end
    reset(true)
    if id == "" or not G.ThePlayer then return end
    owner = G.ThePlayer
    cameraRoam = roam
    stopAutomation(owner)
    -- Arrival of the control message can precede replication of the target.
    waitRelease=true
    local missingSince
    local function missing()
        missingSince=missingSince or G.GetTime()
        if G.GetTime()-missingSince>=8 then
            reset()
            SendModRPCToServer(GetModRPC(ns,"request"),"missing",id,viewStamp)
        end
    end
    local task
    task = owner:DoPeriodicTask(2*G.FRAMES,function()
        if not task or timer~=task then return end
        if owner ~= G.ThePlayer then reset() return end
        if vision and vision~=owner.components.playervision then clearNight() end
        stopAutomation(owner)
        updateLight()
        local dx,dz = direction()
        if dx and roam~=false then
            if not free then
                free = true
                release()
                focus,target = nil,nil
            end
            SendModRPCToServer(GetModRPC(ns,"move"),dx,dz)
        end
        local point = G.TheFocalPoint
        local f=point and point.components.focalpoint
        if not f or not f.inst:IsValid() then return missing() end
        if focus and focus~=f then
            release()
            focus,target=nil,nil
        end
        if free then
            -- Only read the native preference on the control tick. Never change
            -- the profile or switch the character's movement predictor.
            local profile=G.Profile
            allowLead=not (profile and profile.GetMovementPredictionEnabled)
                or profile:GetMovementPredictionEnabled()~=false
            missingSince=nil
            if owner.Transform and (focus~=f or target~=owner) then
                focus,target=f,owner
                track(f,owner,true)
            end
            return
        end
        if target and target:IsValid() and target.userid==id and focus==point.components.focalpoint then missingSince=nil return end
        for _,v in G.ipairs(G.AllPlayers) do
            if v.userid == id and v:IsValid() then
                missingSince=nil
                if target ~= v or focus ~= f then
                    focus,target = f,v
                    track(f,v,false)
                end
                return
            end
        end
        missing()
    end,0)
    timer=task
end)

if G.TheNet:IsDedicated() then return end
-- Keyboard shortcuts are local and opt-in. Never consume another mod's events.
local shortcuts=false
PSSShortcuts={enabled=function() return shortcuts end,toggle=function() shortcuts=not shortcuts end}
local function chord()
    local input=G.TheInput
    return shortcuts and ready() and input:IsKeyDown(G.KEY_SHIFT)
        and not (G.KEY_CTRL and input:IsKeyDown(G.KEY_CTRL))
        and not (G.KEY_ALT and input:IsKeyDown(G.KEY_ALT))
end
local function bind(key,step)
    G.TheInput:AddKeyDownHandler(key,function()
        if not chord() or (step~=0 and (not owner or owner~=G.ThePlayer)) then return end
        if step==2 and not canResume then return end
        waitRelease=true
        SendModRPCToServer(GetModRPC(ns,"request"),step)
    end)
end
local function candidate(v)
    if not v or not PSSSpecies[v.prefab] or not v:IsValid() or not v.Network or not v.Transform
        or not v.entity:IsVisible() or v.entity:GetParent() or v:HasTag("dead")
        or v:HasTag("INLIMBO") or v:HasTag("NOCLICK") or v:HasTag("invisible") or v:HasTag("player") then return end
    local d=owner:GetDistanceSqToInst(v)
    if not (d<=400) then return end
    local w,h=G.TheSim:GetScreenSize()
    local x,y=G.TheSim:GetScreenPos(v.Transform:GetWorldPosition())
    if x and y and x>=0 and x<w and y>=0 and y<h then
        return {entity=v,d=d,side=x<w/3 and "左" or x>2*w/3 and "右" or "中",stamp=viewStamp,viewer=owner}
    end
end
local function selecting()
    return canPick and owner and owner==G.ThePlayer and ready()
end
function PSSCandidates()
    local list={}
    if selecting() then
        local x,y,z=owner.Transform:GetWorldPosition()
        for _,v in G.ipairs(G.TheSim:FindEntities(x,y,z,20,nil,{"INLIMBO","NOCLICK","invisible","player"})) do
            local item=candidate(v)
            if item then list[#list+1]=item end
        end
        G.table.sort(list,function(a,b)
            return a.d<b.d or (a.d==b.d and a.entity.GUID<b.entity.GUID)
        end)
    end
    return list
end
function PSSPick(item)
    if not selecting() then return end
    if not item or item.viewer~=owner or item.stamp~=viewStamp or not candidate(item.entity) then
        if G.ChatHistory then G.ChatHistory:OnSystemMessage("[观战] 未找到有效目标，请重新选择") end
        return
    end
    local ok=G.pcall(SendModRPCToServer,GetModRPC(ns,"request"),"creature",item.entity,viewStamp)
    if not ok and G.ChatHistory then G.ChatHistory:OnSystemMessage("[观战] 无法发送跟随目标") end
end
function PSSNearest() PSSPick(PSSCandidates()[1]) end
if G.KEY_F then
    G.TheInput:AddKeyDownHandler(G.KEY_F,function()
        if chord() and selecting() and not G.TheInput:GetHUDEntityUnderMouse() then
            PSSPick(candidate(G.TheInput:GetWorldEntityUnderMouse()))
        end
    end)
end
bind(G.KEY_SPACE,2)
bind(G.KEY_UP,0)
bind(G.KEY_LEFT,-1)
bind(G.KEY_RIGHT,1)

-- Normal camera controls stop when the server disables character input.
local function cameraControl(control,down)
    if not down or not owner or owner ~= G.ThePlayer or not ready() then return end
    local current=focus and focus.current_focus
    if current and (current.source~=owner or current.id~=ns) then return end
    local pc = owner.components.playercontroller
    if not pc or not G.TheCamera or G.TheCamera.cutscene or not G.TheCamera:CanControl() then return end
    local enabled,blocking=pc:IsEnabled()
    if enabled or blocking then return end
    if control==G.CONTROL_ZOOM_IN or control==G.CONTROL_ZOOM_OUT then
        if control==G.CONTROL_ZOOM_IN then G.TheCamera:ZoomIn() else G.TheCamera:ZoomOut() end
    else
        if (control == G.CONTROL_ROTATE_LEFT) ~= G.Profile:GetInvertCameraRotation() then
            pc:RotLeft()
        else
            pc:RotRight()
        end
    end
end
local function bindControl(control)
    G.TheInput:AddControlHandler(control,function(down) cameraControl(control,down) end)
end
bindControl(G.CONTROL_ROTATE_LEFT)
bindControl(G.CONTROL_ROTATE_RIGHT)
bindControl(G.CONTROL_ZOOM_IN)
bindControl(G.CONTROL_ZOOM_OUT)
