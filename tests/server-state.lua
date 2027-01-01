GLOBAL=_G
local actions={}
COMMAND_PERMISSION={ADMIN=3}
function AddUserCommand(k,v) actions[k]=v end
function AddClientModRPCHandler() end
local request,init,state,panel,worldInit
local config={admins=false}
function GetModConfigData(k) return config[k] end
local sight
local rawMove,now=nil,1
function AddModRPCHandler(_,k,fn) if k=="sight" then sight=fn elseif k=="move" then rawMove=fn elseif k=="panel" then panel=fn else request=fn end end
function AddPlayerPostInit(fn) init=fn end
function GetClientModRPC() return 1 end
local stamp
local revisions={}
function SendModRPCToClient(_,who,id,_,_,_,token)
    state=id stamp=token
    if token then revisions[who]=token end
end
local function move(p,x,z,percent) rawMove(p,x,z,percent,revisions[p.userid]) end
function modimport(file) if file=="policy.lua" then worldInit=nil dofile("server/"..file) end end
function AddPrefabPostInit(name,fn)
    assert(name=="world")
    local previous=worldInit
    worldInit=function(w) if previous then previous(w) end fn(w) end
end
function GetTime() return now end
function IsEntityDeadOrGhost(p) return p.dead end
local function yes() return true end
local function no() return false end
local function noop() end
TheWorld={ismastersim=true,Map={IsPassableAtPoint=yes,IsOceanAtPoint=no,GetPlatformAtPoint=no,IsInMapBounds=yes,GetVirtualRoomSetNameAtPoint=no,IsPointInCharlieBossArena=no,IsPointInWagPunkArenaAndBarrierIsUp=no,IsPointInAnyVault=no}}
TheSim={FindEntities=function() return {} end}
local registerHoles
function AddComponentPostInit(name,fn) assert(name=="sinkholespawner") registerHoles=fn end
dofile("server/modmain.lua")
local function player(id,x)
    local p={userid=id,x=x,IsValid=yes,GetCurrentPlatform=no,sg={HasStateTag=no},
        entity={IsVisible=yes,GetParent=no},ClearBufferedAction=noop,
        HasTag=function(s,k) return s[k] end,AddTag=function(s,k) s[k]=true end,
        RemoveTag=function(s,k) s[k]=nil end,events={},ListenForEvent=function(s,k,f) s.events[k]=f end,
        OnDespawn=noop,Hide=noop,Show=noop,GetSaveRecord=function(s,hook)
            local record={x=s.x,puid=1,data={fullmoontriggered=s.fullmoontriggered}}
            if type(hook)=="function" then hook() end
            return record,"refs"
        end}
    p.Transform={GetWorldPosition=function() return p.x,0,0 end}
    p.Physics={Teleport=function(_,v) p.x=v p.warps=(p.warps or 0)+1 end,Stop=noop,SetActive=noop}
    p.components={health={IsInvincible=function(s) return s.invincible end,SetInvincible=function(s,v) s.invincible=v end},
        playercontroller={IsEnabled=yes,Enable=noop},inventory={GetActiveItem=noop},
        locomotor={Stop=noop},hunger={IsPaused=yes,Resume=error,Pause=error}}
    function p:DoPeriodicTask(_,f) self.update=f return {Cancel=function() p.update=nil end} end
    init(p)
    return p
end
if ...=="vision" then return player,request,sight,function(dt) now=now+dt end end
if ...=="benchmark" then
    return player,request,panel,function(dt) now=now+dt end,rawMove
end
local a,b,c=player("a",0),player("b",500),player("c",100)
AllPlayers={c,a,b}
a.notarget=true
a.components.health.invincible=true
request(a,42) assert(not a.update)
request(a,0) assert(a.x==500 and state=="b")
local warps=a.warps
for i=1,10 do a:update() end
assert(a.warps==warps)
b.x=450 a:update() assert(a.x==450)
move(a,0/0,0) move(a,999,0) assert(a.x==450)
move(a,1,1) assert(a.x>450 and a.x<450.5)
local pos=a.x
move(a,1,0) assert(a.x==pos)
b.x=490 a:update() assert(a.x==pos)
now=2 TheWorld.Map.IsOceanAtPoint=yes move(a,1,0) assert(a.x>pos)
TheWorld.Map.IsOceanAtPoint=no
request(a,2) assert(a.x==490)
b.x=450 a:update() assert(a.x==450)
now=3 move(a,-1,0)
a._pss_next=nil request(a,1) assert(a.x==100)
local save,refs=a:GetSaveRecord()
assert(save.x==0 and not save.puid and refs=="refs")
c.dead=true a:update()
assert(a.update and state=="@")
request(a,"exit")
assert(not a.update and a.x==0 and a.notarget and a.components.health.invincible and state=="")
a._pss_next=nil request(a,0) assert(a.x==450)
a:OnDespawn() assert(a.x==0 and not a.update)
a._pss_departed=nil -- reuse the fixture as a fresh player for the next test
print("PASS follow, switch, save, target death, despawn, prior states")
local m=TheWorld.Map
m.GetVirtualRoomSetNameAtPoint=function(_,x) return x>400 and "atrium" or nil end
a._pss_next=nil request(a,0) assert(not a.update)
m.GetVirtualRoomSetNameAtPoint=no
local boat={Transform=b.Transform,components={walkableplatform={platform_radius=4}}}
m.GetPlatformAtPoint=function(_,x) if math.abs(x-b.x)<=4 then return boat end end
a._pss_next=nil request(a,0)
assert(a.x==456 and state=="b" and a.ignorewalkableplatforms)
b.x=460 a:update() assert(a.x==466)
m.IsPointInCharlieBossArena=function(_,x) return x>400 end
a:update() assert(a.x==0 and not a.update and not a.ignorewalkableplatforms)
m.IsPointInCharlieBossArena=no
a._pss_next=nil request(a,0)
a.components.health.invincible=false
a:update() assert(a.x==0 and not a.update)
print("PASS moving platform offset, virtual rooms, arena exit, invincibility loss")
m.GetPlatformAtPoint=no
local map=true
a.player_classified={MapExplorer={EnableUpdate=function(_,v) map=v end}}
local ac=a.components
local function signal() return 42 end
ac.sanityaura={GetAura=signal,GetBaseAura=signal}
ac.globalposition=setmetatable({},{__index={OnUpdate=signal}})
ac.maprevealer={RevealMapToPlayer=signal}
local function toggle() now=now+1 request(a,0) end
local hostile={components={combat={target=a}},DropTarget=error}
TheSim.FindEntities=function() return {hostile} end
toggle() assert(not a.update and hostile.components.combat.target==a and map)
TheSim.FindEntities=function() return {} end
ac.petleash={GetNumPets=function() return 1 end}
toggle() assert(not a.update)
ac.petleash=nil
a.Light={IsEnabled=yes}
toggle() assert(not a.update)
a.Light=nil
toggle() assert(a.update and not map and ac.sanityaura:GetAura()==0)
assert(not ac.globalposition:OnUpdate() and not ac.maprevealer:RevealMapToPlayer())
local replacement=function() return 18 end
ac.maprevealer.RevealMapToPlayer=replacement
TheWorld.components={hounded={GetWarning=yes,GetAttacking=no}}
now=now+1 a:update()
assert(not a.update and a.x==0 and map and ac.sanityaura:GetAura()==42)
assert(rawget(ac.globalposition,"OnUpdate")==nil and ac.globalposition:OnUpdate()==42)
assert(ac.maprevealer.RevealMapToPlayer==replacement)
toggle() assert(not a.update)
TheWorld.components=nil
toggle() assert(a.update)
ac.leader={GetNumFollowers=function() return 0 end,numitemfollowers=1}
now=now+1 a:update() assert(not a.update and map)
ac.leader=nil
m.IsPointInAnyVault=yes toggle() assert(not a.update)
m.IsPointInAnyVault=no
m.IsPointInWagPunkArenaAndBarrierIsUp=yes toggle() assert(not a.update)
print("PASS light, pets, aggro, map, aura, GPS, hounds, restricted areas and restoration")

-- Reload the module for each host setting. Verify actual RPC gating and speed.
m.IsPointInWagPunkArenaAndBarrierIsUp=no
local admin=false
TheNet={GetClientTableForUser=function() return {admin=admin} end}
for _,v in ipairs({6,10,15,999}) do
    config={admins=true,speed=v}
    dofile("server/modmain.lua")
    local me=player("local",0)
    AllPlayers={me,player("target",20)}
    admin=false
    now=now+1 request(me,0) assert(not me.update)
    admin=true
    now=now+1 request(me,0) assert(me.update)
    move(me,1,0)
    assert(math.abs(me.x-20-.066*(v==999 and 10 or v))<.001)
    request(me,0) assert(me.x==0)
end
print("PASS admin gate, speed presets and invalid speed fallback")
config={admins="grant"}
dofile("server/modmain.lua")
local host,guest=player("host",20),player("guest",0)
AllPlayers={host,guest}
TheNet.GetClientTableForUser=function(_,id) return {admin=id=="host"} end
function UserToPlayer(id) if id==guest.userid then return guest end end
local function ask() now=now+1 request(guest,0) end
local who={user="guest"}
assert(actions.oballow.usermenu and actions.oballow.permission==3 and actions.oballow.hasaccessfn())
actions.oballow.serverfn(who,guest)
ask() assert(not guest.update)
actions.oballow.serverfn(who,host)
ask() assert(guest.update and guest.x==20)
actions.obdeny.serverfn(who,guest) assert(guest.update)
actions.obdeny.serverfn(who,host) assert(not guest.update and guest.x==0)
ask() assert(not guest.update)
actions.oballow.serverfn(who,host)
guest:OnDespawn()
guest._pss_departed=nil -- expiry must be checked independently of departure
ask() assert(not guest.update)
print("PASS player menu, server permissions, revoke and session expiry")
-- Whole-world settings, session identities and role transitions.
local migration
local world={ismastersim=true,
    ListenForEvent=function(_,event,fn) assert(event=="ms_playerdespawnandmigrate") migration=fn end}
worldInit(world)
TheWorld.HasTag=no
local snapshot
json={encode=function(data) snapshot=data return "ok" end}
local function edit(actor,...)
    now=now+1
    panel(actor,...)
end
local function act(actor,...)
    now=now+1
    request(actor,...)
end
local function version() return PSSPolicy.version() end
local function save(actor,v,access,roam,limit,speed)
    local token=PSSPolicy.pack({access=access,roam=roam,ocean=true,jump=true,speed=speed or 10,limit=limit,notify=false,vitals="off"})
    edit(actor,"save",token,v)
end
local other=player("other",90)
AllPlayers={host,guest,other}
edit(guest,"read")
assert(not snapshot.can and snapshot.rank==0 and snapshot.rows[1].rank==nil)
edit(guest,"promote","other",version())
assert(PSSPolicy.rank(other)==0)
edit(host,"promote","guest",version())
assert(PSSPolicy.rank(guest)==1)
edit(guest,"promote","other",version())
assert(PSSPolicy.rank(other)==0)
edit(guest,"long","other",version())
assert(PSSPolicy.grant(other)=="long")
act(other,"watch","host")
assert(other.update and other.x==20)
edit(guest,"read")
local serial
for _,row in ipairs(snapshot.rows) do if row.id=="other" then serial=row.serial end end
assert(serial)
edit(guest,"stop","other",serial)
assert(not other.update and other.x==90 and PSSPolicy.can(other))
act(other,"free")
edit(guest,"stop","other",serial)
assert(other.update and other.x==90)
act(other,"jump","host")
assert(other.x==20)
host.x=45 other:update() assert(other.x==20)
act(other,2) assert(other.x==45)
act(other,"free")
host.dead=true now=now+1 other:update()
assert(other.update and other.x==45)
host.dead=false
edit(guest,"revoke","other",version())
assert(not other.update and other.x==90)
local old=version()
edit(host,"save","ZZZZZZZ",old)
assert(version()==old)
save(guest,old,"all",true,1)
save(host,old,"all",true,1,99)
assert(version()==old)
save(host,old,"all",true,1)
save(host,old,"admin",false,0)
assert(PSSPolicy.rules.access=="all")
act(other,"free")
act(guest,"free")
assert(other.update and not guest.update)
save(host,version(),"all",false,0)
assert(not other.update)
act(other,"free") assert(not other.update)
act(other,"watch","other") assert(not other.update)
act(other,"watch","bad") assert(not other.update)
act(other,"watch","host") assert(other.update)
move(other,1,0) assert(other.x==host.x)
save(host,version(),"grant",true,0)
assert(not other.update)
edit(guest,"long","other",version())
local data={}
world:OnSave(data)
local savedManagers={}
for id,v in pairs(data.purespectator06.managers) do savedManagers[id]=v end
data.purespectator06.managers=savedManagers
edit(host,"demote","guest",version())
assert(PSSPolicy.rank(guest)==0)
assert(not PSSPolicy.can(guest))
world:OnLoad(data)
assert(PSSPolicy.rank(guest)==1 and PSSPolicy.grant(other)=="long")
AllPlayers={other}
act(other,"free") other:update() assert(other.update)
act(other,"exit") assert(not other.update and other.x==90)
print("PASS 0.6 roles, snapshots, settings, limits, stale writes, session identity, solo free mode, jumps")

AllPlayers={other,host}
local function sink()
    act(other,"watch","host")
    assert(other.update)
    host.sg.HasStateTag=function(_,tag) return tag=="drowning" end
    host.entity.IsVisible=no
    other:update()
    assert(other.update,"sink_fast must not end an existing follow")
end
local function surface()
    host.entity.IsVisible=yes
    host.sg.HasStateTag=no
end
sink()
now=now+4 host.x=85 other:update()
assert(other.update)
surface() other:update()
assert(other.x==85)
host.entity.IsVisible=no other:update()
assert(not other.update and other.x==90)
host.sg.HasStateTag=yes
act(other,"watch","host") assert(not other.update)
surface()
sink() now=now+7 other:update()
assert(not other.update and other.x==90)
surface()
sink() host.dead=true other:update()
assert(other.update) act(other,"exit")
host.dead=false surface()
sink() m.IsPointInCharlieBossArena=yes other:update()
assert(not other.update)
m.IsPointInCharlieBossArena=no surface()
print("PASS drowning transition, resurfacing, invisibility, timeout, death and arena restrictions")

for _,name in ipairs({"jumpin","forcetele"}) do
    act(other,"watch","host")
    local origin=other.x
    host.sg.currentstate={name=name}
    host.sg.statemem={isteleporting=true,teleport_task={}}
    host.entity.IsVisible=no
    host.x=host.x+120
    other:update()
    assert(other.update and other.x==origin,"lost follow during "..name)
    now=now+4
    surface() other:update()
    assert(other.x==host.x)
    host.sg.statemem={}
    host.entity.IsVisible=no other:update()
    assert(not other.update and other.x==90)
    surface()
end
host.sg.currentstate=nil
print("PASS wormhole and staff transitions, unrelated hiding")

-- 0.7: local world filters, warning lock and boss standoff.
local area={CurrentlyInTag=function(_,k) return k=="forest" end}
other.components.areaaware=area
local original=area.CurrentlyInTag
local holes={targets={{client={userid=other.userid}}}}
local removeHoles
holes.inst={components={sinkholespawner=holes},ListenForEvent=function(_,event,fn)
    assert(event=="onremove") removeHoles=fn
end}
registerHoles(holes)
act(other,"free") assert(not other.update)
holes.targets={}
act(other,"watch","host")
assert(other.update and area:CurrentlyInTag("nohasslers") and area:CurrentlyInTag("forest"))
local locked=other.x
holes.targets={{player=other}}
host.x=host.x+60
other:update()
move(other,1,0)
act(other,"jump","host")
assert(other.x==locked)
holes.targets={}
act(other,2) assert(other.x==host.x)
act(other,"exit") assert(area.CurrentlyInTag==original and other.x==90)
local boss={components={},Transform={}}
local bx=host.x
function boss.Transform:GetWorldPosition() return bx,0,0 end
TheSim.FindEntities=function(_,x,y,z,r,tags)
    return tags and tags[1]=="epic" and {boss} or {}
end
local zpos=0
other.Physics.Teleport=function(_,x,_,z) other.x=x zpos=z end
other.Transform.GetWorldPosition=function() return other.x,0,zpos end
for name,r in pairs({alterguardian_phase3=22,alterguardian_phase4_lunarrift=26,
    klaus=11,stalker=14,stalker_atrium=14,stalker_forest=14}) do
    boss.prefab=name
    act(other,"watch","host")
    assert(other.update and (other.x-bx)^2+zpos^2>=r*r and state=="host",name)
    act(other,"exit") assert(other.x==90 and zpos==0)
end
boss.prefab="alterguardian_phase2"
act(other,"watch","host") assert(other.x==bx)
boss.prefab="alterguardian_phase3"
other:update() assert((other.x-bx)^2+zpos^2>400)
m.IsPointInCharlieBossArena=function(_,x,_,z) return x~=bx or z~=0 end
other:update() assert(not other.update and other.x==90)
m.IsPointInCharlieBossArena=no
bx=90
act(other,"free") assert(not other.update)
bx=112.1
act(other,"free") assert(other.update)
move(other,1,0) assert(other.x==90)
bx=100 other:update() assert(not other.update)

holes.targets={{player=other}}
removeHoles()
bx=host.x
act(other,"free") assert(other.update)
act(other,"exit")
local later=function() return "other mod" end
act(other,"free")
area.CurrentlyInTag=later
act(other,"exit")
assert(area.CurrentlyInTag==later)
print("PASS seasonal filter, sinkhole lock/removal, six boss paths, phase change, blocked ring, roam")

-- A custom summon range must still fit inside the sync budget.
TUNING={ALTERGUARDIAN_PHASE3_SUMMONRSQ=24*24}
boss.prefab="alterguardian_phase3"
bx=host.x
act(other,"watch","host")
assert(other.update and (other.x-bx)^2+zpos^2>=26^2)
-- Simulate an already safe position on the opposite side of the ring.
other.x,zpos=bx-27,0
local keepX,keepZ=other.x,zpos
other:update()
assert(other.x==keepX and zpos==keepZ)
other.x=bx-35
TUNING.ALTERGUARDIAN_PHASE3_SUMMONRSQ=32*32
other:update()
assert(not other.update and other.x==90)
TUNING=nil
print("PASS tuned summon radius, stable origin and over-limit exit")

TheSim.FindEntities=function() return {} end
local timers,paused={},false
local hounds={GetWarning=no,GetAttacking=no}
TheWorld.components={hounded=hounds,worldsettingstimer={
    GetTimeLeft=function(_,key) return timers[key] end,
    IsPaused=function() return paused end,
}}
for _,key in ipairs({"deerclops_timetoattack","bearger_timetospawn"}) do
    timers[key]=60
    act(other,"watch","host") assert(not other.update)
    timers[key]=0
    act(other,"free") assert(not other.update)
    paused=true
    act(other,"free") assert(other.update)
    act(other,"exit")
    paused=false
    timers[key]=61
    act(other,"watch","host") assert(other.update)
    timers[key]=10
    other:update() assert(other.update)
    act(other,"exit")
    timers[key]=nil
end
act(other,"watch","host")
assert(other.x==host.x)
hounds.GetWarning=yes
other:update() assert(not other.update and other.x==90)
hounds.GetWarning=no
act(other,"free")
other.events.houndwarning(other)
assert(not other.update and other.x==90)
act(other,"free") assert(not other.update)
now=now+8
other.events.houndwarning(other)
now=now+7
act(other,"free") assert(not other.update)
now=now+2
act(other,"watch","host")
hounds.GetAttacking=yes
move(other,1,0) assert(not other.update and other.x==90)
hounds.GetAttacking=no
act(other,"watch","host")
local prior=other.x
host.x=prior+8
m.IsPointInCharlieBossArena=function(_,x) return x==prior end
other:update() assert(not other.update and other.x==90)
m.IsPointInCharlieBossArena=function(_,x) return x==host.x end
act(other,"free")
act(other,"jump","host") assert(other.update and other.x==90)
act(other,"exit")
m.IsPointInCharlieBossArena=no
for _,action in ipairs({"jump","move"}) do
    act(other,"watch","host")
    local here=other.x
    host.x=here+8
    m.IsPointInCharlieBossArena=function(_,x) return x==here end
    if action=="move" then move(other,1,0) else act(other,"jump","host") end
    assert(not other.update and other.x==90)
    m.IsPointInCharlieBossArena=no
end
print("PASS seasonal timer boundaries, hound warning and attack, Charlie arena transitions")

act(other,"watch","host")
m.IsOceanAtPoint=function(_,x) return x==90 end
local record=other:GetSaveRecord()
assert(record.x==92 and not record.puid and other.x==host.x)
act(other,"exit")
assert(other.x==92 and not other.update)
m.IsOceanAtPoint=no
other.x=90
act(other,"watch","host")
local previous=stamp
act(other,"exit")
act(other,"watch","host")
local current=assert(stamp)
assert(current~=previous)
act(other,"missing","host",previous) assert(other.update)
act(other,"missing","guest",current) assert(other.update)
act(other,"free")
act(other,"watch","host")
local rebound=assert(stamp)
act(other,"missing","host",current) assert(other.update)
act(other,"missing","host") assert(other.update)
act(other,"missing","host",rebound) assert(not other.update and other.x==90)
print("PASS old timeouts cannot close a new session or newer view of the same player")
act(other,"watch","host")
host.IsValid=no
other:update()
assert(other.update and other.x==host.x)
host.IsValid=yes host.x=host.x+20 other:update()
assert(other.x~=host.x)
act(other,"exit")
act(other,"watch","host")
host.dead=true
m.GetPlatformAtPoint=function(_,x) return x==host.x end
other:update()
assert(not other.update and other.x==90)
host.dead=false m.GetPlatformAtPoint=no
act(other,"watch","host")
host:OnDespawn({worldid="secondary"})
other:update()
assert(other.update)
other:OnDespawn() other:OnDespawn()
assert(not other.update and other.x==90 and not other.pss_watching)
print("PASS fallback landing, snapshot, stale timeout, lost target, unsafe platform, migration and repeated cleanup")

other._pss_departed=nil
AllPlayers={other,host}
host._pss_departed=nil
act(other,"free")
local calls=0
TheWorld.components.playerspawner={GetAnySpawnPoint=function() calls=calls+1 return 500,0,0 end}
m.IsPassableAtPoint=function(_,x) return x==500 end
assert(other:GetSaveRecord().x==500 and other:GetSaveRecord().x==500)
act(other,"exit")
assert(other.x==500 and calls==1)
m.IsPassableAtPoint=yes
act(other,"free")
assert(other.update)
local token=PSSPolicy.pack({access="admin",roam=true,ocean=true,jump=true,speed=10,limit=0,notify=false,vitals="off"})
panel(host,"save",token,version())
assert(not other.update and other.x==500)
print("PASS cached emergency spawn and immediate rule revocation before next scan")

local viewer,destination=player("viewer",10),player("destination",77)
AllPlayers={viewer,destination}
PSSPolicy.rules.access="all"
PSSPolicy.rules.roam=true
local reason
function SendModRPCToClient(_,_,_,message) reason=message end
local function leaveDuringFade(real)
    act(viewer,"watch",destination.userid)
    assert(viewer.update)
    migration(world,{player=destination,worldid="secondary"})
    viewer:update()
    assert(viewer.update and viewer.x==destination.x)
    if not real then now=now+2 end
    destination._despawning=true
    viewer:update()
    assert(reason:find(real and "目标正在切换分片" or "目标已离开当前分片",1,true))
    destination._despawning=nil
    act(viewer,"exit")
    assert(viewer.x==10)
end
leaveDuringFade(true)
leaveDuringFade(false)
print("PASS distinguish a migrating target during the native fade from a later disconnect")

-- Rejoining with the same userid must not silently reattach the old view.
for _,roam in ipairs({true,false}) do
    local p,t=player("observer",10),player("departing",77)
    AllPlayers={p,t}
    PSSPolicy.rules.roam=roam
    act(p,"watch",t.userid)
    assert(p.update and p.x==77)
    t:OnDespawn()
    local replacement=player("departing",144)
    AllPlayers={p,replacement}
    p:update()
    assert(reason:find("目标已离开当前分片",1,true))
    if roam then
        assert(p.update and p.x==77 and p.pss_watching)
        now=now+1
        p:update()
        assert(p.x==77,"new player entity silently captured the camera")
        act(p,"exit")
    end
    assert(not p.update and p.x==10 and not p.pss_watching and not p.noplayerindicator)
end
print("PASS target disconnect and same-account rejoin with and without free view")

-- Two requests can arrive in one simulation tick even if the user interface
-- issued them at different wall times. A suppressed resume must not strand us.
do
    local p,t=player("burst",20),player("moving",80)
    AllPlayers={p,t}
    PSSPolicy.rules.roam=true
    act(p,"watch",t.userid)
    act(p,"free")
    t.x=110
    request(p,2)
    p:update()
    assert(p.update and p.x==80 and p:GetSaveRecord().x==20)
    now=now+.25
    request(p,2)
    p:update()
    assert(p.x==110)
    act(p,"free")
    request(p,2)
    request(p,"exit")
    assert(not p.update and p.x==20 and not p.pss_watching and not p.noplayerindicator)
end
print("PASS coalesced free/resume requests allow retry or immediate safe exit")

do
    local make,act,read,advance=assert(loadfile("tests/server-state.lua"))("benchmark")
    local viewer,t=make("viewer",0),make("target",100)
    AllPlayers={viewer,t}
    local token,packet
    function GetClientModRPC(_,name) return name end
    function SendModRPCToClient(method,recipient,...)
        assert(recipient=="viewer")
        if method=="state" then token=select(5,...)
        elseif method=="vitals" then packet={...} end
    end
    act(viewer,"watch","target")
    assert(token and token~="")
    local calls=0
    t.components.health.GetPercent=function() return .774 end
    t.components.hunger.GetPercent=function() calls=calls+1 return .6 end
    read(viewer,"vitals",token,1)
    assert(not packet and PSSPolicy.rules.vitals=="off")
    PSSPolicy.rules.vitals="health"
    read(viewer,"vitals","bad",1)
    assert(not packet)
    read(viewer,"vitals",token,2)
    assert(packet[1]==token and packet[2]==2 and packet[3]==77 and packet[4]==-1 and packet[5]==-1 and calls==0)
    packet=nil
    read(viewer,"vitals",token,3)
    assert(not packet)
    advance(1)
    PSSPolicy.rules.vitals="full"
    read(viewer,"vitals",token,4)
    assert(packet[4]==60 and packet[5]==-1 and calls==1)
    packet=nil
    advance(1)
    t.userid="replacement"
    read(viewer,"vitals",token,5)
    assert(not packet)
    advance(1)
    t.userid="target"
    PSSPolicy.rules.access="admin"
    read(viewer,"vitals",token,6)
    assert(not packet)
    act(viewer,"exit")
    read(viewer,"vitals",token,7)
    assert(not packet and calls==1)
    print("PASS private target stats, missing component, server throttling, identity and permission checks")
end

do
    local make,act,report,advance=assert(loadfile("tests/server-state.lua"))("vision")
    local viewer,t=make("v",0),make("t",100)
    AllPlayers={viewer,t}
    t.components.playervision={HasNightVision=no,HasGoggleVision=yes}
    local token,mask,count=nil,nil,0
    function GetClientModRPC(_,method) return method end
    function SendModRPCToClient(method,who,a,b)
        if method=="askSight" then assert(who=="t") token=a end
        if method=="sight" then assert(who=="v") mask=b count=count+1 end
    end
    act(viewer,"watch","t") viewer:update()
    assert(token and mask==2)
    report(viewer,token,3)
    report(t,token+1,3)
    report(t,token,4)
    advance(.3) viewer:update()
    assert(count==1)
    report(t,token,0)
    report(t,token,3)
    advance(.3) viewer:update()
    assert(mask==0 and count==2)
    advance(2.1) viewer:update()
    assert(mask==2 and count==3)
    print("PASS target-only visual flags, replay, expiry and server fallback")
end

do
    local make,act,_,advance,drive=assert(loadfile("tests/server-state.lua"))("benchmark")
    local version
    function SendModRPCToClient(_,_,_,_,_,_,token) if token then version=token end end
    local me=make("me",0)
    AllPlayers={me}
    local c=me.components
    local function delta() return 7 end
    for _,key in ipairs({"health","hunger","sanity","temperature","moisture"}) do
        c[key]=c[key] or {}
        c[key].DoDelta=delta
    end
    local holder=me
    local fruit={components={inventoryitem={GetGrandOwner=function() return holder end},
        perishable={CalcModifier_Internal=delta},fueled={DoDelta=delta}}}
    local pack={components={container={ForEachItem=function(_,fn) fn(fruit) end}}}
    c.inventory.ForEachItem=function(_,fn) fn(pack) fn(fruit) end
    act(me,"free")
    assert(me.update and c.temperature:DoDelta()==0 and c.health:DoDelta()==0)
    assert(fruit.components.perishable:CalcModifier_Internal()==0)
    assert(fruit.components.fueled:DoDelta()==0)
    holder=nil assert(fruit.components.fueled:DoDelta()==7)
    assert(fruit.components.perishable:CalcModifier_Internal()==7)
    holder=me
    assert(fruit.components.perishable:CalcModifier_Internal()==0)
    drive(me,1,0,101,version) drive(me,1,0,0/0,version) assert(me.x==0)
    drive(me,1,0,50,version) assert(math.abs(me.x-.33)<.001)
    advance(.2) drive(me,1,0,100,version) assert(math.abs(me.x-1.33)<.001)
    act(me,"exit")
    assert(fruit.components.perishable.CalcModifier_Internal==delta)
    for _,key in ipairs({"health","hunger","sanity","temperature","moisture"}) do assert(c[key].DoDelta==delta) end
    print("PASS scaled movement, owned item decay and stat restoration")
end

do
    local make,act=assert(loadfile("tests/server-state.lua"))("benchmark")
    local p=make("removed",0)
    AllPlayers={p}
    local function original() return 1 end
    local c={inventoryitem={GetGrandOwner=function() return p end},
        perishable={CalcModifier_Internal=original},armor={TakeDamage=original}}
    p.components.inventory.ForEachItem=function(_,fn) fn({components=c}) end
    act(p,"free")
    assert(c.perishable:CalcModifier_Internal()==0)
    local wrapped=c.armor.TakeDamage
    local function other(self) return wrapped(self)+1 end
    c.armor.TakeDamage=other
    assert(c.armor:TakeDamage()==1)
    p.events.onremove(p)
    assert(c.armor:TakeDamage()==2)
    assert(c.perishable.CalcModifier_Internal==original and c.armor.TakeDamage==other)
    print("PASS removal releases item guards without overwriting newer methods")
end

do
    local make,act=assert(loadfile("tests/server-state.lua"))("benchmark")
    local p=make("interrupt",0)
    AllPlayers={p}
    local map={enabled=true,EnableUpdate=function(self,on) self.enabled=on end}
    p.player_classified={MapExplorer=map}
    local function decay() return 1 end
    local item={components={inventoryitem={GetGrandOwner=function() return p end},perishable={CalcModifier_Internal=decay}}}
    p.components.inventory.ForEachItem=function(_,fn) p.events.houndwarning(p) fn(item) end
    act(p,"free")
    assert(not p.update and map.enabled and item.components.perishable.CalcModifier_Internal==decay)
    print("PASS interrupted inventory traversal cannot restart isolation")
end

for _,reverse in ipairs({false,true}) do
    local make,act=assert(loadfile("tests/server-state.lua"))("benchmark")
    local p,q=make("a",0),make("b",100)
    AllPlayers={p,q}
    local holder=p
    local function decay() return 1 end
    local f={CalcModifier_Internal=decay}
    local item={components={inventoryitem={GetGrandOwner=function() return holder end},perishable=f}}
    p.components.inventory.ForEachItem=function(_,fn) fn(item) end
    q.components.inventory.ForEachItem=p.components.inventory.ForEachItem
    act(p,"free") holder=q
    assert(f:CalcModifier_Internal()==1)
    act(q,"free") assert(f:CalcModifier_Internal()==0)
    act(reverse and q or p,"exit")
    assert(f:CalcModifier_Internal()==(reverse and 1 or 0))
    act(reverse and p or q,"exit")
    assert(f.CalcModifier_Internal==decay)
    print("PASS shared item guard released in either order",reverse)
end

do
    local make,act,_,advance=assert(loadfile("tests/server-state.lua"))("vision")
    local p,t,u=make("p",0),make("t",100),make("u",200)
    AllPlayers={p,t,u}
    local bad,mask,calls=true,nil,0
    function GetClientModRPC(_,method) return method end
    function SendModRPCToClient(m,who,token,bits) if m=="sight" then mask=bits end end
    t.components.playervision={HasNightVision=function() calls=calls+1 if bad then error("temporary") end return true end,HasGoggleVision=no}
    u.components.playervision={HasNightVision=no,HasGoggleVision=yes}
    act(p,"watch","t") p:update()
    bad=false advance(.4) p:update() assert(calls==1)
    advance(1) p:update() assert(mask==1)
    bad=true advance(1) p:update()
    advance(.3) act(p,"watch","u") p:update() assert(mask==2)
    print("PASS sight retries and bypasses previous target cooldown")
end

do
    local make,act,_,advance,drive=assert(loadfile("tests/server-state.lua"))("benchmark")
    local p,t,u=make("p",0),make("t",100),make("u",200)
    AllPlayers={p,t,u}
    local rev
    function SendModRPCToClient(_,_,_,_,_,_,token) if token then rev=token end end
    act(p,"watch","t") local first=assert(rev)
    advance(1) act(p,"watch","u") local second=assert(rev)
    drive(p,1,0,100,first) drive(p,1,0,100)
    assert(p.x==200 and rev==second)
    drive(p,1,0,100,second) assert(p.x>200 and rev~=second)
    local x=p.x
    advance(.1) drive(p,1,0,100,second) assert(p.x>x)
    advance(.1) drive(p,1,0,100,rev) x=p.x
    advance(.1) drive(p,1,0,100,second) assert(p.x==x)
    advance(1) act(p,"watch","t")
    local previous=rev
    advance(.1) drive(p,1,0,100,previous)
    assert(rev~=previous)
    x=p.x
    advance(1.1) drive(p,1,0,100,previous) assert(p.x==x)
    drive(p,1,0,100,rev) assert(p.x>x)
    print("PASS stale moves ignored without dropping in-flight free movement")
end

do
    local make,act,report,advance=assert(loadfile("tests/server-state.lua"))("vision")
    local p,t=make("v",0),make("t",90)
    AllPlayers={p,t}
    local mask,token,reads,sends=nil,nil,0,0
    function GetClientModRPC(_,k) return k end
    function SendModRPCToClient(k,who,a,b)
        if k=="askSight" then token=a elseif k=="sight" then mask=b sends=sends+1 end
    end
    t.entity.IsVisible=function() reads=reads+1 return true end
    t.components.playervision={HasNightVision=yes,HasGoggleVision=yes}
    act(p,"watch","t") reads=0 p:update()
    assert(reads==1 and mask==3)
    local old=token
    t.components.playervision=nil
    p:update() p:update() assert(mask==0 and sends==2)
    t.components.playervision={HasNightVision=no,HasGoggleVision=yes}
    advance(.4) p:update() assert(token~=old and mask==2)
    report(t,old,3) advance(.4) p:update() assert(mask==2)
    print("PASS single visibility read and fresh vision after replacement")
end
for _,key in ipairs({"sanity","temperature","moisture"}) do
    local make,act=assert(loadfile("tests/server-state.lua"))("benchmark")
    local p=make("v",0)
    AllPlayers={p}
    local old={DoDelta=yes}
    p.components[key]=old
    act(p,"free")
    p.components[key]={DoDelta=no}
    p:update()
    assert(not p.update and old.DoDelta==yes and p.components[key].DoDelta==no)
end
print("PASS replaced stat components end observation without overwriting replacements")

do
    local make,act,read,advance=assert(loadfile("tests/server-state.lua"))("benchmark")
    local p,t=make("v",0),make("host",90)
    AllPlayers={p,t}
    TheNet={GetClientTableForUser=function(_,id) return {admin=id=="host"} end}
    TheWorld.HasTag=no
    json={encode=function() return "" end}
    local states=0
    function GetClientModRPC(_,k) return k end
    function SendModRPCToClient(k) if k=="state" then states=states+1 end end
    act(p,"watch","host")
    local before=PSSPolicy.version()
    read(t,"save",PSSPolicy.pack(PSSPolicy.rules),before)
    advance(1) read(t,"reset","",before)
    assert(states==1 and PSSPolicy.version()==before)
    print("PASS unchanged save and reset preserve viewer session")
end

do
    local make,act,report,advance=assert(loadfile("tests/server-state.lua"))("vision")
    local p,t=make("v",0),make("t",90)
    AllPlayers={p,t}
    local token,mask,fail,attempts=nil,nil,false,0
    function GetClientModRPC(_,k) return k end
    function SendModRPCToClient(k,who,a,b)
        if k=="askSight" then
            attempts=attempts+1
            token=a
            if fail then error("query unavailable") end
        elseif k=="sight" then mask=b end
    end
    t.components.playervision={HasNightVision=no,HasGoggleVision=no}
    act(p,"watch","t") p:update()
    report(t,token,3)
    advance(.4) p:update() assert(mask==3)
    fail=true
    for i=1,4 do advance(1.1) p:update() report(t,token,3) end
    assert(mask==0 and attempts==5)
    fail=false
    advance(1.1) p:update() report(t,token,1)
    advance(.4) p:update() assert(mask==1)
    print("PASS failed sight queries expire, reject unsent tokens and recover")
end
