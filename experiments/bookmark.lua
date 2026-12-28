-- Offline candidate. One server-owned free-view position per session.
-- Never store a player-supplied coordinate, camera angle, or a save record.
local function available(api,session)
    return session and session.free and api.canUse(session) and not api.locked(session)
end
local function finite(x)
    return type(x)=="number" and math.abs(x)<math.huge
end
local function valid(api,x,z)
    return finite(x) and finite(z) and api.safe(x,z) and not api.conflict(x,z)
end
local function act(api,player,stamp,op)
    local s=api.session(player)
    if not s or not stamp or s.stamp~=stamp then return "stale" end
    if not api.canObserve(player) or not api.roam() then return "exit" end
    if not available(api,s) or not api.jump() then return "blocked" end
    local x,_,z=player.Transform:GetWorldPosition()
    if not valid(api,x,z) then return "exit" end
    if op=="mark" then
        s.mark={world=api.world(),x=x,z=z}
        return "marked"
    end
    if op~="return" then return "blocked" end
    local m=s.mark
    if not m then return "empty" end
    if m.world~=api.world() or not valid(api,m.x,m.z) then
        s.mark=nil
        return "invalid"
    end
    player.Physics:Teleport(m.x,0,m.z)
    return "returned"
end
return act
