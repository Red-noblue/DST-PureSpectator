-- From repository root with Lua 5.1. No game files required.
local start = dofile("experiments/vision-layers.lua")
local layer = {inst={IsValid=function() return true end}}
function layer:Show() self.shown=true end
function layer:Hide() self.shown=false end
local v = {forcednightvisionstack={}}
function v:HasNightVision() return false end
function v:PushForcedNightVision(source,priority,cc,blend,ambient)
    assert(not self.key and priority<0 and ambient.CAVE_COLOUR)
    assert(cc.day==cc.night and not blend)
    self.key=source
end
function v:PopForcedNightVision(source)
    assert(self.key==source)
    self.key=nil
end
local p={components={playervision=v},HUD={storm_overlays=layer}}
function p:ListenForEvent(event,fn) assert(event=="onremove") self.cleanup=fn end
function p:RemoveEventCallback(event,fn) assert(fn==self.cleanup) self.cleanup=nil end
local G={Vector3=function(...) return {...} end,pcall=pcall,ipairs=ipairs}
for i=1,100 do
    layer.shown=i%2==0
    local undo=assert(start(G,p,true,true))
    assert(not layer.shown and v.key)
    p.cleanup()
    undo()
    assert(not v.key and not p.cleanup and layer.shown==(i%2==0))
end
v.nonightvisioncc=true
assert(not start(G,p,true,true))
print("PASS vision layer ownership and teardown")
v.nonightvisioncc=false
local hud=p.HUD
for _,name in ipairs({"sandover","moonstormover","miasmaover"}) do
    hud[name]={}
    for _,part in ipairs({"bg","letterbox"}) do
        hud[name][part]=setmetatable({shown=true},{__index=layer})
    end
end
hud.sandover.bg.shown=false
local undo=assert(start(G,p,true,true))
assert(not hud.moonstormover.bg.shown and not hud.miasmaover.letterbox.shown)
undo()
assert(hud.moonstormover.bg.shown and hud.miasmaover.letterbox.shown and not hud.sandover.bg.shown)
print("PASS sibling overlays and prior hidden state")
