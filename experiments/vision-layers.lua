-- Client lab only. Pass the local player and keep the returned cleanup function.
-- Test the common dust container separately from its sibling blinders.
return function(G, p, color, dust)
    local v, h = p.components.playervision, p.HUD
    if not v or v:HasNightVision() or #v.forcednightvisionstack > 0
        or v.overridecctable or v.nonightvisioncc or v.forcednightvisionambienttable then
        return nil, "existing vision override"
    end
    local source = {}
    local light = {colour=G.Vector3(.8,.8,.8), time=.25}
    local ambient = {PHASE_COLOURS={default={day=light,dusk=light,night=light}},
        FULL_MOON_COLOUR=light,CAVE_COLOUR=light}
    local day = "images/colour_cubes/day05_cc.tex"
    local cc = color and {day=day,dusk=day,night=day,full_moon=day} or nil
    local layer = dust and h and h.storm_overlays
    local hidden, closed = {},false
    local function hide(widget)
        if widget and widget.shown then
            hidden[#hidden+1] = widget
            widget:Hide()
        end
    end
    local function restore()
        if closed then return end
        closed = true
        p:RemoveEventCallback("onremove",restore)
        for _,widget in G.ipairs(hidden) do
            if widget.inst:IsValid() and not widget.shown then
                G.pcall(widget.Show,widget)
            end
        end
        v:PopForcedNightVision(source)
    end
    p:ListenForEvent("onremove",restore)
    local ok,err = G.pcall(function()
        v:PushForcedNightVision(source,-1000,cc,false,ambient,false)
        if layer then
            hide(layer)
            -- Leave the controller running so fades and sound still update.
            for _,name in G.ipairs({"sandover","moonstormover","miasmaover"}) do
                local control=h[name]
                if control then
                    hide(control.bg)
                    hide(control.letterbox)
                end
            end
        end
    end)
    if not ok then restore() return nil,err end
    return restore
end
