GLOBAL=_G
local now=0
function GetTime() return now end
FRAMES=1/30
KEY_SHIFT,KEY_ALT,KEY_CTRL=20,21,22
KEY_SPACE,KEY_F=6,13
CONTROL_ZOOM_IN,CONTROL_ZOOM_OUT=11,12
CONTROL_MOVE_RIGHT,CONTROL_MOVE_LEFT,CONTROL_MOVE_DOWN,CONTROL_MOVE_UP=7,8,9,10
local pressed,move=0,nil
local key,control,events={},{},{}
local offset
function Vector3(x,y,z) return {x=x,y=y,z=z} end
local rpc,step,tick,focus,rotation
local function yes() return true end
local function no() return false end
TheNet={IsDedicated=no}
TheInput={IsControlPressed=function(_,k) return k==pressed end,AddKeyDownHandler=function(_,k,f) key[k]=f end, IsKeyDown=function(_,k) return k==KEY_SHIFT or k==TheInput.extra end,
    AddControlHandler=function(_,k,f) control[k]=f end}
CONTROL_ROTATE_LEFT,CONTROL_ROTATE_RIGHT,KEY_UP,KEY_LEFT,KEY_RIGHT=1,2,3,4,5
Profile={GetInvertCameraRotation=no}
local hud={HasInputFocus=no}
TheFrontEnd={GetActiveScreen=function() return hud end}
local pc={IsEnabled=no,RotLeft=function() rotation=-1 end,RotRight=function() rotation=1 end}
ThePlayer={HUD=hud,components={playercontroller=pc},DoPeriodicTask=function(_,dt,f)
    tick=f return {Cancel=function() tick=nil end} end}
TheCamera={CanControl=yes,GetRightVec=function() return {x=0,z=1} end,GetDownVec=function() return {x=-1,z=0} end,Snap=function() end}
TheFocalPoint={components={focalpoint={inst={IsValid=yes},StartFocusSource=function(_,p,k,t,min,max,priority,update,off,redirect) focus,offset=redirect,off end,
    StopFocusSource=function() focus=nil end}}}
function GetModRPC(_,k) return k end
function SendModRPCToServer(k,s,z,speed,stamp) if k=="move" then move={s,z,speed,stamp} else step=s end end
local handlers={}
function AddClientModRPCHandler(_,key,f) handlers[key]=f if key=="state" then rpc=f end end
function AddPrefabPostInit() end
function GetModConfigData() return "grant" end
dofile("server/policy.lua")
dofile("server/camera.lua")
for _,n in ipairs({3,4,5,6,13}) do key[n]() end
assert(not step and not PSSShortcuts.enabled())
PSSShortcuts.toggle()
TheInput.extra=KEY_CTRL key[3]() assert(not step)
TheInput.extra=KEY_ALT key[3]() assert(not step)
TheInput.extra=nil
key[3]() assert(step==0)
key[4]() key[5]() key[6]() assert(step==0)
AllPlayers={}
rpc("b","",true,true,"1:1") tick() assert(not focus)
key[4]() assert(step==-1)
key[5]() assert(step==1)
for _,method in ipairs({"HasInputFocus","IsCraftingOpen","IsSpellWheelOpen","IsCommandWheelOpen"}) do
    hud[method]=yes key[3]() assert(step==1) hud[method]=no
end
print("PASS default opt-out, modifier and native HUD guards")
local b={userid="b",IsValid=yes}
AllPlayers={b}
tick() assert(focus==b)
control[1](true) assert(rotation==-1)
control[2](true) assert(rotation==1)
pressed=10
hud.HasInputFocus=yes tick() assert(not move and focus==b)
hud.HasInputFocus=no tick() assert(not move)
pressed=0 tick() pressed=10 tick() assert(move[1]==1 and move[2]==0 and move[4]=="1:1" and not focus)
local held=tick
rpc("@b","",true,true,"1:2")
move=nil tick()
assert(tick==held and move and move[4]=="1:2")
pressed=0 tick() assert(not focus)
print("PASS held movement survives free-view confirmation")
key[6]() assert(step==2)
rpc("b","") tick() assert(focus==b)
rpc("c","") assert(not focus)
AllPlayers[2]={userid="c",IsValid=yes}
tick() assert(focus==AllPlayers[2])
ChatHistory={OnSystemMessage=function() error("broken chat") end}
rpc("","exit") assert(not tick and not focus)
ChatHistory=nil
print("PASS camera controls, delayed target, switching, exit")
rpc("@","",true,true)
pressed=0 tick()
assert(not focus)
pressed=10 move=nil tick()
assert(move and not focus)
rpc("b","",false,false)
pressed=0 tick()
move=nil pressed=10
local poll=TheInput.IsControlPressed
TheInput.IsControlPressed=function() error("disabled movement polled") end
tick()
TheInput.IsControlPressed=poll
assert(not move and focus==b)
rpc("","") assert(not tick and not focus)
print("PASS free without target, server-disabled movement, focus restoration")

local x=0
b.Transform={GetWorldPosition=function() return x,0,0 end}
for _,fps in ipairs({30,60,120}) do
    x=0
    rpc("b","") tick()
    local first=offset
    rpc("b","") tick()
    assert(offset==first)
    local function sample(dt)
        local o=offset(dt,{target=b})
        assert(o.y==1.5 and o.z==0)
        return x+o.x
    end
    local dt=1/fps
    local prev,raw,noise,filtered=sample(dt),0,0,0
    for i=1,3*fps do
        x=math.floor(i*10/fps)*.6
        local pos=sample(dt)
        assert(pos<=x and x-pos<.65)
        noise=noise+((x-raw)/dt-6)^2
        filtered=filtered+((pos-prev)/dt-6)^2
        prev,raw=pos,x
    end
    assert(filtered<noise*.4)
    print(string.format("PASS %d fps focus speed RMS %.2f -> %.2f",fps,math.sqrt(noise/(3*fps)),math.sqrt(filtered/(3*fps))))
    x=500 assert(sample(dt)==500)
    x=502 assert(sample(.5)==502)
    rpc("","")
end

-- Include FollowCamera's native pan in the measurements. Its target offset
-- may lead the entity, but the actual camera must not overshoot at a stop.
for _,fps in ipairs({30,60,120}) do
    local dt=1/fps
    local cam={x=0,z=0}
    TheCamera.currentpos,TheCamera.pangain=cam,4
    x=0
    rpc("b","") tick()
    local params={target=b}
    local function frame()
        local o=offset(dt,params)
        assert(o.y==1.5 and o.z==0 and math.abs(o.x)<3)
        local step=(x+o.x-cam.x)*dt*4
        cam.x=cam.x+step
        return step/dt
    end
    local lag,rms=0,0
    for i=0,4*fps do
        x=math.min(math.floor(i*10/fps),30)*.6
        local before=cam.x
        local v=frame()
        if i>=fps and i<3*fps then
            lag=lag+(x-before)/6
            rms=rms+(v-6)^2
        end
        assert(cam.x<=x+.0001 and v>=-.0001)
        if i==math.floor(3.3*fps) then assert(x-cam.x<.16) end
    end
    assert(lag/(2*fps)<.21 and math.sqrt(rms/(2*fps))<.21)
    for i=1,fps do x=18-i*6/fps frame() end
    assert(cam.x>=12 and cam.x<13.3)
    x=600
    assert(offset(dt,params).x==0)
    rpc("","")
end
print("PASS native pan, bounded lag, step noise, stop, reversal and teleport")

-- Vary frame time independently of server updates. No new target data
-- during a packet gap, then catch up to the latest confirmed position.
for _,fps in ipairs({20,30}) do
    local cam={x=0,z=0}
    TheCamera.currentpos,TheCamera.pangain=cam,4
    x=0
    rpc("b","") tick()
    local elapsed,nextPacket,peak=0,0,0
    local times={.65,1.35,.9,1.1}
    for i=1,fps*6 do
        local dt=times[(i-1)%4+1]/fps
        if i==fps*3 then dt=.23 elseif i==fps*5 then dt=.35 end
        elapsed=elapsed+dt
        if elapsed>=nextPacket and (elapsed<1.5 or elapsed>=1.9) then
            x=6*math.min(elapsed,4)
            nextPacket=elapsed+(i%2==0 and .07 or .13)
        end
        local o=offset(dt,{target=b})
        local prev=cam.x
        cam.x=prev+(x+o.x-prev)*math.min(1,dt*TheCamera.pangain)
        assert(cam.x>=prev-.0001 and cam.x<=x+.0001,"reverse or overshoot at "..i)
        peak=math.max(peak,x-cam.x)
    end
    assert(peak<3 and math.abs(cam.x-24)<.01)
    print("PASS irregular frames and stalled position stream",fps,peak)
    rpc("","")
end

-- Reproduce native focus arbitration and the order SetOffset -> Snap -> pan.
local fp=TheFocalPoint.components.focalpoint
local snaps,active=0,nil
TheCamera.target=TheFocalPoint
TheCamera.SetOffset=function(self,o) self.targetoffset=o end
TheCamera.Snap=function(self)
    snaps=snaps+1
    self.currentpos.x=self.targetoffset.x
end
function FocalPoint_CalcBaseOffset(dt,p)
    return setmetatable(Vector3((p.redirecttarget or p.target).Transform:GetWorldPosition()),{
        __add=function(a,b) return Vector3(a.x+b.x,a.y+b.y,a.z+b.z) end})
end
local function update(p)
    if p.updater then p.updater.UpdateFn(1/60,p,ThePlayer,0)
    else TheCamera:SetOffset(FocalPoint_CalcBaseOffset(0,p)+p.offset(1/60,p)) end
end
function fp:StartFocusSource(src,k,t,lo,hi,prio,u,off,redirect)
    active={source=src,id=k,target=t,redirecttarget=redirect,updater=u,offset=off}
    self.current_focus=active
    update(active)
end
function fp:StopFocusSource() self.current_focus=nil end
pressed=0 x=0
rpc("b","") tick()
assert(snaps==1)
for _,delta in ipairs({6,14,25,39,40}) do x=x+delta update(active) end
assert(snaps==1)
for _,delta in ipairs({41,-80,200,-200}) do
    x=x+delta update(active)
    assert(TheCamera.currentpos.x==x,"same target teleport still panning")
    update(active)
end
assert(snaps==5)
rpc("","")
print("PASS camera snaps once per long jump after installing new offset")
ThePlayer.IsValid=yes
ThePlayer.Transform=b.Transform
rpc("@","",true,true) tick()
assert(active.target==ThePlayer)
x=x+.6 update(active)
assert(TheCamera.targetoffset.x>x-.4 and TheCamera.targetoffset.x<=x+.5)
for i=1,180 do update(active) TheCamera.currentpos.x=TheCamera.currentpos.x+(TheCamera.targetoffset.x-TheCamera.currentpos.x)/15 end
assert(math.abs(TheCamera.targetoffset.x-x)<.001)
local count=snaps
fp.current_focus={}
x=x+200 update(active)
assert(snaps==count)
rpc("","") update(active)
assert(snaps==count)
ThePlayer.Transform=nil
print("PASS bounded free lead, stop, higher-priority focus and exit")
-- The profile belongs to the player, including changes during a session.
do
    local enabled=false
    Profile.GetMovementPredictionEnabled=function() return enabled end
    Profile.SetMovementPredictionEnabled=error
    ThePlayer.EnableMovementPrediction=error
    ThePlayer.Transform=b.Transform
    local gain=TheCamera.pangain
    for _,pref in ipairs({false,true,false}) do
        enabled=pref
        x=0
        rpc("@","",true,true) tick()
        local stale=active
        x=.25
        update(active)
        local native=active.offset
        -- A neutral wrapper isolates the free-camera lead from the low-pass filter.
        active.offset=function() return Vector3(0,1.5,0) end
        x=.5
        update(active)
        assert((TheCamera.targetoffset.x>x)==pref,"unexpected free lead")
        enabled=not pref
        tick()
        update(active)
        if not enabled then assert(TheCamera.targetoffset.x==x,"lead survived opt-out") end
        active.offset=native
        rpc("","")
        local after=TheCamera.targetoffset
        x=500
        update(stale)
        assert(not tick and not fp.current_focus and TheCamera.targetoffset==after)
        assert(TheCamera.pangain==gain and enabled~=pref)
    end
    Profile.GetMovementPredictionEnabled=nil
    Profile.SetMovementPredictionEnabled=nil
    ThePlayer.EnableMovementPrediction=nil
    ThePlayer.Transform=nil
end
print("PASS free lead respects prediction opt-out and preserves mid-session changes")
do
    rpc("b","") tick()
    local before=snaps
    local normal=Vector3(0,1.5,0)
    active.offset=function()
        rpc("","")
        TheCamera.targetoffset=normal
        return Vector3(100,1.5,0)
    end
    x=x+200
    update(active)
    assert(not tick and TheCamera.targetoffset==normal and snaps==before,"late write after exit")
end
print("PASS exit inside another camera offset callback prevents late write and snap")
-- Losing the entity must not switch to another user in the roster.
AllPlayers={b}
rpc("b","") tick()
local old=active
b.IsValid=no
AllPlayers={ {userid="other",IsValid=yes,Transform=b.Transform} }
tick()
assert(active==old)
local replacement={userid="b",IsValid=yes,Transform=b.Transform}
AllPlayers[2]=replacement
tick()
assert(active.target==ThePlayer and active.redirecttarget==replacement and TheCamera.currentpos.x==x)
rpc("","")
print("PASS missing entity, same-user rebind")
AllPlayers={}
step=nil
rpc("b","") tick()
now=7.99 tick() assert(tick and not step)
now=8 tick() assert(not tick and step=="missing")
print("PASS finite replication wait and exit request")

local cam=TheCamera
local defaults,offsetResets=0,0
function cam:SetDefaultOffset() offsetResets=offsetResets+1 end
function fp:StopFocusSource(src,k)
    local c=self.current_focus
    if c and c.source==src and c.id==k then
        defaults=defaults+1
        self.current_focus=nil
        cam.distancetarget=30
    end
end
function cam:ZoomIn() self.distancetarget=self.distancetarget-self.zoomstep end
function cam:ZoomOut() self.distancetarget=self.distancetarget+self.zoomstep end
ThePlayer.Transform=b.Transform
b.IsValid=yes
local c={userid="c",IsValid=yes,Transform=b.Transform}
AllPlayers={b,c}
for _,view in ipairs({{27,4,30},{92,12,40},{120,12,90}}) do
    cam.distancetarget,cam.zoomstep,cam.mindistpitch=unpack(view)
    rpc("b","") tick()
    control[12](true) control[12](false)
    assert(cam.distancetarget==view[1]+view[2])
    for _,id in ipairs({"c","@c","c"}) do
        rpc(id,"") tick()
        assert(cam.distancetarget==view[1]+view[2] and cam.mindistpitch==view[3])
    end
    cam.headingtarget=135
    rpc("","")
    assert(cam.distancetarget==view[1]+view[2] and cam.headingtarget==135)
end
assert(defaults==0 and offsetResets==12)
print("PASS native and custom zoom, pitch, heading through focus handoffs")
rpc("b","") tick()
local story={id="story",source=ThePlayer}
fp.current_focus=story
local dist=cam.distancetarget
control[11](true)
assert(cam.distancetarget==dist,"story consumed spectator zoom")
fp.current_focus=active
cam.CanControl=no
control[11](true)
cam.CanControl=yes
pc.IsEnabled=yes
control[11](true)
pc.IsEnabled=function() return false,true end
control[11](true)
pc.IsEnabled=no
hud.controls={craftingmenu={focus=true}}
control[11](true)
assert(cam.distancetarget==dist)
fp.current_focus=story
rpc("","")
assert(fp.current_focus==story and offsetResets==12)
print("PASS cinematic priority, blocked input and native control ownership")
hud.controls=nil
rpc("b","") tick()
cam.distancetarget,cam.mindistpitch,cam.maxdist=157,87,197
cam.zoomstep=13
control[11](true)
assert(cam.distancetarget==144)
local held=active
b.IsValid=no
AllPlayers={}
tick()
assert(held.target==ThePlayer and held.target:IsValid())
update(held)
AllPlayers={replacement}
tick()
assert(active.redirecttarget==replacement)
rpc("","revoked")
assert(cam.distancetarget==144 and cam.mindistpitch==87 and cam.maxdist==197 and cam.zoomstep==13)
assert(not tick and not fp.current_focus and defaults==0)
print("PASS live lens changes survive replication gap, rebind and revocation")

AllPlayers={replacement,c}
local cycleStart=offsetResets
for i=1,100 do
    rpc("b","") tick()
    control[11](true)
    rpc("c","") tick()
    control[12](true)
    rpc("","")
    assert(not tick and not fp.current_focus and cam.distancetarget==144)
end
assert(defaults==0 and offsetResets-cycleStart==200)
print("PASS 100 enter-switch-exit cycles without view drift or live camera timer")

rpc("b","") tick()
replacement.userid=""
rpc("","")
assert(not tick and not fp.current_focus,"empty target ID must not swallow exit")
print("PASS explicit exit after the target loses its user ID")

-- The network object may still be valid while its player identity changes.
replacement.userid="b"
rpc("b","") tick()
local before=snaps
local oldOffset=TheCamera.targetoffset
replacement.userid="new"
x=x+200
update(active)
assert(snaps==before and TheCamera.targetoffset==oldOffset,"camera followed a recycled identity")
tick()
rpc("new","") tick()
assert(snaps==before+1 and active.redirecttarget==replacement)
rpc("","")
print("PASS recycled target cannot redirect the camera before explicit selection")

replacement.userid="b"
local reads=0
local exp,calls=math.exp,0
math.exp=function(v) calls=calls+1 return exp(v) end
local previous=replacement.Transform
replacement.Transform={GetWorldPosition=function() reads=reads+1 return x,0,0 end}
rpc("b","") tick()
reads=0
for i=1,600 do
    x=x+math.sin(i*.1)*.2
    update(active)
end
-- One read by the native base fixture and one shared by our two calculations.
assert(reads==1200,"duplicate coordinate reads: "..reads)
assert(calls==1,"fixed frame step should reuse the coefficient")
active.updater.UpdateFn(1/30,active,ThePlayer,0)
assert(calls==2,"frame step change must refresh the coefficient")
math.exp=exp
print("PASS fixed-step coefficient reuse and refresh on frame interval change")
local wrapped=active.offset
local wrappedCalls=0
active.offset=function(...)
    assert(select("#",...)==2)
    wrappedCalls=wrappedCalls+1
    return wrapped(...)
end
update(active)
assert(wrappedCalls==1)
rpc("","")
replacement.Transform=previous
print("PASS 600 moving camera frames share only the current frame sample")

local missingId,missingStamp
function SendModRPCToServer(_,op,id,stamp)
    assert(op=="missing")
    missingId,missingStamp=id,stamp
end
replacement.userid="b"
rpc("b","",true,true,11) tick()
local kept=active
rpc("b","",true,true,12) tick()
assert(active==kept)
replacement.IsValid=no
AllPlayers={}
tick()
now=now+8
tick()
assert(not tick and missingId=="b" and missingStamp==12)
print("PASS unchanged focus reports the latest server view on timeout")

replacement.IsValid=yes
AllPlayers={replacement}
local point=TheFocalPoint
rpc("b","",true,true,13) tick()
TheFocalPoint=nil
tick()
now=now+8
tick()
assert(not tick and not fp.current_focus and missingStamp==13)
TheFocalPoint=point
print("PASS lost focal point has a bounded wait even with a valid player")

rpc("@b","",true,true,"1:1") tick()
TheFocalPoint=nil
tick()
now=now+4
TheFocalPoint=point
tick()
assert(tick and fp.current_focus)
TheFocalPoint=nil
tick()
now=now+7.99 tick()
assert(tick)
now=now+.02 tick()
assert(not tick and missingId=="@b" and missingStamp=="1:1")
TheFocalPoint=point
print("PASS free view recovers after short focal loss and reports its exact state after timeout")

rpc("b","",true,true,"2:1") tick()
local other=setmetatable({inst={IsValid=yes}},{__index=fp})
local before=offsetResets
TheFocalPoint={components={focalpoint=other}}
cam.target=TheFocalPoint
tick()
assert(not fp.current_focus and other.current_focus and offsetResets==before)
rpc("","")
assert(not other.current_focus and offsetResets==before+1)
print("PASS focus replacement removes the old source without resetting the new camera")

local v={forcednightvisionstack={}}
function v:HasNightVision() return self.forcenightvision end
local display,callbacks={},{}
TheWorld={}
ThePlayer.event_listeners={}
for _,k in ipairs({"nightvision","nightvisionambientoverrides","ccoverrides","ccphasefn"}) do
    ThePlayer.event_listeners[k]={[TheWorld]={function(_,value) display[k]=value end},
        [ThePlayer]={function() display.broadcast=true end}}
end
function ThePlayer:ListenForEvent(k,fn) callbacks[k]=fn end
function ThePlayer:RemoveEventCallback(k,fn) if callbacks[k]==fn then callbacks[k]=nil end end
function v:GetCCTable() return self.overridecctable end
function v:GetCCPhaseFn() return self.phase end
function v:GetNightVisionAmbientOverrides() return self.light end
ThePlayer.components.playervision=v
rpc("b","") tick()
v.forcenightvision=true
PSSNight.toggle()
assert(PSSNight.active() and v.forcenightvision and display.nightvisionambientoverrides)
PSSNight.cycle()
v.forcenightvision=false
v.overridecctable={}
PSSNight.toggle()
assert(PSSNight.active() and v.overridecctable and display.ccoverrides~=v.overridecctable)
PSSNight.cycle()
v.overridecctable=nil
PSSNight.toggle()
assert(PSSNight.active())
rpc("@b","") tick()
assert(PSSNight.active())
local otherSource={}
table.insert(v.forcednightvisionstack,otherSource)
rpc("","")
assert(not PSSNight.active() and v.forcednightvisionstack[1]==otherSource)
v.forcednightvisionstack={}
rpc("b","") tick()
PSSNight.toggle()
ThePlayer.components.playervision=nil
tick()
assert(not PSSNight.active() and #v.forcednightvisionstack==0)
rpc("","")
print("PASS native night source, existing vision, later stack entries and component replacement")

PSSSpecies={boat=true,rabbit=true}
local entity={prefab="rock",Network=true,IsValid=yes,entity={IsVisible=yes}}
entity.entity.GetParent=no
entity.HasTag=no
ThePlayer.Transform={GetWorldPosition=function() return 0,0,0 end}
local dist=4
ThePlayer.GetDistanceSqToInst=function() return dist end
entity.Transform=ThePlayer.Transform
local screenX=100
TheSim={FindEntities=function() return {{prefab="rock"},entity} end,
    GetScreenSize=function() return 800,600 end,
    GetScreenPos=function() return screenX,200 end}
local sends,badPayload=0,false
function TheInput:GetWorldEntityUnderMouse() return entity end
function TheInput:GetHUDEntityUnderMouse() return self.over end
function SendModRPCToServer(k,op,obj,stamp)
    if k~="request" or op~="creature" or obj~=entity or stamp~="5:1" then badPayload=true end
    sends=sends+1
end
key[13]()
rpc("@b","",true,true,"5:1")
hud.HasInputFocus=yes key[13]() hud.HasInputFocus=no
TheInput.over=true key[13]() TheInput.over=false
key[13]()
assert(sends==0)
entity.prefab="boat"
key[13]()
assert(sends==1)
rpc("","")
key[13]()
assert(sends==1)
print("PASS Shift+F sends the hovered entity only from an active world view")

local light=1
ThePlayer.LightWatcher={GetLightValue=function() return light end}
ThePlayer.components.playervision=v
rpc("@b","",true,true,"5:1")
assert(PSSNight.label()=="原生视野")
handlers.sight("old",1) assert(not PSSNight.active())
handlers.sight("5:1",1) assert(PSSNight.active())
PSSNight.cycle()
assert(PSSNight.label()=="完全视野")
PSSNight.adjust(-3) assert(PSSNight.brightness()==20)
PSSNight.adjust(102) assert(PSSNight.brightness()==100)
handlers.sight("5:1",0) assert(PSSNight.active())
PSSNight.cycle() assert(not PSSNight.active())
entity.prefab="rabbit"
dist=400.1
PSSPick(PSSCandidates()[1]) assert(sends==1)
dist=400
local stale=PSSCandidates()[1]
rpc("@b","",true,true,"5:2")
PSSPick(stale) assert(sends==1)
rpc("@b","",true,true,"5:1")
PSSShortcuts.toggle() key[13]() assert(sends==1)
PSSPick(PSSCandidates()[1]) assert(sends==2)
for _,x in ipairs({-1,800,0/0}) do
    screenX=x
    PSSPick(PSSCandidates()[1])
    assert(sends==2)
end
PSSNight.cycle()
rpc("","")
assert(PSSNight.label()=="原生视野")
PSSPick(PSSCandidates()[1]) assert(sends==2)
print("PASS vision switching and nearest creature")
rpc("b","",true,true,"6:1")
handlers.sight("6:1",1)
assert(PSSNight.active())
rpc("@b","",true,true,"6:2")
assert(not PSSNight.active())
rpc("","")
print("PASS native vision cleared on detach")


rpc("@b","",true,true,"5:1")
screenX=700
entity.GUID=41
local other=setmetatable({GUID=40},{__index=entity})
TheSim.FindEntities=function() return {entity,other} end
local list=PSSCandidates()
assert(#list==2 and list[1].entity==other and list[2].side=="右")
dist=401 PSSPick(list[2]) assert(sends==2)
dist=2 entity.IsValid=no PSSPick(list[2]) assert(sends==2)
entity.IsValid=yes entity.HasTag=function(_,tag) return tag=="NOCLICK" end
PSSPick(list[2]) assert(sends==2)
entity.HasTag=no
rpc("@b","",true,false,"5:1")
assert(#PSSCandidates()==0)
PSSPick(list[2]) assert(sends==2)
rpc("","")
print("PASS equidistant order and stale, removed, unselectable or permission-lost targets")
assert(not badPayload, "invalid payload sent inside protected call")

local events37={}
local function log37(s) events37[#events37+1]=s end
local aq={inst=ThePlayer,action_thread={},selection_thread={},
    ClearSelectionThread=function(self) log37("selection") self.selection_thread=nil end,
    ClearActionThread=function(self) log37("action") self.action_thread=nil end,
    ClearSelectedEntities=function() log37("entities") end,
    ClearAllThreads=function() log37("destroy") end}
local route={inst=ThePlayer,in_updating=true,dest={},
    ForceStop=function(self) log37("route") self.in_updating=false end}
local c=ThePlayer.components
c.actionqueuer,c.ngl_pathfollower=aq,route
rpc("","")
assert(#events37==0)
rpc("@","",true,true,"9:1")
assert(table.concat(events37,",")=="selection,action,entities,route")
tick() tick() assert(#events37==4)
aq.action_thread={} route.dest={} route.in_updating=true
tick() assert(#events37==8)
route.dest={} route.in_updating=true
route.ForceStop=function() log37("unsupported") error("incompatible") end
tick() tick() assert(#events37==9)
aq.inst={} aq.selection_thread={}
tick() assert(#events37==9)
rpc("","") assert(not tick and not aq.removed and #events37==9)
print("PASS local action/selection and path cancellation, incompatible component, foreign owner and exit")

local visible
PSSView={state=function(id) visible=id~="" end}
local lost=ThePlayer
rpc("@","",true,true,"11:1")
assert(visible and tick)
ThePlayer=nil
tick()
assert(not tick and not visible)
ThePlayer=lost
rpc("absent","",true,true,"11:2")
tick()
now=now+9
tick()
assert(not tick and not visible)
rpc("@","",true,true,"11:3")
PSSView.state=function() error("removed HUD") end
rpc("","")
assert(not tick and not fp.current_focus)
print("PASS owner loss and missing target clear HUD; broken HUD cannot block camera exit")

PSSView=nil
rpc("retired","",true,true,"15:1")
local retired=tick
retired()
rpc("@","",true,true,"15:2")
local current=tick
now=now+9
retired()
assert(tick==current and current,"expired callback cancelled replacement camera")
rpc("","")
print("PASS retired missing-target timer cannot interrupt replacement view")

-- Replay late callbacks across switches while both automation mods have work.
local resumed,stops=0,0
aq.inst=lost
route.ForceStop=function(self)
    stops=stops+1
    self.dest=nil
    self.in_updating=false
end
aq.ClearActionThread=function(self)
    resumed=resumed+1
    self.action_thread=nil
end
for i=1,1000 do
    aq.action_thread={}
    aq.selection_thread={}
    route.dest={} route.in_updating=true
    rpc("retired","",true,true,i..":1")
    local old=tick
    old()
    rpc("@","",true,true,i..":2")
    local nextTask=tick
    now=now+9
    old()
    assert(tick==nextTask and nextTask)
    tick()
    rpc("","")
    old() nextTask()
    assert(not tick and not fp.current_focus and resumed==i and stops==i)
end
print("PASS 1000 automation, delayed timeout, replacement and exit cycles")

-- RB3 keeps selected entities highlighted even when there is no active thread.
local savedQueue=c.actionqueuer
local stone={}
local clears=0
local idle={inst=ThePlayer,selected_ents={[stone]=false},
    ClearSelectedEntities=function(self) clears=clears+1 self.selected_ents={} end,
    ClearSelectionThread=function() error("no selection thread") end}
c.actionqueuer=idle
rpc("@","",true,true,"73:1")
assert(clears==1 and not next(idle.selected_ents),"idle RB3 highlight survived entry")
idle.selected_ents[stone]=false
tick()
assert(clears==2)
idle.ClearSelectedEntities=function() clears=clears+1 error("unsupported") end
idle.selected_ents[stone]=true
tick() tick()
assert(clears==3)
idle.inst={}
idle.selected_ents={[{}]=true}
tick() assert(clears==3)
rpc("","")
c.actionqueuer=savedQueue
print("PASS idle RB3 selections, immediate reselection and stale cleanup failure")

do
    local original=SendModRPCToServer
    local sent
    SendModRPCToServer=function(...) sent={...} end
    local old=c.playervision
    c.playervision={HasNightVision=yes,HasGoggleVision=no}
    handlers.askSight(31)
    assert(sent[1]=="sight" and sent[2]==31 and sent[3]==1)
    c.playervision.HasGoggleVision=yes
    handlers.askSight(32)
    assert(sent[3]==3)
    c.playervision=old
    local rain={prefab="rain",IsValid=yes}
    local snow={prefab="snow",IsValid=yes}
    local smoke={prefab="smoke",IsValid=yes}
    local awake,sleeping={[rain]={},[smoke]={}},{[snow]={}}
    EmitterManager={awakeEmitters={infiniteLifetimes=awake},sleepingEmitters={infiniteLifetimes=sleeping}}
    function EmitterManager:Hibernate(fx) sleeping[fx],awake[fx]=awake[fx],nil end
    function EmitterManager:Wake(fx) awake[fx],sleeping[fx]=sleeping[fx],nil end
    rpc("@b","",true,true,"10:1")
    PSSNight.cycle()
    assert(sleeping[rain] and awake[smoke])
    rpc("","")
    assert(awake[rain] and sleeping[snow] and awake[smoke])
    SendModRPCToServer=original
    print("PASS client flag packing and precipitation emitter ownership")
end

do
    PSSSpeed.adjust(0) assert(PSSSpeed.read()==10)
    PSSSpeed.adjust(49.7) assert(PSSSpeed.read()==50)
    PSSSpeed.adjust(104) assert(PSSSpeed.read()==100)
    print("PASS personal speed bounds and rounding")
end

do
    local rain={prefab="rain",IsValid=yes}
    EmitterManager={awakeEmitters={infiniteLifetimes={[rain]=true}},Hibernate=yes,Wake=yes}
    rpc("@b","",true,true,"11:1")
    PSSNight.cycle()
    assert(PSSNight.active())
    rpc("","")
    assert(not tick and not v.forcednightvisionstack[1])
    EmitterManager=nil
    print("PASS lost emitter registry cannot interrupt camera exit")
end

do
    local fresh=setmetatable({forcednightvisionstack={}},{__index=v})
    rpc("@b","",true,true,"12:1")
    PSSNight.cycle()
    ThePlayer.components.playervision=fresh
    tick()
    assert(not v.forcednightvisionstack[1] and not fresh.forcednightvisionstack[1] and display.nightvision)
    ThePlayer.components.playervision=nil
    tick()
    assert(not fresh.forcednightvisionstack[1])
    ThePlayer.components.playervision=fresh
    tick()
    assert(PSSNight.active() and not fresh.forcednightvisionstack[1] and display.nightvision)
    rpc("","")
    assert(not fresh.forcednightvisionstack[1])
    ThePlayer.components.playervision=v
    print("PASS full vision returns after delayed component replacement")
end

do
    local custom,phase,light={},{},{}
    v.forcenightvision=true
    v.overridecctable,v.phase,v.light=custom,phase,light
    rpc("b","",true,true,"13:1")
    assert(not display.nightvision and not display.ccoverrides and v:HasNightVision())
    handlers.sight("13:1",1)
    assert(display.nightvision and display.ccoverrides~=custom)
    handlers.sight("13:1",0)
    assert(not display.nightvision)
    PSSNight.cycle()
    PSSNight.adjust(55)
    assert(display.nightvision and display.nightvisionambientoverrides.CAVE_COLOUR.colour.x==.55)
    rpc("","")
    assert(display.nightvision and display.ccoverrides==custom and display.ccphasefn==phase)
    assert(display.nightvisionambientoverrides==light and not next(callbacks))
    v.overridecctable,v.phase,v.light=nil,nil,nil
    for _,fullMode in ipairs({false,true}) do
        v.forcenightvision=true
        rpc("b","",true,true,"13:2")
        if fullMode then PSSNight.cycle() else handlers.sight("13:2",1) end
        assert(display.nightvision)
        v.forcenightvision=false
        display.nightvision=false
        callbacks.nightvision()
        now=now+1 tick()
        assert(display.nightvision and #v.forcednightvisionstack==0)
        rpc("","")
        assert(not display.nightvision and not next(callbacks))
    end
    rpc("@","",true,true,"14:1")
    v.forcenightvision=true
    display.nightvision=true
    callbacks.nightvision()
    now=now+1 tick()
    assert(not display.nightvision)
    rpc("","")
    assert(display.nightvision and not display.broadcast and not next(callbacks))
    print("PASS spectator display isolates personal night vision, expiry and new sources")
end
