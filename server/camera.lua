local G = GLOBAL
local ns = "PureSpectatorServer"
local owner, focus, target, timer, cameraRoam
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

-- Smooth only this focus source in world space. DST already subtracts the
-- moving observer and needs the default 1.5 camera height when given an offset.
local function followOffset()
    local sx,sz
    return function(dt,params)
        local x,_,z = params.target.Transform:GetWorldPosition()
        if not sx or dt >= .2 or (x-sx)^2+(z-sz)^2 > 16 then
            sx,sz = x,z
        elseif dt > 0 then
            local alpha = 1-G.math.exp(-dt/.045)
            sx,sz = sx+(x-sx)*alpha,sz+(z-sz)*alpha
        end
        return G.Vector3(sx-x,1.5,sz-z)
    end
end

local function reset()
    if timer then timer:Cancel() end
    if focus and focus.inst:IsValid() then focus:StopFocusSource(owner,ns) end
    owner,focus,target,timer = nil,nil,nil,nil
end

AddClientModRPCHandler(ns,"state",function(id,msg,roam,jump)
    local free = G.string.sub(id,1,1)=="@"
    if PSSView then PSSView.state(id,roam,jump) end
    if msg~="" and G.ChatHistory then G.ChatHistory:OnSystemMessage("[观战] "..msg) end
    if owner and owner==G.ThePlayer and target and target.userid==id and target:IsValid()
        and focus and focus.inst:IsValid() and cameraRoam==roam then return end
    reset()
    if id == "" or not G.ThePlayer then return end
    owner = G.ThePlayer
    cameraRoam = roam
    -- Arrival of the control message can precede replication of the target.
    waitRelease=true
    timer = owner:DoPeriodicTask(2*G.FRAMES,function()
        if owner ~= G.ThePlayer then reset() return end
        local dx,dz = direction()
        if dx and roam~=false then
            if not free then
                free = true
                if focus and focus.inst:IsValid() then focus:StopFocusSource(owner,ns) end
                focus,target = nil,nil
            end
            SendModRPCToServer(GetModRPC(ns,"move"),dx,dz)
        end
        if free then return end
        local point = G.TheFocalPoint
        if not point then return end
        if target and target:IsValid() and target.userid==id and focus==point.components.focalpoint then return end
        for _,v in G.ipairs(G.AllPlayers) do
            if v.userid == id and v:IsValid() then
                local f = point.components.focalpoint
                if f and (target ~= v or focus ~= f) then
                    focus,target = f,v
                    f:StartFocusSource(owner,ns,v,G.math.huge,G.math.huge,1,nil,followOffset())
                    G.TheCamera:Snap()
                end
                return
            end
        end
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
bind(G.KEY_SPACE,2)
bind(G.KEY_UP,0)
bind(G.KEY_LEFT,-1)
bind(G.KEY_RIGHT,1)

-- Normal camera controls stop when the server disables character input.
local function rotate(control,down)
    if not down or not owner or owner ~= G.ThePlayer or not ready() then return end
    local pc = owner.components.playercontroller
    if pc and not pc:IsEnabled() then
        if (control == G.CONTROL_ROTATE_LEFT) ~= G.Profile:GetInvertCameraRotation() then
            pc:RotLeft()
        else
            pc:RotRight()
        end
    end
end
G.TheInput:AddControlHandler(G.CONTROL_ROTATE_LEFT,function(down) rotate(G.CONTROL_ROTATE_LEFT,down) end)
G.TheInput:AddControlHandler(G.CONTROL_ROTATE_RIGHT,function(down) rotate(G.CONTROL_ROTATE_RIGHT,down) end)