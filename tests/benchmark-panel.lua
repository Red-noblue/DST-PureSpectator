-- Run from the repository root with a local path to the game's scripts/json.lua.
-- No server, sockets, rendering or third-party Lua source in this fixture.
local player,request,panel,advance=assert(loadfile("tests/server-state.lua"))("benchmark")
dofile(assert(arg[1],"supply the path to scripts/json.lua"))
TheWorld.HasTag=function() return false end
TheNet={GetClientTableForUser=function(_,id) return {admin=id=="test01"} end}
local n,bytes,measuring=0,0,false
local ack,conditional=nil,arg[2]=="ack"
function SendModRPCToClient(_,_,payload)
    if measuring then
        n,bytes=n+1,bytes+#payload
        if conditional then ack=assert(payload:match('"receipt"%s*:%s*"(%d+)"')) end
    end
end
local function sample(count,watchers,open)
    AllPlayers={}
    for i=1,count do AllPlayers[i]=player(string.format("test%02d",i),i*10) end
    collectgarbage()
    local before=collectgarbage("count")
    for i=2,watchers+1 do
        request(AllPlayers[i],"watch","test01")
        assert(AllPlayers[i].update)
    end
    ack=nil
    n,bytes,measuring=0,0,true
    local start=os.clock()
    for tick=1,600 do
        advance(.1)
        for i=2,watchers+1 do AllPlayers[i]:update() end
        if open and tick%20==0 then panel(AllPlayers[1],"read",ack) end
    end
    local ms=1000*(os.clock()-start)
    measuring=false
    if open and conditional then assert(n>=5 and n<=6)
    else assert(n==(open and 30 or 0)) end
    if ack then panel(AllPlayers[1],"close",ack) end
    for i=2,watchers+1 do
        request(AllPlayers[i],"exit")
        assert(not AllPlayers[i].update)
    end
    collectgarbage()
    print(string.format("players=%d watching=%d panel=%s responses=%d JSON=%d ms=%.1f heapDeltaKiB=%.2f",
        count,watchers,tostring(open),n,bytes,ms,collectgarbage("count")-before))
end
for _,count in ipairs({2,8,16,32}) do
    sample(count,0,false)
    sample(count,0,true)
    sample(count,count-1,true)
end
