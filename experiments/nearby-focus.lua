-- Research only. A temporary lens on a locally replicated creature.
-- Never changes the authoritative player follow target, body or return point.
local candidates={rabbit=true,chester=true,glommer=true,beefalo=true,dragonfly=true}
local function visible(v)
    return v and v:IsValid() and v.Network and v.Transform and v.entity:IsVisible()
        and not v:HasTag("INLIMBO") and not v:HasTag("NOCLICK")
        and not v:HasTag("invisible") and not v:HasTag("player")
        and not v.entity:GetParent() and candidates[v.prefab]==true
end

local function hover(input,ready)
    if not ready or input:GetHUDEntityUnderMouse() then return end
    local v=input:GetWorldEntityUnderMouse()
    if visible(v) then return v end
end

-- The adapter provides server-owned lookups and the production permission,
-- arena, geometry and boss guards. No client-supplied coordinate or radius.
local function nearby(api,s,v)
    if not visible(v) or v:IsAsleep() or not v.components.health
        or v.components.health:IsDead() then return false end
    local x,_,z=v.Transform:GetWorldPosition()
    local function close(inst)
        local px,_,pz=inst.Transform:GetWorldPosition()
        return (px-x)^2+(pz-z)^2<=20*20
    end
    return close(s.owner) and close(s.target) and api.allowed(v,x,z)
end

local function current(api,p,stamp)
    local s=api.session(p)
    if s and s.owner==p and s.stamp==stamp and stamp and not s.free
        and api.canObserve(p) and api.validPlayer(s.target) then return s end
end

local function selectTarget(api,p,stamp,guid)
    if type(guid)~="number" or not (guid>0 and guid<2^32 and guid%1==0) then return end
    local s=current(api,p,stamp)
    if not s then return end
    local v=api.lookup(guid)
    if v and v.GUID==guid and nearby(api,s,v) then
        return {owner=p,stamp=stamp,anchor=s.target,entity=v,guid=guid}
    end
end

-- Called after the normal server follow checks. Discard the handle on any
-- outcome except "focus". Returning to a player never resurrects a session.
local function check(api,h)
    local s=current(api,h.owner,h.stamp)
    if not s or s.target~=h.anchor then return "discard" end
    if api.lookup(h.guid)~=h.entity or not nearby(api,s,h.entity) then return "player" end
    return "focus",h.entity
end

return {hover=hover,selectTarget=selectTarget,check=check}
