GLOBAL=_G
FRAMES=1/30
KEY_SPACE=6
CONTROL_MOVE_RIGHT,CONTROL_MOVE_LEFT,CONTROL_MOVE_DOWN,CONTROL_MOVE_UP=7,8,9,10
local pressed,move=0,nil
local key,control,events={},{},{}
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
TheFocalPoint={components={focalpoint={inst={IsValid=yes},StartFocusSource=function(_,p,k,t) focus=t end,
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
