-- Exercise actual UI callbacks with a minimal DST widget tree, no renderer.
GLOBAL=_G
COMMAND_PERMISSION={USER=1}
local hooks,handlers,commands={},{},{}
function AddClassPostConstruct(name,fn) hooks[name]=fn end
function AddClientModRPCHandler(_,name,fn) handlers[name]=fn end
function AddUserCommand(name,def) commands[name]=def end
local sent,reads=nil,0
function SendModRPCToServer(...) sent={...} if sent[2]=="read" then reads=reads+1 end end
function GetModRPC(_,name) return name end
local now,clockReads=10,0
function GetTime() clockReads=clockReads+1 return now end
json={decode=function(t) return t end}
local function noop() end
local function yes() return true end
function Class(base,init)
    local class={_ctor=init}
    class.__index=class
    return setmetatable(class,{__index=base,__call=function(_, ...)
        local self=setmetatable({},class)
        init(self,...)
        return self
    end})
end
local W=Class({},function(self)
    self.children={}
    self.inst={DoPeriodicTask=function(s,dt,f) s.refresh=f end,IsValid=yes}
end)
function W:AddChild(v) self.children[#self.children+1]=v v.parent=self return v end
function W:SetPosition(x,y) self.x,self.y=x,y end
function W:SetSize(w,h) self.width,self.height=w,h end
function W:SetTint(...) self.tint={...} end
function W:SetClickable(value) self.clickable=value end
function W:SetString(s) self.str=s end
function W:SetOnDown(f) self.down=f end
function W:Hide() self.hidden=true end
function W:Show() self.hidden=false end
function W:IsVisible() return not self.hidden end
function W:KillAllChildren() self.children={} end
function W:Kill() self.killed=true end
function W:OnDestroy() self:Kill() end
function W:GetRegionSize() return 100 end
W.SetTruncatedString=W.SetString
W.SetColour,W.SetScale,W.Set,W.SetHoverText,W.Select=noop,noop,noop,noop,noop
function W:SetHoverText(s) self.tip=s end
function W:SetColour(r,g,b,a) self.colour={r,g,b,a} end
function W:SetImageNormalColour(...) self.idle={...} end
function W:SetImageFocusColour(...) self.hover={...} end
function W:SetTextColour(...) self.ink={...} end
function W:SetTextFocusColour(...) self.hoverInk={...} end
function W:GetString() return self.str end
function W:SetScale(s) self.scale=s end
local function button(fn,text,size)
    local w=W()
    w.hitWidth=size and size[1]
    w.text=W()
    w.text:SetString(text)
    w.click=fn
    return w
end
local function checkBar(w)
    local exit
    for i,a in ipairs(w.children) do
        if a.hitWidth then
            if a.text.str=="退出观战" then
                assert(not exit and a.x==330 and a.y==-42)
                exit=true
            end
            for j=1,i-1 do
                local b=w.children[j]
                if b.hitWidth and a.y==b.y then
                    assert(math.abs(a.x-b.x)*2>=a.hitWidth+b.hitWidth,a.text.str.." overlaps "..b.text.str)
                end
            end
        end
    end
    assert(exit)
end
local function find(w,str)
    if w.killed then return end
    if w.text and w.text.str==str then return w end
    for _,v in ipairs(w.children) do
        local hit=find(v,str)
        if hit then return hit end
    end
end
package.loaded["widgets/redux/templates"]={ScreenRoot=W,CurlyWindow=function(x,y,title)
    assert(x==940*(5/6) and y==425 and title==nil)
    local w=W()
    w.top_crown_fg,w.top_crown_bg,w.bottom_crown=W(),W(),W()
    return w
end,BackgroundTint=W,StandardButton=button}
for _,s in ipairs({"widget","screen","text","playerbadge","image"}) do package.loaded["widgets/"..s]=W end
package.loaded["screens/redux/popupdialog"]=function(_,_,buttons) return {accept=buttons[1].cb,cancel=buttons[2].cb} end
local hud={HasInputFocus=noop,controls={top_root=W()}}
ThePlayer={HUD=hud,IsValid=function() return true end,userid="self",DoTaskInTime=function(_,_,fn) fn() end}
TheNet={IsDedicated=function() return false end,GetClientTableForUser=function(_,id) return {name=id} end}
local current=hud
local blocked=false
function PSSInputReady() return current==hud and not blocked end
TheFrontEnd={GetActiveScreen=function() return current end,
    PushScreen=function(_,w) w.previous=current current=w end,
    PopScreen=function(_,w) assert(current==w) current=w.previous if w.OnDestroy then w:OnDestroy() end end}
function AddPrefabPostInit() end
function GetModConfigData() return "grant" end
dofile("server/policy.lua")
dofile("server/panel.lua")
local row=W()
row.name=W()
row.name._align={x=-286,maxwidth=215}
row.userid="A"
local board={root=W(),player_widgets={row},DoInit=noop,Close=noop,
    scroll_list={updatefn=function(r,id) r.userid=id end}}
hooks["screens/playerstatusscreen"](board)
board:DoInit()
board:DoInit()
assert(#row.children==1 and #board.root.children==1)
local eye=row.pssWatch
eye.down()
board.scroll_list.updatefn(row,"B")
eye.click()
assert(not sent)
eye.down() eye.click()
assert(sent[2]=="watch" and sent[3]=="B")
board.scroll_list.updatefn(row,"self")
assert(eye.hidden)
assert(board.pssOpen.x==-190 and board.pssOpen.y==178)
board.pssOpen.click()
assert(math.abs(current.root.children[1].scale-.94*5/6)<.0001)
local trim=current.root.children[1]
assert(trim.top_crown_fg.hidden and trim.top_crown_bg.hidden and trim.bottom_crown:IsVisible())
assert(current.heading.parent==current.root and current.heading:IsVisible())
local data={rank=0,can=true,version=1,rules=PSSPolicy.rules,rows={{id="one",available=true}}}
handlers.panel(data)
local enabled=false
PSSShortcuts={enabled=function() return enabled end,toggle=function() enabled=not enabled end}
local function hasLabel(text)
    for _,v in ipairs(current.body.children) do if v.str==text then return true end end
end
local function personal(can,access,roam,rows,cave)
    handlers.panel({rank=0,can=can,version=1,rules={access=access,roam=roam},rows=rows,cave=cave})
end
personal(false,"grant",true,data.rows)
assert(hasLabel("请联系管理员开通观战权限") and not find(current,"跟随"))
assert(not find(current,"组合键 关") and not hasLabel("one") and not find(current,"自由观战"))
handlers.panel({rank=0,can=false,version=2,rules={access="admin"},rows=data.rows})
assert(hasLabel("本房间仅管理员可观战") and not find(current,"我的观战"))
handlers.panel({rank=0,can=false,active=true,version=3,rules={access="admin"},rows=data.rows})
assert(find(current,"退出观战") and not find(current,"跟随"))
personal(true,"grant",false,{},true)
assert(hasLabel("洞穴里暂时没有可跟随的队友") and not find(current,"自由观战"))
personal(true,"grant",true,{},false)
assert(hasLabel("地表暂时没有可跟随的队友") and find(current,"自由观战"))
personal(true,"grant",true,{{id="a",available=true},{id="b",available=true},{id="c",available=true},{id="one",available=true},{id="two",available=true},
    {id="three",available=true},{id="zfour",available=true}})
assert(hasLabel("选择一位队友开始观战") and hasLabel("7 人 · 1/2"))
find(current,">").click()
assert(hasLabel("7 人 · 2/2") and hasLabel("zfour"))
handlers.panel(data)
assert(hasLabel("one") and not find(current,">") and not find(current,"我的观战"))
print("PASS player guidance, access rules, empty shards and shrinking roster")
current:Draw()
find(current,"组合键 关").click()
assert(enabled)
find(current,"组合键 开").click()
assert(not enabled)
assert(find(current,"跟随") and not find(current,"权限管理"))
find(current,"跟随").click()
assert(sent[2]=="watch" and sent[3]=="one" and current==hud)
commands.obpanel.localfn()
local admin={rank=2,can=true,version=3,rules=PSSPolicy.rules,rows={
    {id="one",rank=0,grant="none",available=true},
    {id="two",rank=0,grant="temp",serial=88,free=true,elapsed=22}}}
handlers.panel(admin)
find(current,"权限管理").click()
find(current,"one").click()
find(current,"临时授权").click()
assert(sent[2]=="temp" and sent[3]=="one" and sent[4]==3)
local before=sent
find(current,"长期授权").click()
current.cancel()
assert(sent==before)
find(current,"two").click()
assert(not find(current,"临时授权"))
find(current,"撤销授权").click()
current.cancel()
assert(sent==before)
find(current,"撤销授权").click()
current.accept()
assert(sent[2]=="revoke" and sent[3]=="two" and sent[4]==3)
find(current,"one").click()
find(current,"长期授权").click()
current.accept()
assert(sent[2]=="long" and sent[3]=="one" and sent[4]==3)
print("PASS permission confirmation, cancelled edits and selecting a different recipient")
-- Opening a tab later must include the time since the snapshot arrived.
now=17
find(current,"观战管理").click()
current:OnUpdate(.1)
assert(current.clocks[1].text.str=="00:29",current.clocks[1].text.str)
now=19
find(current,"权限管理").click()
find(current,"观战管理").click()
current:OnUpdate(.1)
assert(current.clocks[1].text.str=="00:31")
local page={rank=2,can=true,version=3,rules=PSSPolicy.rules,rows={}}
for i=1,6 do
    page.rows[i]={id="viewer"..i,serial=100+i,rank=0,free=true,elapsed=58}
end
handlers.panel(page)
assert(#current.clocks==5)
local extra=current.clocks[2]
clockReads=0
now=20
current:OnUpdate(.1)
assert(clockReads==1 and extra.text.str=="00:59")
extra.text.SetString=function() error("redundant subsecond repaint") end
now=20.9
current:OnUpdate(.1)
extra.text.SetString=W.SetString
now=21
current:OnUpdate(.1)
assert(extra.text.str=="01:00" and current.clocks[1].text.str=="01:00")
find(current,">").click()
current:OnUpdate(.1)
assert(#current.clocks==1 and current.clocks[1].text.str=="01:00")
find(current,"<").click()
current:OnUpdate(.1)
assert(#current.clocks==5 and current.clocks[1].text.str=="01:00")
local hidden=current
current=hud
clockReads=0
now=24
hidden:OnUpdate(.1)
assert(clockReads==0)
current=hidden
current:OnUpdate(.1)
assert(current.clocks[1].text.str=="01:03")
handlers.panel(admin)
print("PASS spectator duration survives delayed tab opening and redraw, one clock per frame")
find(current,"结束观战").click()
current.accept()
assert(sent[2]=="stop" and sent[4]==88)
find(current,"服务器设置").click()
find(current,">").click()
find(current,"保存设置").click()
current.accept()
assert(sent[2]=="save" and sent[3]=="BAAABAAA" and sent[4]==3)
handlers.panel(admin)
find(current,"恢复开服设置").click()
assert(sent[2]=="save")
current.accept()
assert(sent[2]=="reset" and sent[3]=="" and sent[4]==3)
admin.receipt="panel42"
current:OnUpdate(2)
assert(sent[3]=="")
handlers.panel(admin)
local start=reads
for i=1,60 do current:OnUpdate(1) end
assert(reads-start==30 and sent[3]=="panel42")
local background=current
current=hud
for i=1,60 do background:OnUpdate(1) end
assert(reads-start==30 and sent[3]=="panel42")
current=background
print("PASS reset confirmation, 30 foreground polls/minute and zero while obscured")
data.receipt="ordinary"
handlers.panel(data)
assert(not find(current,"服务器设置"))
current:Close()
assert(sent[2]=="close" and sent[3]=="ordinary")
PSSView.state("one",true,true)
local bar=hud.controls.top_root.children[1]
assert(bar.y==-33)
hud.controls.epichealthbar=W()
bar.inst.refresh()
assert(bar.y==-133 and not hud.controls.epichealthbar.y)
hud.controls.epichealthbar:Hide()
bar.inst.refresh()
assert(bar.y==-33)
print("PASS optional boss HUD clearance and restoration")
local stale=hud.controls.epichealthbar
stale.inst.IsValid=function() return false end
stale.IsVisible=function() error("queried a removed widget") end
bar.inst.refresh()
assert(bar.y==-33)
hud.controls.epichealthbar=W()
blocked=true bar.inst.refresh()
assert(not bar:IsVisible() and bar.y==-133)
blocked=false bar.inst.refresh()
assert(bar:IsVisible())
hud.controls.epichealthbar=nil
bar.inst.refresh()
assert(bar.y==-33)
print("PASS destroyed/replaced healthbar, modal input and restored HUD")
find(hud.controls.top_root,"自由移动").click()
assert(sent[2]=="free")
PSSView.state("@one",true,true)
find(hud.controls.top_root,"传送至目标").click()
assert(sent[2]=="jump" and sent[3]=="one")
find(hud.controls.top_root,"收起").click()
find(hud.controls.top_root,"展开观战").click()
find(hud.controls.top_root,"退出观战").click()
assert(sent[2]=="exit")
PSSView.state("")
assert(hud.controls.top_root.children[1].killed)
print("PASS scoreboard recycling, tabs, role loss, settings, confirmation, overlay and RPC wiring")

PSSView.state("@one",true,true,"3:1","")
local root=hud.controls.top_root
find(root,"机位").click()
find(root,"收藏 2").click()
assert(sent[2]=="mark" and sent[3]==2 and sent[4]=="3:1")
PSSView.state("@one",true,true,"3:2","010")
find(root,"返回 2").click()
assert(sent[2]=="recall" and sent[3]==2 and sent[4]=="3:2")
find(root,"覆盖 2").click()
assert(sent[2]=="recall")
current.accept()
assert(sent[2]=="mark" and sent[3]==2)
PSSView.state("@one",true,false,"3:3","010")
assert(not find(root,"机位") and not find(root,"返回 2"))
PSSView.state("")
print("PASS floating slot selection, recall, confirmation and disabling jump")

local night=false
PSSNight={cycle=function() night=not night end,label=function() return night and "关夜视" or "夜视" end}
PSSView.state("@one",true,true,"4:1","","rabbit")
find(root,"夜视").click()
assert(night)
find(root,"关夜视").click()
assert(not night)
find(root,"解除跟随").click()
assert(sent[2]=="creature" and sent[3]=="" and sent[4]=="4:1")
PSSView.state("")
print("PASS night vision and release from creature bar")

PSSView.state("@one",true,true,"5:2","","boat")
checkBar(root.children[#root.children])
assert(find(root,"跟拍 · 木船") and not find(root,"生物与船"))
commands.obpanel.localfn()
handlers.panel({rank=0,active=true,can=true,version=1,rules=PSSPolicy.rules,rows={}})
local matching=false
for _,v in ipairs(current.body.children) do
    if v.str=="跟拍 · 木船" then matching=true end
end
assert(matching and find(current,"退出观战"))
current:Close()
find(root,"解除跟随").click()
assert(sent[2]=="creature" and sent[3]=="" and sent[4]=="5:2")
PSSView.state("")
print("PASS wooden boat label and release")

local picked,scans=nil,0
function PSSCandidates()
    scans=scans+1
    local list={}
    for i=1,4 do list[i]={entity={prefab="rabbit"},d=i*i,side="左"} end
    return list
end
function PSSPick(item) picked=item.d end
PSSView.state("@one",true,true,"6:1","","")
assert(scans==0 and not find(root,"附近目标"))
assert(find(root,"自由观战") and find(root,"恢复跟随").tip:find("one"))
assert(find(root,"退出观战").x==330 and find(root,"退出观战").y==-42)
find(root,"生物与船").click()
checkBar(root.children[#root.children])
assert(find(root,"兔子 左 3") and not find(root,"兔子 左 4"))
assert(find(root,"兔子 左 1").tip:find("最近"))
find(root,"机位").click()
assert(not find(root,"兔子 左 3"))
find(root,"生物与船").click()
for _,w in ipairs(root.children) do
    if not w.killed then
        for _,btn in ipairs(w.children) do
            if btn.x==260 then btn.click() break end
        end
    end
end
find(root,"兔子 左 4").click()
assert(picked==16 and scans==2 and not find(root,"兔子 左 4"))
PSSView.state("@one",true,false,"6:2","","")
assert(not find(root,"生物与船") and find(root,"退出观战").x==330)
local candidates=PSSCandidates
PSSCandidates=function() return {} end
PSSView.state("@one",true,true,"6:3","","")
find(root,"生物与船").click()
PSSCandidates=candidates
checkBar(root.children[#root.children])
find(root,"重新查找").click()
find(root,"兔子 左 1").click()
assert(picked==1 and scans==3)
print("PASS stable exit, permission gating and empty nearby list refresh")
PSSView.state("")
print("PASS local shortcut switch, paged picks, slot exclusion and one scan per open")

-- Only the three visible native controls belong to the immersive overlay.
current=hud
local c=hud.controls
c.inv,c.status,c.craftingmenu,c.chat=W(),W(),W(),W()
c.craftingmenu:Hide()
local mouse={x=500,y=300}
TheSim={GetScreenSize=function() return 1000,600 end}
TheInput={GetScreenPosition=function() return mouse end}
sent=nil
PSSView.state("one",true,true)
local overlay=root.children[#root.children]
assert(c.inv:IsVisible() and c.status:IsVisible())
assert(not find(overlay,"精简界面"))
local enter=find(overlay,"电影模式")
enter.click()
assert(not c.inv:IsVisible() and not c.status:IsVisible() and c.chat:IsVisible())
assert(find(overlay,"标准界面").x==enter.x and find(overlay,"退出观战"))
overlay.inst.refresh()
assert(overlay:IsVisible() and find(overlay,"自由移动"))
PSSView.state("@two",true,true)
assert(find(overlay,"标准界面") and find(overlay,"恢复跟随"))
now=now+3.2
overlay.inst.refresh()
assert(not overlay:IsVisible())
mouse.y=599
blocked=true overlay.inst.refresh()
assert(not overlay:IsVisible())
blocked=false overlay.inst.refresh()
assert(overlay:IsVisible())
mouse.y=475 overlay.inst.refresh()
assert(overlay:IsVisible())
mouse.y=200 overlay.inst.refresh()
assert(not overlay:IsVisible())
TheInput=nil overlay.inst.refresh()
assert(overlay:IsVisible())
find(overlay,"标准界面").click()
assert(c.inv:IsVisible() and c.status:IsVisible() and not c.craftingmenu:IsVisible() and not sent)
find(overlay,"收起").click()
assert(c.inv:IsVisible() and find(overlay,"展开观战"))
find(overlay,"电影模式").click()
assert(not c.inv:IsVisible() and find(overlay,"展开观战"))
TheInput={GetScreenPosition=function() return mouse end}
overlay.inst.refresh()
assert(not overlay:IsVisible()) -- No repeated tutorial during this session.
TheInput.ControllerAttached=yes
overlay.inst.refresh()
assert(overlay:IsVisible())
TheInput=nil
find(overlay,"标准界面").click()
assert(c.inv:IsVisible() and find(overlay,"展开观战") and not sent)
find(overlay,"展开观战").click()
print("PASS two direct layout switches preserve manual toolbar collapse independently")
print("PASS immersive cycle, top edge reveal, menu focus, missing pointer and no extra RPC")

c.craftingmenu:Show()
find(overlay,"电影模式").click()
c.craftingshown=false
local replacement=W()
replacement:Hide()
c.status=replacement
PSSView.state("")
assert(c.inv:IsVisible() and not replacement:IsVisible() and not c.craftingmenu:IsVisible())
PSSView.state("two",true,true)
local nextBar=root.children[#root.children]
overlay.inst.refresh()
assert(find(nextBar,"电影模式") and c.inv:IsVisible())
find(nextBar,"电影模式").click()
local newroot=W()
c.top_root=newroot
PSSView.state("two",true,true)
assert(nextBar.killed and not c.inv:IsVisible())
PSSView.state("")
assert(c.inv:IsVisible() and not replacement:IsVisible())
print("PASS immersive exit, stale timer, replaced controls, native crafting toggle and rebuilt root")

PSSView.state("one",true,true)
local cinema=newroot.children[#newroot.children]
find(cinema,"电影模式").click()
commands.obpanel.localfn()
data.active=true
handlers.panel(data)
assert(find(current,"退出观战") and find(current,"自由观战"))
assert(hasLabel("正在跟随") and not find(current,"跟随"))
PSSView.state("two",true,true)
assert(find(current,"跟随") and not hasLabel("正在跟随"))
PSSView.state("one",true,true)
assert(hasLabel("正在跟随"))
print("PASS current teammate marked without duplicate follow and refreshed on target change")
find(current,"恢复标准界面").click()
assert(not find(current,"恢复标准界面") and c.inv:IsVisible())
current:Close()
assert(find(cinema,"电影模式"))
PSSView.state("")
print("PASS restore standard layout from the personal panel without leaving spectate")

c.status=W()
c.craftingmenu=W()
c.craftingshown=true
c.status.Hide=function() error("optional widget unavailable") end
PSSView.state("@",true,true)
local lastBar=newroot.children[#newroot.children]
find(lastBar,"电影模式").click()
assert(not c.inv:IsVisible() and not c.craftingmenu:IsVisible())
c.inv:Show()
lastBar.inst.refresh()
assert(not c.inv:IsVisible())
c.craftingandinventoryshown=false
PSSView.state("")
assert(not c.inv:IsVisible() and not c.craftingmenu:IsVisible())
print("PASS optional widget failure, refreshed inventory and native inventory suppression")

-- Pull only while the viewer has deliberately expanded a permitted card.
c.craftingandinventoryshown=true
c.status=W()
PSSView.state("one",true,true,"A","","","off")
local stats=newroot.children[#newroot.children]
assert(not find(stats,"目标状态"))
PSSView.state("one",true,true,"B","","","full")
sent=nil
stats.inst.refresh()
assert(not sent)
find(stats,"目标状态").click()
assert(sent[2]=="vitals" and sent[3]=="B")
local shade
for _,v in ipairs(stats.children) do
    if v.tint then shade=v end
    assert(v.y>=-42)
    if v.y==-42 and v.text then assert(math.abs(v.x)>=222) end
end
checkBar(stats)
assert(shade and shade.width==330 and shade.clickable==false and shade.tint[4]<1)
assert(find(stats,"退出观战").x==330 and find(stats,"收起状态").x==222)
print("PASS two-row target readout with non-interactive shade and clear action lanes")
local firstSeq=sent[4]
handlers.vitals("B",firstSeq,72,33,51)
local function currentCard()
    for _,child in ipairs(stats.children) do if child.cells then return child end end
end
local cells=currentCard().cells
assert(#cells==3 and cells[1].value.str=="72%" and cells[2].value.str=="33%" and cells[3].value.str=="51%")
assert(not cells[1].icon.clickable and not cells[1].value.clickable)
local function sample(hp)
    now=now+1.1
    stats.inst.refresh()
    handlers.vitals("B",sent[4],hp,10,0)
end
sample(30)
assert(cells[1].value.str=="! 30%" and cells[1].value.colour[2]<.5 and cells[2].value.str=="10%")
sample(31)
assert(cells[1].value.str=="31%" and cells[1].value.colour[2]>.9)
sample(-1)
assert(cells[1].value.str=="—")
print("PASS native icon slots, non-colour warning, recovery and missing health")
PSSView.state("two",true,true,"C","","","health")
handlers.vitals("B",firstSeq,72,33,51)
cells=currentCard().cells
assert(#cells==1 and cells[1].value.hidden and cells[1].icon.x==-31)
handlers.vitals("C",sent[4],47,88,99)
assert(cells[1].value.str=="47%" and not cells[1].value.hidden)
sent=nil
blocked=true now=now+3 stats.inst.refresh()
assert(not sent)
blocked=false stats.inst.refresh()
assert(currentCard().str=="暂无数据" and cells[1].icon.hidden and cells[1].value.hidden and sent[2]=="vitals")
find(stats,"电影模式").click()
sent=nil now=now+4 stats.inst.refresh()
assert(not sent and not find(stats,"目标状态"))
PSSView.state("@two",true,true,"D","","","full")
find(stats,"标准界面").click()
assert(not sent and not find(stats,"目标状态"))
PSSView.state("")
handlers.vitals("C",firstSeq,99,99,99)
assert(not sent)
print("PASS opt-in target stats, stale reply isolation, expiry, movie and free-camera silence")

PSSView.state("one",true,true,"E","","","health")
stats=newroot.children[#newroot.children]
find(stats,"目标状态").click()
local pending=sent[4]
handlers.vitals("E",pending,25)
assert(currentCard().cells[1].value.str=="! 25%")
PSSView.state("one",true,true,"E","","","off")
sent=nil
handlers.vitals("E",pending,25)
now=now+3 stats.inst.refresh()
assert(not currentCard() and not find(stats,"目标状态") and not sent)
PSSView.state("one",true,true,"E","","","full")
assert(find(stats,"目标状态") and not currentCard())
PSSView.state("")
print("PASS revoking visible target stats clears the warning and requires a fresh opt-in")

-- Docking is local. A late disk read cannot undo a more recent drag.
local saved,loadDock,down=nil,nil,false
TheSim.GetPersistentString=function(_,key,cb) loadDock=cb end
TheSim.SetPersistentString=function(_,key,value) saved=value end
TheInput={GetScreenPosition=function() return mouse end,IsMouseDown=function() return down end}
MOUSEBUTTON_LEFT=1000
local scale=1
function W:GetWorldScale() error("UITransform has no GetWorldScale") end
function W:GetScale() return {y=scale} end
dofile("server/panel.lua")
PSSView.state("one",true,true)
local dock=newroot.children[#newroot.children]
local grip=find(dock,"移位")
sent=nil
mouse.y=570 down=true grip.down()
mouse.y=565 down=false dock.inst.refresh()
assert(not saved and dock.y==-33)
mouse.y=570 down=true grip.down()
mouse.y=100 dock.inst.refresh()
down=false dock.inst.refresh()
assert(saved=="bottom" and dock.y==-400 and not sent)
local edgeY,alpha=150,1
local line={history_index=1,GetWorldPosition=function() return {y=edgeY} end,GetScale=W.GetScale}
c.networkchatqueue={widget_rows={line},IsVisible=yes,CalculateChatAlpha=function() return alpha end}
dock.inst.refresh()
assert(dock.y==-400 and saved=="bottom")
edgeY=300 dock.inst.refresh()
assert(dock.y==-400 and saved=="bottom")
alpha=0 dock.inst.refresh()
assert(dock.y==-400)
alpha=1
for _,size in ipairs({{1280,720,.925},{1920,1080,1.2},{1024,768,1.1}}) do
    TheSim.GetScreenSize=function() return size[1],size[2] end
    scale=size[3] edgeY=size[2]*.20 dock.inst.refresh()
    assert(dock.y==200-size[2]/scale and saved=="bottom")
end
TheSim.GetScreenSize=function() return 1000,600 end
scale=1
line.GetWorldPosition=function() error("stale chat row") end
dock.inst.refresh()
assert(dock.y==-400 and not sent)
c.networkchatqueue=nil
print("PASS bottom dock stays fixed through chat bursts, fades and UI scaling")
loadDock(true,"top")
c.epichealthbar=W()
dock.inst.refresh()
assert(dock.y==-400)
scale=2 dock.inst.refresh()
assert(dock.y==-133)
scale=1 dock.inst.refresh()
assert(dock.y==-400)
find(dock,"电影模式").click()
dock.inst.refresh()
assert(dock.y==-133 and not find(dock,"移位"))
find(dock,"标准界面").click()
dock.inst.refresh()
assert(dock.y==-400)
PSSView.state("")
PSSView.state("two",true,true)
dock=newroot.children[#newroot.children]
assert(dock.y==-400)
commands.obpanel.localfn()
handlers.panel(data)
find(current,"恢复顶部").click()
current:Close()
dock.inst.refresh()
assert(saved=="top" and dock.y==-133)
c.epichealthbar=nil dock.inst.refresh()
assert(dock.y==-33)
PSSView.state("")
print("PASS dock threshold, delayed preference, scale fallback, boss, cinema, re-entry and reset")

dofile("server/panel.lua")
PSSView.state("@two",true,true,"new:1","100")
loadDock(true,"bottom")
dock=newroot.children[#newroot.children]
dock.inst.refresh()
assert(dock.y==-400)
find(dock,"机位").click()
dock.inst.refresh()
assert(dock.y==-314)
find(dock,"收起机位").click()
dock.inst.refresh()
mouse.y=200 down=true find(dock,"移位").down()
mouse.y=530 dock:OnUpdate()
assert(dock.y==-70)
blocked=true dock:OnUpdate()
assert(dock.y==-400 and saved=="top")
blocked=false
mouse.y=200 find(dock,"移位").down()
mouse.y=530 dock:OnUpdate()
PSSView.state("")
down=false dock:OnUpdate()
assert(saved=="top" and dock.killed)
print("PASS persisted dock, bookmark clearance and drag cancellation on focus loss or exit")

PSSView.state("one",true,true)
dock=newroot.children[#newroot.children]
grip=find(dock,"移位")
grip.click()
dock.inst.refresh()
assert(dock.y==-33 and saved=="top")
grip.click()
dock.inst.refresh()
assert(dock.y==-400 and saved=="bottom")
PSSView.state("")
print("PASS local dock toggle without dragging or a keyboard binding")

-- Personal list preferences must never change the server roster or target by name.
local prefRead,prefWrite
TheSim.GetPersistentString=function(_,k,cb)
    if k=="pure_spectator_favourites_v1" then prefRead=cb end
end
TheSim.SetPersistentString=function(_,k,v)
    assert(k=="pure_spectator_favourites_v1")
    prefWrite=v
end
local aliases={p1="Twin",p2="Twin",p7="兔子[ABC%"}
TheNet.GetClientTableForUser=function(_,id) return {name=aliases[id] or id} end
package.loaded["screens/redux/inputdialog"]=function(_,buttons)
    return {accept=buttons[1].cb,cancel=buttons[2].cb,OverrideText=function(self,s) self.input=s end,GetActualString=function(self) return self.input end}
end
dofile("server/panel.lua")
local function roster(n,can)
    local rows={}
    for i=1,n do rows[i]={id="p"..i,available=true} end
    return {rank=0,can=can~=false,rules=PSSPolicy.rules,version=1,rows=rows}
end
local function personal(n)
    commands.obpanel.localfn()
    handlers.panel(roster(n))
    sent=nil
end
do
    commands.obpanel.localfn()
    local r=roster(8)
    r.rank=1
    handlers.panel(r)
    find(current,"权限管理").click()
    find(current,">").click()
    assert(current.offset==5)
    current.selected="p6"
    handlers.panel(roster(8))
    assert(current.page==1 and current.offset==0 and current.selected==nil)
    assert(find(current,">") and not find(current,"<"))
    find(current,"跟随").click()
    assert(sent[3]=="p1")
    print("PASS demotion resets management pagination and selection")
end
personal(6)
assert(not find(current,"搜索"))
local stale=find(current,"跟随")
find(current,"收藏").click()
assert(not sent and not prefWrite)
prefRead(true,"p6\np6\np8")
assert(prefWrite=="p1\np6\np8")
stale.click()
assert(not sent and current~=hud)
find(current,"跟随").click()
assert(sent[3]=="p1")
PSSView.state("p5",true,true)
PSSView.state("p4",true,true)
PSSView.state("@p3",true,true)
PSSView.state("")
aliases.p1="Renamed"
personal(7)
assert(find(current,"已收藏") and find(current,"搜索"))
find(current,"已收藏").click()
assert(prefWrite=="p6\np8" and not sent)
find(current,"跟随").click()
assert(sent[3]=="p1")
personal(7)
find(current,"跟随").click()
assert(sent[3]=="p6")
personal(5)
find(current,"跟随").click()
assert(sent[3]=="p4")
print("PASS local pins, late load, duplicate names, rename, recent confirmed follows and frozen order")
personal(7)
find(current,"搜索").click()
current.input="  兔子[abc% "
handlers.panel(roster(8))
current.accept()
assert(not sent and find(current,"清除搜索") and not find(current,">"))
local watch=find(current,"跟随")
handlers.panel(roster(6))
watch.click()
assert(not sent and not find(current,"跟随"))
find(current,"清除搜索").click()
assert(find(current,"跟随") and not find(current,"搜索"))
handlers.panel(roster(7))
find(current,"搜索").click()
current.cancel()
find(current,"搜索").click()
current.input="[abc%"
current.accept()
find(current,"跟随").click()
assert(sent[3]=="p7")
personal(7)
watch=find(current,"跟随")
handlers.panel(roster(7,false))
watch.click()
assert(not sent and not find(current,"跟随") and not find(current,"收藏"))
current:Close()
print("PASS literal multilingual search across refresh, cancel, disconnect and permission loss")
local stored=prefWrite
TheSim.GetPersistentString=function(_,k,cb) cb(true,stored) end
dofile("server/panel.lua")
personal(7)
assert(find(current,"已收藏"))
find(current,"跟随").click()
assert(sent[3]=="p6")
personal(5)
find(current,"跟随").click()
assert(sent[3]=="p1")
print("PASS persisted pins reload without carrying recent follows into the new world")

local function summaryIs(text)
    for _,child in ipairs(current.body.children) do
        if child.x==-225 and child.y==207 and child.str==text then return true end
    end
end
personal(8)
assert(summaryIs("8 人 · 1/2"))
find(current,">").click()
assert(summaryIs("8 人 · 2/2") and not find(current,">"))
handlers.panel(roster(6))
assert(current.offset==0 and not find(current,"<") and not find(current,">"))
handlers.panel(roster(7))
find(current,"搜索").click()
current.input="Twin"
current.accept()
assert(summaryIs("匹配 1 人") and not find(current,"<"))
handlers.panel(roster(1))
assert(summaryIs("匹配 0 人") and find(current,"清除搜索"))
find(current,"清除搜索").click()
assert(not summaryIs("匹配 0 人") and find(current,"跟随"))
current:Close()
print("PASS roster count, final page clamping and empty result recovery after departures")
do
    local function checkGrid(n)
        local portraits,actions={},{}
        for _,child in ipairs(current.body.children) do
            if child.scale==.92 then portraits[#portraits+1]=child end
            if child.text and child.text.str=="跟随" then actions[#actions+1]=child end
        end
        assert(#portraits==n and #actions==n)
        for i,w in ipairs(portraits) do
            assert(actions[i].x==w.x+84 and actions[i].y==w.y-28)
            assert(w.y==(n<=3 and -28 or (i<=3 and 28 or -88)))
            if i%3~=1 then assert(w.x-portraits[i-1].x==268) end
        end
        local first=n<=3 and 1 or 4
        assert(portraits[first].x+portraits[n].x==-180)
        return actions
    end
    for n=1,6 do
        personal(n)
        checkGrid(n)
        assert(not find(current,">"))
        current:Close()
    end
    personal(14)
    local old=checkGrid(6)[6]
    find(current,">").click()
    old.click()
    assert(not sent and summaryIs("14 人 · 2/3"))
    checkGrid(6)
    find(current,">").click()
    assert(summaryIs("14 人 · 3/3"))
    checkGrid(2)[2].click()
    assert(sent[2]=="watch" and sent[3]=="p14")
end
print("PASS six-player roster, centred partial rows, stale actions and final-page target")

personal(8)
assert(not find(current,"我的观战") and not find(current,"观战管理"))
assert(find(current,"跟随").hitWidth>find(current,"收藏").hitWidth)
find(current,"搜索").click()
current.input="兔子[AbC%"
current.accept()
local filter=find(current,"搜：兔子[AbC%")
assert(filter and find(current,"清除搜索"))
filter.click()
assert(current.input=="兔子[AbC%")
current.input="Twin"
current.cancel()
assert(find(current,"搜：兔子[AbC%"))
find(current,"搜：兔子[AbC%").click()
current.input="Twin"
current.accept()
assert(find(current,"搜：Twin") and not sent)
local staff=roster(8)
staff.rank=1
handlers.panel(staff)
assert(find(current,"我的观战") and find(current,"权限管理") and not find(current,"服务器设置"))
find(current,"组合键 关").click()
handlers.panel(roster(8,false))
find(current,"组合键 开").click()
assert(not enabled and not find(current,"组合键 关") and not find(current,"跟随"))
current:Close()
print("PASS direct ordinary roster, staff tabs and editable search without extra requests")

for _,id in ipairs({"p1","@p1","@"}) do
    for _,flags in ipairs({{false,false},{true,false},{true,true}}) do
        PSSView.state(id,flags[1],flags[2],"stamp","111","","full")
        local w=newroot.children[#newroot.children]
        checkBar(w)
        if find(w,"目标状态") then find(w,"目标状态").click() checkBar(w) end
        if flags[2] then
            find(w,"生物与船").click()
            checkBar(w)
            assert(not find(w,"收起状态") and not find(w,"附近目标"))
            find(w,"兔子 左 1").click()
            assert(picked==1)
            checkBar(w)
            if id=="p1" then assert(find(w,"收起状态")) end
        else
            assert(not find(w,"生物与船"))
        end
        PSSView.state("")
    end
end
print("PASS fixed exit, disjoint action hitboxes and nearest choice from a single picker")
do
    function W:GetScale() return {x=1,y=1} end
    W.StartUpdating,W.StopUpdating=noop,noop
    local speed=100
    PSSSpeed={read=function() return speed end,adjust=function(n) speed=n end}
    local level=80
    PSSNight.full=function() return night end
    PSSNight.brightness=function() return level end
    PSSNight.adjust=function(n) level=n end
    PSSView.state("@two",true,true,"7:1")
    local b=newroot.children[#newroot.children]
    find(b,"移位").click()
    local settingsButton=find(b,"设置")
    assert(settingsButton.idle[1]<.3 and settingsButton.ink[1]>.9)
    assert(settingsButton.hover[1]==1 and settingsButton.hoverInk[1]<.2)
    assert(not find(b,"恢复跟随").idle and not find(b,"退出观战").idle)
    assert(not find(b,"自由观战").idle and find(b,"机位").idle)
    settingsButton.click()
    local strips=0
    for _,w in ipairs(b.children) do
        if w.width==466 then assert(w.clickable==false) strips=strips+1 end
    end
    assert(strips==2)
    print("PASS spectator secondary contrast, primary actions and nonblocking slider backing")
    checkBar(b)
    b.inst.refresh() assert(b.y==-314)
    edgeY,alpha=150,1
    line.GetWorldPosition=function() return {y=edgeY} end
    c.networkchatqueue={widget_rows={line},IsVisible=yes,CalculateChatAlpha=function() return alpha end}
    b.inst.refresh() assert(b.y==-314)
    alpha=0 b.inst.refresh() assert(b.y==-314)
    c.networkchatqueue=nil
    print("PASS expanded settings stay fixed during chat and fade")
    assert(not find(b,"重置"))
    for _,w in ipairs(b.children) do
        if w.y==-126 and w.down then mouse.x=500 down=true w.down() down=false b:OnUpdate() end
    end
    assert(speed==55)
    find(b,"全速").click() assert(speed==100)
    find(b,"夜视").click()
    local track
    for _,w in ipairs(b.children) do if w.y==-84 and w.down then track=w end end
    mouse.x=400 down=true track.down()
    assert(level==20)
    mouse.x=600 b:OnUpdate() assert(level==100)
    down=false b:OnUpdate()
    find(b,"重置").click() assert(level==80)
    find(b,"关闭").click() assert(not find(b,"重置"))
    PSSView.state("")
    print("PASS folded brightness drag, reset and native mode")
    PSSView.state("two",false,false,"8:1")
    b=newroot.children[#newroot.children]
    find(b,"设置").click()
    assert(not find(b,"全速") and find(b,"重置"))
    for _,w in ipairs(b.children) do assert(w.y~=-126 or not w.down) end
    PSSView.state("two",true,false,"8:2")
    find(b,"设置").click()
    assert(find(b,"全速"))
    PSSView.state("")
    print("PASS movement slider follows host permission")
end

do
    PSSView.state("two",true,true,"9:1","","","full")
    local b=newroot.children[#newroot.children]
    find(b,"目标状态").click()
    local prior=sent
    find(b,PSSNight.label()).click()
    assert(sent==prior and find(b,PSSNight.label()))
    PSSView.state("@two",true,true,"9:2","","","full")
    find(b,"设置").click()
    assert(find(b,"全速"))
    PSSView.state("two",true,true,"9:3","","","full")
    assert(find(b,"收起状态"))
    PSSView.state("")
    print("PASS vision toggles preserve card and free movement exposes settings")
end

-- Native badges predict the next meter value locally between server updates.
for _,name in ipairs({"widgets/werebadge","widgets/wandaagebadge"}) do
    local function badge(owner)
        local w={owner=owner,value=0}
        function w:OnUpdate(dt) self.value=self.value+dt end
        if hooks[name] then hooks[name](w) end
        return w
    end
    PSSView.state("")
    local mine,other=badge(ThePlayer),badge({})
    mine:OnUpdate(1)
    PSSView.state("two",true,true,"10:1")
    mine:OnUpdate(2)
    other:OnUpdate(2)
    local rebuilt=badge(ThePlayer)
    PSSView.state("@two",true,true,"10:2")
    rebuilt:OnUpdate(3)
    assert(mine.value==1 and other.value==2 and rebuilt.value==0,name)
    PSSView.state("")
    rebuilt:OnUpdate(1)
    assert(rebuilt.value==1)
end
print("PASS character meter prediction stops only for the local observer and resumes on exit")

do
    local function goose(owner)
        local arrow={plays=0}
        function arrow:GetAnimState() return self end
        function arrow:PlayAnimation(anim)
            self.plays=self.plays+1
            self.anim=anim
        end
        local w={owner=owner,sanityarrow=arrow,rate=-6}
        function w:UpdateArrow()
            local nextAnim=self.rate<0 and "drain" or "neutral"
            if self.arrowdir~=nextAnim then
                self.arrowdir=nextAnim
                self.sanityarrow:PlayAnimation(nextAnim,true)
            end
        end
        function w:OnUpdate() self:UpdateArrow() end
        hooks["widgets/werebadge"](w)
        w:OnUpdate(1)
        return w
    end
    local own,other=goose(ThePlayer),goose({})
    assert(own.sanityarrow.anim=="drain")
    PSSView.state("@",true,true,"11:1")
    own:OnUpdate(1)
    other:OnUpdate(1)
    assert(own.sanityarrow.anim=="neutral" and other.sanityarrow.anim=="drain",
        "a frozen form must not show a drain arrow")
    own:UpdateArrow()
    own:OnUpdate(1)
    assert(own.sanityarrow.plays==2 and own.rate==-6,"do not restart the animation or edit the rate")
    local rebuilt=goose(ThePlayer)
    assert(rebuilt.sanityarrow.anim=="neutral")
    PSSView.state("")
    own:OnUpdate(1)
    rebuilt:OnUpdate(1)
    assert(own.sanityarrow.anim=="drain" and rebuilt.sanityarrow.anim=="drain")
    print("PASS Woodie's drain arrow reflects the local spectator pause and returns to native control")
end
