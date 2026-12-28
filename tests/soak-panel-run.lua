local step=assert(dofile("tests/soak-panel.lua"))
for i=1,21600 do
    if arg[1]=="paced" then assert(io.read(),"clock stopped early") end
    local heap,reads,sent,drops=step()
    if i%1800==0 then print(i,heap,reads,sent,drops) end
end
print("PASS 32 players with 30 observers, skipped replies, lost full updates and rank changes")
