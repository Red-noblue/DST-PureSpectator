-- Usage: lua5.1 tests/upgrade-policy.lua path/to/previous/server/policy.lua
local previous=assert(arg[1],"provide a trusted previous policy file")
local host,guest,manager,temp={userid="host"},{userid="guest"},{userid="mgr"},{userid="tmp"}
TheNet={GetClientTableForUser=function(_,id) return {admin=id==host.userid} end}
local function open(path,data)
    local world={ismastersim=true}
    local env=setmetatable({
        GLOBAL=_G,
        GetModConfigData=function() return nil end,
        AddPrefabPostInit=function(name,fn) assert(name=="world") fn(world) end,
    },{__index=_G})
    setfenv(assert(loadfile(path)),env)()
    world:OnLoad(data)
    return env.PSSPolicy,function()
        local snapshot={}
        world:OnSave(snapshot)
        return snapshot
    end
end
local old,save=open(previous,{})
assert(old.change(host,guest,"long"))
assert(old.change(host,temp,"temp"))
assert(old.change(host,manager,"promote"))
local options={access="grant",roam=true,ocean=false,jump=false,speed=6,limit=2,notify=true}
-- Older releases have no target status field. Exercise an explicit override when supported.
if old.rules.vitals~=nil then options.vitals="health" end
assert(old.configure(host,old.version(),old.pack(options)))
local snapshot=save()
local function verify(policy)
    assert(policy.grant(guest)=="long" and policy.rank(manager)==1)
    assert(policy.grant(temp)=="none" and not policy.can(temp))
    for key,value in pairs(options) do assert(policy.rules[key]==value,key) end
end
local rc,saveRC=open("server/policy.lua",snapshot)
verify(rc)
assert(rc.rules.vitals==(options.vitals or "off"))
local roundtrip=saveRC()
assert(rc.change(host,guest,"revoke"))
assert(rc.restoreDefaults(host,rc.version()))
verify(open(previous,snapshot))
verify(open(previous,roundtrip))
print("PASS previous release saved settings, roles and grants across upgrade and rollback")
