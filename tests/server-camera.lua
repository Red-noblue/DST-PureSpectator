GLOBAL=_G
FRAMES=1/30
KEY_SPACE=6
CONTROL_MOVE_RIGHT,CONTROL_MOVE_LEFT,CONTROL_MOVE_DOWN,CONTROL_MOVE_UP=7,8,9,10
local pressed,move=0,nil
local key,control,events={},{},{}
local offset
function Vector3(x,y,z) return {x=x,y=y,z=z} end
local rpc,step,tick,focus,rotation
local function yes() return true end
local function no() return false end
TheNet={IsDedicated=no}
TheInput={IsControlPressed=function(_,k) return k==pressed end,AddKeyDownHandler=function(_,k,f) key[k]=f end, IsKeyDown=yes,
    AddControlHandler=function(_,k,f) control[k]=f end}
CONTROL_ROTATE_LEFT,CONTROL_ROTATE_RIGHT,KEY_UP,KEY_LEFT,KEY_RIGHT=1,2,3,4,5
Profile={GetInvertCameraRotation=no}
local hud={HasInputFocus=no}
TheFrontEnd={GetActiveScreen=function() return hud end}
local pc={IsEnabled=no,RotLeft=function() rotation=-1 end,RotRight=function() rotation=1 end}
ThePlayer={HUD=hud,components={playercontroller=pc},DoPeriodicTask=function(_,dt,f)
    tick=f return {Cancel=function() tick=nil end} end}
TheCamera={GetRightVec=function() return {x=0,z=1} end,GetDownVec=function() return {x=-1,z=0} end,Snap=function() end}
TheFocalPoint={components={focalpoint={inst={IsValid=yes},StartFocusSource=function(_,p,k,t,min,max,priority,update,off) focus,offset=t,off end,
    StopFocusSource=function() focus=nil end}}}
function GetModRPC(_,k) return k end
function SendModRPCToServer(k,s,z) if k=="move" then move={s,z} else step=s end end
function AddClientModRPCHandler(_,_,f) rpc=f end
dofile("server/camera.lua")
key[3]() assert(step==0)
key[4]() assert(step==-1)
key[5]() assert(step==1)
hud.HasInputFocus=yes
key[3]() assert(step==1)
hud.HasInputFocus=no
AllPlayers={}
rpc("b","") tick() assert(not focus)
local b={userid="b",IsValid=yes}
AllPlayers={b}
tick() assert(focus==b)
control[1](true) assert(rotation==-1)
control[2](true) assert(rotation==1)
pressed=10
hud.HasInputFocus=yes tick() assert(not move and focus==b)
hud.HasInputFocus=no tick() assert(move[1]==1 and move[2]==0 and not focus)
pressed=0 tick() assert(not focus)
key[6]() assert(step==2)
rpc("b","") tick() assert(focus==b)
rpc("c","") assert(not focus)
AllPlayers[2]={userid="c",IsValid=yes}
tick() assert(focus==AllPlayers[2])
rpc("","") assert(not tick and not focus)
print("PASS camera controls, delayed target, switching, exit")
rpc("@","",true,true)
pressed=0 tick()
assert(not focus)
pressed=10 move=nil tick()
assert(move and not focus)
rpc("b","",false,false)
pressed=0 tick()
move=nil pressed=10 tick()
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
