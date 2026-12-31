-- Accelerated by default. In paced mode supply one line per 100 ms of
-- monotonic time. Keep each scenario in its own Lua 5.1 process.
local cases={
    mixed={ticks=36000,interval=3000},
    follow={ticks=36000,interval=3000},
    boat={ticks=36000,interval=3000},
    panel={ticks=21600,interval=1800},
    recovery={ticks=12000,interval=1200},
}
local name=arg[1] or "follow"
local spec=assert(cases[name],"expected mixed, follow, boat, panel or recovery")
assert(not arg[2] or arg[2]=="paced" or arg[2]=="fast","unknown clock")
local hours=tonumber(arg[3] or "1")
assert(hours and hours>=1 and hours%1==0 and (name=="mixed" or hours==1))
spec.ticks=spec.ticks*hours
local loadcase=assert(loadfile("tests/soak-"..name..".lua"))
local step=assert(loadcase(hours))
for i=1,spec.ticks do
    if arg[2]=="paced" then assert(io.read(),"clock stopped early") end
    local heap,count,replies,drops=step()
    if i%spec.interval==0 then
        print(name,i,heap,count or "-",replies or "-",drops or "-")
        io.flush()
    end
end
print("PASS",name,spec.ticks)
