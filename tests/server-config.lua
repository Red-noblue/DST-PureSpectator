-- Lua 5.1. Each instance models a separate shard and configuration.
local host,manager,guest,temp={userid="host"},{userid="mgr"},{userid="guest"},{userid="temp"}
local function shard(options,data)
    local world={ismastersim=true}
    local env=setmetatable({
        GLOBAL=_G,
        GetModConfigData=function(k) return options[k] end,
        AddPrefabPostInit=function(_,fn) fn(world) end,
    },{__index=_G})
    setfenv(assert(loadfile("server/policy.lua")),env)()
    world:OnLoad(data)
    return env.PSSPolicy,world
end
TheNet={GetClientTableForUser=function(_,id) return {admin=id=="host"} end}
local info={}
setfenv(assert(loadfile("server/modinfo.lua")),info)()
local built=shard({})
assert(#info.configuration_options==#built.fields)
local seen={}
for _,entry in ipairs(info.configuration_options) do
    local key=entry.name=="admins" and "access" or entry.name
    assert(not seen[key] and entry.default==built.defaults[key])
    seen[key]=true
    local options={}
    for _,option in ipairs(entry.options) do
        local cfg=shard({[entry.name]=option.data})
        local expected=option.data
        if key=="access" then expected=expected==false and "all" or expected==true and "admin" or "grant" end
        assert(cfg.rules[key]==expected and not options[expected])
        options[expected]=true
    end
    for _,v in ipairs(built.choices[key]) do assert(options[v]) end
end
print("PASS all host options, legacy booleans and defaults match panel")
local old={purespectator06={rules={roam=false,limit=8,speed=99},managers={mgr=true},permanent={guest=true}}}
local surface,w=shard({speed=15,notify=true,ocean=false,jump=false},old)
local cave=shard({admins=false})
assert(surface.rules.speed==15 and surface.rules.limit==8 and not surface.rules.roam and not surface.rules.ocean)
assert(surface.rank(manager)==1 and surface.grant(guest)=="long")
assert(surface.change(host,temp,"temp"))
local save={}
w:OnSave(save)
assert(save.purespectator06.rules.roam==false and save.purespectator06.rules.notify==nil)
local changed=shard({speed=6,notify=false},save)
assert(changed.rules.speed==6 and not changed.rules.notify and not changed.rules.roam and changed.rules.jump)
assert(changed.grant(temp)=="none")
local version=surface.version()
assert(not surface.restoreDefaults(manager,version) and not surface.restoreDefaults(host,version-1))
assert(surface.restoreDefaults(host,version))
assert(surface.rules.roam and surface.rules.notify and not surface.rules.jump)
assert(not surface.configure(host,version,surface.pack(cave.rules)))
assert(surface.grant(temp)=="temp" and surface.grant(guest)=="long" and surface.rank(manager)==1)
local reset={}
w:OnSave(reset)
assert(not next(reset.purespectator06.rules))
assert(surface.change(host,manager,"demote"))
w:OnLoad(save)
assert(surface.rank(manager)==1 and not surface.rules.roam and surface.grant(temp)=="none")
assert(cave.rules.access=="all" and cave.rules.roam and cave.rank(manager)==0)
print("PASS old save, inherited config, rollback, shard isolation and guarded reset")

for _,bad in ipairs({true,42,"broken"}) do
    local damaged=shard({jump=false},{purespectator06=bad})
    assert(not damaged.rules.jump and not damaged.can(guest))
end
local mixed,world=shard({notify=true},{purespectator06={
    rules={roam=false,speed="15"},permanent={guest="false",temp=true,[""]=true},
    managers={mgr=1,guest={},host=true,[12]=true},
}})
assert(not mixed.rules.roam and mixed.rules.speed==10 and mixed.rules.notify)
assert(not mixed.can(guest) and mixed.rank(manager)==0 and mixed.grant(temp)=="long")
local clean={}
world:OnSave(clean)
local stored=clean.purespectator06
assert(stored.managers.host and not stored.managers[12] and not stored.permanent[""])
assert(not stored.permanent.guest and stored.permanent.temp and not stored.managers.mgr)
print("PASS malformed shard records fail closed without losing valid grants or false settings")

-- Snapshots must not alias either the live grants or the original loaded data.
local source={purespectator06={managers={mgr=true},permanent={guest=true}}}
local live,instance=shard({},source)
source.purespectator06.managers.mgr=nil
source.purespectator06.permanent.guest=nil
assert(live.rank(manager)==1 and live.grant(guest)=="long")
local before={}
instance:OnSave(before)
assert(live.change(host,manager,"demote"))
assert(live.change(host,guest,"revoke"))
local after={}
instance:OnSave(after)
instance:OnLoad(before)
assert(live.rank(manager)==1 and live.grant(guest)=="long")
instance:OnLoad(after)
assert(live.rank(manager)==0 and live.grant(guest)=="none")
print("PASS saved access snapshots stay independent across grant changes and rollback")
