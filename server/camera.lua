local G = GLOBAL
local ns = "PureSpectatorServer"
local owner, focus, target, timer, cameraRoam, viewStamp
local function ready()
    local p = G.ThePlayer
    return p and p.HUD and G.TheFrontEnd:GetActiveScreen() == p.HUD and not p.HUD:HasInputFocus()
end
local waitRelease = false
local function direction()
    local input = G.TheInput
    local function axis(plus,minus)
        return (input:IsControlPressed(plus) and 1 or 0) - (input:IsControlPressed(minus) and 1 or 0)
    end
    local x = axis(G.CONTROL_MOVE_RIGHT,G.CONTROL_MOVE_LEFT)
    local y = axis(G.CONTROL_MOVE_DOWN,G.CONTROL_MOVE_UP)
    if x == 0 and y == 0 then waitRelease=false return end
    if waitRelease or not ready() then return end
    local r,d = G.TheCamera:GetRightVec(),G.TheCamera:GetDownVec()
    return r.x*x+d.x*y,r.z*x+d.z*y
end

-- Two low-pass stages soften packet steps. Account for FollowCamera's own
-- linear pan in the third stage, without changing global camera gains.
local function followOffset(v)
    local ax,az,bx,bz
    return function(dt,params)
        local x,_,z=v.Transform:GetWorldPosition()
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
            local a=1-G.math.exp(-dt/.066)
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
local function track(f,v,free)
    local lastX,lastZ,leadX,leadZ=nil,nil,0,0
    local updater={}
    function updater.UpdateFn(dt,params,parent,distSq)
        local cam=G.TheCamera
        if owner~=G.ThePlayer or focus~=f or target~=v or f.current_focus~=params
            or cam.target~=G.TheFocalPoint or not v:IsValid() then return end
        local x,_,z=v.Transform:GetWorldPosition()
        local dx,dz=x-(lastX or x),z-(lastZ or z)
        local dist2=dx*dx+dz*dz
        local snap=not lastX or dist2>(G.PLAYER_CAMERA_SEE_DISTANCE_SQ or 1600)
        lastX,lastZ=x,z
        local base=G.FocalPoint_CalcBaseOffset(dt,params,parent,distSq)
        local off=params.offset(dt,params)
        if free then
            -- Predict only confirmed movement, at most half a world unit.
            -- Decay while stationary, including blocked server moves.
            if snap or dt>=.2 or dist2>4 then
                leadX,leadZ=0,0
            elseif dt>0 then
                local decay=G.math.exp(-dt/.05)
                leadX,leadZ=leadX*decay+dx*.6,leadZ*decay+dz*.6
                local len=G.math.sqrt(leadX*leadX+leadZ*leadZ)
                if len>.5 then leadX,leadZ=leadX*.5/len,leadZ*.5/len end
            end
            off.x,off.z=off.x+leadX,off.z+leadZ
        end
        cam:SetOffset(base+off)
        if snap then cam:Snap() end
    end
    -- Keep the native source alive during replication gaps. The native base
    -- offset follows redirecttarget, while the updater checks its validity.
    f:StartFocusSource(owner,ns,owner,G.math.huge,G.math.huge,1,updater,followOffset(v),v)
end

-- The native stop resets the entire camera when removing its winning
-- source. Our updater only owns the offset. Relinquish that one source
-- before unregistering it, leaving zoom, pitch and other sources alone.
local function release()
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

local function reset(keepNight)
    if not keepNight then automatic=false clearNight() end
    if timer then timer:Cancel() end
    release()
    owner,focus,target,timer = nil,nil,nil,nil
end

AddClientModRPCHandler(ns,"state",function(id,msg,roam,jump,stamp,slots,creature)
    if id=="" or owner~=G.ThePlayer then automatic=false clearNight() end
    viewStamp=stamp
    local free = G.string.sub(id,1,1)=="@"
    if PSSView then PSSView.state(id,roam,jump,stamp,slots,creature) end
    if msg~="" and G.ChatHistory then G.ChatHistory:OnSystemMessage("[观战] "..msg) end
    if id~="" and not free and owner and owner==G.ThePlayer and target and target.userid==id and target:IsValid()
        and focus and focus.inst:IsValid() and cameraRoam==roam then return end
    reset(true)
    if id == "" or not G.ThePlayer then return end
    owner = G.ThePlayer
    cameraRoam = roam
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
    timer = owner:DoPeriodicTask(2*G.FRAMES,function()
        if owner ~= G.ThePlayer then reset() return end
        if vision and vision~=owner.components.playervision then clearNight() end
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
end)

if G.TheNet:IsDedicated() then return end
local function bind(key,step)
    G.TheInput:AddKeyDownHandler(key,function()
        if G.TheInput:IsKeyDown(G.KEY_SHIFT) and ready() then
            if step == 2 and not owner then return end
            waitRelease = true
            SendModRPCToServer(GetModRPC(ns,"request"),step)
        end
    end)
end
local function pick(v)
    if not owner or owner~=G.ThePlayer or not ready() then return end
    if not v or not PSSSpecies[v.prefab] or not v.Network or not v:IsValid() or not v.entity:IsVisible() then
        if G.ChatHistory then G.ChatHistory:OnSystemMessage("[观战] 请指向生物或木船，也可点击附近目标") end
        return
    end
    local ok=G.pcall(SendModRPCToServer,GetModRPC(ns,"request"),"creature",v,viewStamp)
    if not ok and G.ChatHistory then G.ChatHistory:OnSystemMessage("[观战] 无法发送跟随目标") end
end
function PSSNearest()
    if not owner or owner~=G.ThePlayer or not ready() then return end
    local x,y,z=owner.Transform:GetWorldPosition()
    local w,h=G.TheSim:GetScreenSize()
    local best,distance=nil,401
    for _,v in G.ipairs(G.TheSim:FindEntities(x,y,z,20,nil,{"INLIMBO","NOCLICK","invisible","player"})) do
        if PSSSpecies[v.prefab] and v.Network and v:IsValid() and v.entity:IsVisible()
            and not v.entity:GetParent() and not v:HasTag("dead") then
            local d=owner:GetDistanceSqToInst(v)
            if d<=400 and d<distance then
                local sx,sy=G.TheSim:GetScreenPos(v.Transform:GetWorldPosition())
                if sx and sy and sx>=0 and sx<w and sy>=0 and sy<h then best,distance=v,d end
            end
        end
    end
    pick(best)
end
if G.KEY_F then
    G.TheInput:AddKeyDownHandler(G.KEY_F,function()
        if not owner or owner~=G.ThePlayer or not ready() or not G.TheInput:IsKeyDown(G.KEY_SHIFT)
            or G.TheInput:GetHUDEntityUnderMouse() then return end
        pick(G.TheInput:GetWorldEntityUnderMouse())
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
        local controls=owner.HUD.controls
        if controls and controls.craftingmenu and controls.craftingmenu.focus then return end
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
