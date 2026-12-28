-- lua5.1 tests/soak-run.lua [paced]
-- For paced mode, supply one line on stdin per 100 ms from a monotonic clock.
local step=assert(dofile("tests/soak-follow.lua"))
for i=1,36000 do
    if arg[1]=="paced" then assert(io.read(),"clock stopped early") end
    local heap=step()
    if i%3000==0 then print(i,heap) end
end
print("PASS 36000 ticks, 8 observers, 120 cycles per observer")
