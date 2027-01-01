-- Per-world settings. Only explicit overrides are written into the save.
local G = GLOBAL
local access = GetModConfigData("admins")
local speed = GetModConfigData("speed")
local defaults = {
    access = access == false and "all" or access == true and "admin" or "grant",
    speed = (speed == 6 or speed == 15) and speed or 10,
    roam = true, ocean = true, jump = true, limit = 0, notify = false, vitals = "off",
}
local choices = {
    access={"grant","all","admin"}, speed={6,10,15}, limit={0,1,2,3,4,5,6,8,10,12,16,32},
    roam={true,false}, ocean={true,false}, jump={true,false}, notify={false,true}, vitals={"off","health","full"},
}
local function valid(k,v)
    for _,option in G.ipairs(choices[k] or {}) do
        if v == option then return true end
    end
    return false
end
for _,key in G.ipairs({"roam","ocean","jump","limit","notify","vitals"}) do
    local value=GetModConfigData(key)
    if valid(key,value) then defaults[key]=value end
end
local rules, permanent, managers, temporary = {}, {}, {}, {}
local revision = 0
local function copyGrants(t)
    local result={}
    if G.type(t)=="table" then
        for id,v in G.pairs(t) do
            if G.type(id)=="string" and id~="" and v==true then result[id]=true end
        end
    end
    return result
end
local function load(data)
    if G.type(data)~="table" then data={} end
    permanent, managers, temporary = copyGrants(data.permanent), copyGrants(data.managers), {}
    for k,v in G.pairs(defaults) do
        rules[k] = v
        if G.type(data.rules)=="table" and valid(k,data.rules[k]) then rules[k] = data.rules[k] end
    end
    revision = 0
end
load({})
AddPrefabPostInit("world", function(world)
    if not world.ismastersim then return end
    load({})
    local save, restore = world.OnSave, world.OnLoad
    world.OnSave = function(w,data,...)
        local overrides = {}
        for k,v in G.pairs(rules) do
            if v ~= defaults[k] then overrides[k] = v end
        end
        data.purespectator06 = {rules=overrides,permanent=copyGrants(permanent),managers=copyGrants(managers)}
        if save then return save(w,data,...) end
    end
    world.OnLoad = function(w,data,...)
        load(data and data.purespectator06 or {})
        if restore then return restore(w,data,...) end
    end
end)

local function rank(p)
    local user = G.TheNet and G.TheNet:GetClientTableForUser(p.userid)
    if user and user.admin then return 2 end
    return managers[p.userid] and 1 or 0
end
local function grant(p)
    if permanent[p.userid] then return "long" end
    if temporary[p] == p.userid then return "temp" end
    return "none"
end
local function allowedForRole(p,level)
    return rules.access=="all" or level>0 or (rules.access=="grant" and grant(p)~="none")
end
local function can(p)
    return rules.access=="all" or allowedForRole(p,rank(p))
end
-- Reuse the result only inside this read. Actions always check current access.
local function panelAccess(p)
    local level=rank(p)
    return level,allowedForRole(p,level)
end
local function change(actor,p,op)
    local a,b = rank(actor),rank(p)
    if a<=b or actor.userid==p.userid then return false end
    if op=="promote" or op=="demote" then
        if a~=2 or (op=="promote")~=(b==0) then return false end
        managers[p.userid] = op=="promote" or nil
    elseif rules.access=="grant" and b==0 then
        if op~="temp" and op~="long" and op~="revoke" then return false end
        permanent[p.userid] = op=="long" or nil
        temporary[p] = op=="temp" and p.userid or nil
    else
        return false
    end
    revision = revision+1
    return true
end
-- One bounded ASCII token per settings form, independent of RPC vararg limits.
local fields={"access","roam","ocean","jump","speed","limit","notify","vitals"}
local function pack(draft)
    local chars={}
    for i,key in G.ipairs(fields) do
        for j,v in G.ipairs(choices[key]) do
            if draft[key]==v then chars[i]=G.string.char(64+j) break end
        end
        if not chars[i] then return "" end
    end
    return G.table.concat(chars)
end
local function applyRules(values)
    local changed=false
    for k,v in G.pairs(values) do
        if rules[k]~=v then rules[k],changed=v,true end
    end
    if changed then revision=revision+1 end
    return true
end
local function configure(actor,version,token)
    if rank(actor)~=2 or version~=revision or G.type(token)~="string" or #token~=#fields then return false end
    local draft={}
    for i,key in G.ipairs(fields) do
        local v=choices[key][G.string.byte(token,i)-64]
        if v==nil then return false end
        draft[key]=v
    end
    return applyRules(draft)
end
local function restoreDefaults(actor,version)
    if rank(actor)~=2 or version~=revision then return false end
    return applyRules(defaults)
end
-- Session clocks advance locally. Everything else displayed in a row, and
-- the revision guarding settings edits, must match before skipping a redraw.
local function samePanel(old,data)
    local changed=not old or old.version~=data.version or old.rank~=data.rank
        or old.cave~=data.cave or old.active~=data.active or old.can~=data.can or #old.rows~=#data.rows
    if changed then return false end
    for i,r in G.ipairs(data.rows) do
        local o=old and old.rows[i]
        if not o or o.id~=r.id or o.available~=r.available or o.serial~=r.serial
            or o.target~=r.target or o.free~=r.free or o.rank~=r.rank or o.grant~=r.grant then return false end
    end
    return true
end

-- The two client/server sight flags share one bounded integer on the wire.
local function packSight(night,goggles)
    return (night and 1 or 0)+(goggles and 2 or 0)
end
local function unpackSight(bits)
    if G.type(bits)~="number" or bits%1~=0 or bits<0 or bits>3 then return end
    return bits%2==1,bits>=2
end
PSSPolicy = {packSight=packSight,unpackSight=unpackSight,panelAccess=panelAccess,samePanel=samePanel,restoreDefaults=restoreDefaults,fields=fields,pack=pack,rank=rank, can=can, grant=grant, change=change, configure=configure,
    rules=rules, defaults=defaults, choices=choices, version=function() return revision end,
    forget=function(p) temporary[p]=nil end}
