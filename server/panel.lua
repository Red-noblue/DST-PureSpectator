local G, ns = GLOBAL, "PureSpectatorServer"
local panel, bar, collapsed, active, mode, target, allowRoam, allowJump
local open,viewStamp,slots,showMarks,creature
AddUserCommand("obpanel",{
    prettyname="观战面板",desc="打开当前分片观战面板",permission=G.COMMAND_PERMISSION.USER,
    slash=true,servermenu=false,usermenu=false,params={},
    localfn=function() if open then open() end end,
})
local function send(method,...)
    SendModRPCToServer(GetModRPC(ns,method),...)
end
AddClientModRPCHandler(ns,"panel",function(payload)
    if panel then panel:Receive(G.json.decode(payload)) end
end)
local card,scope,expanded,nextRead,expires
local sequence=0
local function visibleCard()
    return card and bar and active and active==G.ThePlayer and bar.inst:IsValid()
        and bar:IsVisible() and card.inst:IsValid() and PSSInputReady()
end
local function pct(value)
    return G.type(value)=="number" and value>=0 and value<=100 and value.."%" or "—"
end
local normal,warning={1,.94,.78,1},{1,.48,.39,1}
local function renderVitals(hp,hunger,sanity)
    local values={hp,hunger,sanity}
    card:SetString("")
    for i,cell in G.ipairs(card.cells) do
        local v=values[i]
        local low=i==1 and G.type(v)=="number" and v>=0 and v<=30
        cell.icon:Show()
        cell.value:Show()
        cell.value:SetColour(G.unpack(low and warning or normal))
        cell.value:SetString((low and "! " or "")..pct(v))
    end
end
AddClientModRPCHandler(ns,"vitals",function(stamp,seq,hp,hunger,sanity)
    if stamp~=viewStamp or seq~=sequence or not nextRead or G.GetTime()>nextRead+1
        or not visibleCard() then return end
    renderVitals(hp,hunger,sanity)
    expires=G.GetTime()+2
end)
local function refreshCard()
    if not card then return end
    local now=G.GetTime()
    if expires and now>=expires then
        for _,cell in G.ipairs(card.cells) do
            cell.icon:Hide()
            cell.value:Hide()
        end
        card:SetString("暂无数据")
        expires=nil
    end
    if (not nextRead or now>=nextRead) and visibleCard() then
        sequence=sequence+1
        nextRead=now+1
        send("panel","vitals",viewStamp,sequence)
    end
end
if G.TheNet:IsDedicated() then return end

-- The two native badges extrapolate between network updates. Keep drawing
-- the authoritative value, but advance no local time while watching.
local function frozenBadge(badge)
    return active and active==G.ThePlayer and badge.owner==active
end

local function pausePrediction(badge)
    local update=badge.OnUpdate
    if not update then return end
    badge.OnUpdate=function(self,dt,...)
        if frozenBadge(self) then dt=0 end
        return update(self,dt,...)
    end
end
AddClassPostConstruct("widgets/werebadge",function(badge)
    pausePrediction(badge)
    -- The native arrow reads the drain rate independently of the meter.
    -- Leave that rate intact so the next normal update can show it again.
    local updateArrow=badge.UpdateArrow
    if not updateArrow then return end
    badge.UpdateArrow=function(self,...)
        if not frozenBadge(self) or not (self.sanityarrow and self.sanityarrow.GetAnimState) then
            return updateArrow(self,...)
        end
        if self.arrowdir~="neutral" then
            self.sanityarrow:GetAnimState():PlayAnimation("neutral",true)
            self.arrowdir="neutral"
        end
    end
end)
AddClassPostConstruct("widgets/wandaagebadge",pausePrediction)

local Widget = G.require("widgets/widget")
local Screen = G.require("widgets/screen")
local Image = G.require("widgets/image")
local Text = G.require("widgets/text")
local Badge = G.require("widgets/playerbadge")
local T = G.require("widgets/redux/templates")
local Popup = G.require("screens/redux/popupdialog")
local gold={1,.82,.37,1}
local function add(root,w,x,y)
    root:AddChild(w)
    w:SetPosition(x,y)
    return w
end
local function label(root,str,x,y,size,width,colour)
    local w=add(root,Text(G.UIFONT,size,str),x,y)
    if colour then w:SetColour(G.unpack(colour)) end
    if width then w:SetTruncatedString(str,width,nil,true) end
    return w
end
local function button(root,str,x,y,width,fn,height,icon)
    return add(root,T.StandardButton(fn,str,{width,height or 48},icon),x,y)
end
-- Secondary controls use the native focus handling and hit areas.
local function secondary(...)
    local b=button(...)
    b:SetImageNormalColour(.19,.20,.21,.94)
    b:SetTextColour(1,.95,.81,1)
    b:SetImageFocusColour(1,1,1,1)
    b:SetTextFocusColour(.10,.07,.03,1)
    return b
end

local layout,peek,setLayout="standard",false,nil
-- Store a dock, never screen pixels. Only the local client reads this key.
local dockKey="pure_spectator_dock_v1"
local bottom,loaded,chosen,drag=false,false,false,nil
local function loadDock()
    if loaded then return end
    loaded=true
    if G.TheSim and G.TheSim.GetPersistentString then
        G.pcall(G.TheSim.GetPersistentString,G.TheSim,dockKey,function(ok,value)
            if ok and not chosen then bottom=value=="bottom" end
        end)
    end
end
local function chooseDock(value)
    chosen,bottom=true,value
    if G.TheSim and G.TheSim.SetPersistentString then
        G.pcall(G.TheSim.SetPersistentString,G.TheSim,dockKey,value and "bottom" or "top",false)
    end
end
local function cancelDrag()
    if drag and drag.widget.StopUpdating and drag.widget.inst:IsValid() then
        drag.widget:StopUpdating()
    end
    drag=nil
end
local function client(id)
    return id and id~="" and G.TheNet:GetClientTableForUser(id) or nil
end
local function name(id)
    local v=client(id)
    return v and v.name or "未知玩家"
end
local function badge(root,id,x,y,scale)
    local v=client(id) or {}
    local w=add(root,Badge(v.prefab or "",v.colour or {1,1,1,1},false,v.userflags or 0),x,y)
    w:Set(v.prefab or "",v.colour or {1,1,1,1},false,v.userflags or 0,v.base_skin)
    w:SetScale(scale)
end
local function ask(title,body,accept)
    local popup
    local function close() G.TheFrontEnd:PopScreen(popup) end
    popup=Popup(title,body,{{text="确定",cb=function() close() accept() end},{text="取消",cb=close}})
    G.TheFrontEnd:PushScreen(popup)
end

local tabs={"我的观战","观战管理","权限管理","服务器设置"}
local fields=PSSPolicy.fields
local titles={"观战准入","自由移动","海上观战","传送至目标","移动速度","观战人数上限","通知被观战者","目标状态"}
local values={off="关闭",health="仅生命",full="生命、饥饿、理智",all="所有玩家",grant="授权玩家",admin="管理员",[true]="开启",[false]="关闭",[0]="不限制"}
local roles={[2]="原生管理员",[1]="观战管理员",temp="临时授权",long="长期授权",none="未授权"}
local function role(row)
    return roles[row.rank] or roles[row.grant]
end
local function copy(t)
    local r={}
    for k,v in G.pairs(t) do r[k]=v end
    return r
end
local Panel=G.Class(Screen,function(self)
    Screen._ctor(self,"PureSpectatorPanel")
    self:AddChild(T.BackgroundTint(.55))
    self.root=self:AddChild(T.ScreenRoot())
    -- NineSlice:SetScale only resizes the trim. Resize the center separately.
    local scale=5/6
    local window=add(self.root,T.CurlyWindow(940*scale,510*scale),0,-14*scale)
    window:SetScale(.94*scale)
    -- The native title is parented to the upper ornament. Keep it independent
    -- so the scaled crown cannot leave a strip above the heading.
    if window.top_crown_fg then window.top_crown_fg:Hide() end
    if window.top_crown_bg then window.top_crown_bg:Hide() end
    self.heading=add(self.root,Text(G.HEADERFONT or G.UIFONT,32,"观战面板"),0,218)
    self.heading:SetColour(1,.96,.85,1)
    self.body=add(self.root,Widget("PSSBody"),0,0)
    self.page,self.offset,self.refresh=1,0,2
    self.closeButton=button(self.root,"×",395,200,48,function() self:Close() end)
    self.default_focus=self.closeButton
    label(self.body,"正在查找队友…",0,0,26)
end)
function Panel:Close()
    if G.TheFrontEnd:GetActiveScreen()==self then G.TheFrontEnd:PopScreen(self) end
end
function Panel:OnDestroy()
    if panel==self then
        panel=nil
        if self.data and self.data.receipt and G.ThePlayer and G.ThePlayer:IsValid() then
            send("panel","close",self.data.receipt)
        end
    end
    Screen.OnDestroy(self)
end
function Panel:OnControl(control,down)
    if Screen.OnControl(self,control,down) then return true end
    if control==G.CONTROL_CANCEL or control==G.CONTROL_PAUSE then
        if not down then self:Close() end
        return true
    end
    return false
end
function Panel:OnUpdate(dt)
    self.refresh=self.refresh-dt
    local timed=self.clocks and self.clocks[1]
    if (timed or self.refresh<=0) and G.TheFrontEnd:GetActiveScreen()~=self then return true end
    if self.refresh<=0 then
        self.refresh=2
        send("panel","read",not self.saving and self.data and self.data.receipt or "")
    end
    if timed then
        local seconds=G.math.floor(G.GetTime()-self.clockBase)
        if self.clockSecond==seconds then return true end
        self.clockSecond=seconds
        for _,c in G.ipairs(self.clocks) do
            local t=c.elapsed+seconds
            c.text:SetString(G.string.format("%02d:%02d",G.math.floor(t/60),t%60))
        end
    end
    return true
end
function Panel:Receive(data)
    local old=self.data
    local changed=not PSSPolicy.samePanel(old,data)
    -- A tab can open seconds after the reply, or be rebuilt without a new RPC.
    self.receivedAt=G.GetTime()
    self.data=data
    if not changed and not self.saving then return end
    if self.saving or data.rank<2 then self.draft=nil end
    self.saving=nil
    if self.page>(data.rank==2 and 4 or data.rank==1 and 3 or 1) then
        self.page,self.offset,self.selected=1,0,nil
    end
    self:Draw()
end
function Panel:Act(op,id)
    self:Close()
    send("request",op,id or "")
end
function Panel:Pages(list,size)
    local n=#list
    self.offset=G.math.min(self.offset,G.math.floor(G.math.max(0,n-1)/size)*size)
    for _,step in G.ipairs({-1,1}) do
        local nextIndex=self.offset+step*size
        if nextIndex>=0 and nextIndex<n then
            button(self.body,step<0 and "<" or ">",step*395,-211,48,function()
                self.offset=nextIndex
                self.selected=nil
                self:Draw()
            end,38)
        end
    end
    return self.offset+1,G.math.min(n,self.offset+size)
end
-- Client-only preferences. Keep IDs, never names or a copy of the roster.
local favourites,recent={},{}
local prefKey="pure_spectator_favourites_v1"
local prefLoaded,prefPending=false,{}
local function indexOf(ids,id)
    for i,v in G.ipairs(ids) do if v==id then return i end end
end
local function remember(ids,id,limit)
    local i=indexOf(ids,id)
    if i then G.table.remove(ids,i) end
    G.table.insert(ids,1,id)
    if #ids>limit then G.table.remove(ids) end
end
local function setFavourite(id,enabled)
    local i=indexOf(favourites,id)
    if enabled then remember(favourites,id,32)
    elseif i then G.table.remove(favourites,i) end
end
local function saveFavourites()
    if G.TheSim and G.TheSim.SetPersistentString then
        G.pcall(G.TheSim.SetPersistentString,G.TheSim,prefKey,G.table.concat(favourites,"\n"),false)
    end
end
local function loadFavourites()
    if prefLoaded then return end
    prefLoaded=true
    local function finish(ok,value)
        if not prefPending then return end
        favourites={}
        if ok and G.type(value)=="string" and #value<=4096 then
            for id in G.string.gmatch(value,"[^\r\n]+") do
                if #favourites>=32 then break end
                if #id<=96 and not indexOf(favourites,id) then favourites[#favourites+1]=id end
            end
        end
        local dirty=#prefPending>0
        for _,change in G.ipairs(prefPending) do setFavourite(change.id,change.enabled) end
        prefPending=nil
        if dirty then saveFavourites() end
        if panel and panel.data and panel.page==1 then panel:Draw() end
    end
    if not (G.TheSim and G.TheSim.GetPersistentString and
        G.pcall(G.TheSim.GetPersistentString,G.TheSim,prefKey,finish)) then finish(false) end
end

function Panel:Search()
    local dialog
    local function close() G.TheFrontEnd:PopScreen(dialog) end
    dialog=G.require("screens/redux/inputdialog")("按玩家名称搜索",{
        {text="搜索",cb=function()
            local query=G.string.match(dialog:GetActualString(),"^%s*(.-)%s*$")
            close()
            if panel==self then
                self.query,self.offset=query~="" and query or nil,0
                self:Draw()
            end
        end},
        {text="取消",cb=close},
    },true,true)
    if self.query then dialog:OverrideText(self.query) end
    G.TheFrontEnd:PushScreen(dialog)
end

local rosterColumns=3
local rosterPageSize=rosterColumns*2
local names={boat="木船",rabbit="兔子",chester="切斯特",glommer="格罗姆",beefalo="牛",dragonfly="龙蝇"}
local function viewTitle()
    if creature then return "跟拍 · "..(names[creature] or "生物") end
    if mode=="free" then return "自由观战" end
    local player=client(target)
    return player and player.name and "跟随 · "..player.name or "跟随中"
end
function Panel:Personal()
    local b,d=self.body,self.data
    if PSSShortcuts and (d.can or PSSShortcuts.enabled()) then
        secondary(b,PSSShortcuts.enabled() and "组合键 开" or "组合键 关",285,105,150,function()
            PSSShortcuts.toggle()
            self:Draw()
        end,32):SetHoverText("仅本次世界。Shift + ↑ 开关，← → 切人，空格恢复，F 选目标。可能与其他模组冲突。")
    end
    if not d.can then
        label(b,d.rules.access=="admin" and "本房间仅管理员可观战" or "请联系管理员开通观战权限",0,14,28,660,gold)
        if d.active then
            button(b,"退出观战",0,-188,210,function() self:Act("exit") end)
        end
        return
    end
    -- Freeze existing ranks until the panel closes. Append newcomers.
    local byId,list,count={},{},0
    for _,r in G.ipairs(d.rows) do
        if r.available then byId[r.id]=r count=count+1 end
    end
    local order={}
    local query=self.query and G.string.lower(self.query)
    local function append(id)
        local row=byId[id]
        if not row then return end
        byId[id]=nil
        order[#order+1]=id
        if not query or G.string.find(G.string.lower(name(id)),query,1,true) then
            list[#list+1]=row
        end
    end
    if self.order then
        for _,id in G.ipairs(self.order) do append(id) end
    else
        for _,id in G.ipairs(favourites) do append(id) end
        for _,id in G.ipairs(recent) do append(id) end
    end
    for _,r in G.ipairs(d.rows) do append(r.id) end
    self.order=order
    if self.query then
        local edit=button(b,"",178,207,152,function() self:Search() end,34)
        edit.text:SetTruncatedString("搜："..self.query,124,nil,true)
        edit:SetHoverText("点击修改搜索词")
        button(b,"清除搜索",310,207,106,function()
            self.query,self.offset=nil,0
            self:Draw()
        end,34)
    elseif count>rosterPageSize then
        button(b,"搜索",274,207,112,function() self:Search() end,34)
    end
    local status=d.active and viewTitle() or #list>0 and "选择一位队友开始观战" or "我的观战"
    label(b,status,0,105,26,390,gold)
    if bottom and d.active then
        secondary(b,"恢复顶部",-310,105,144,function()
            cancelDrag()
            chooseDock(false)
            self:Draw()
        end,36):SetHoverText("恢复观战操作栏的默认位置")
    end
    local drawId=self.drawId
    local first,last=self:Pages(list,rosterPageSize)
    if #list>rosterPageSize or self.query then
        local pages=G.math.max(1,G.math.ceil(#list/rosterPageSize))
        local page=G.math.floor(self.offset/rosterPageSize)+1
        local summary=self.query and ("匹配 "..#list.." 人") or (#list.." 人")
        if pages>1 then summary=summary.." · "..page.."/"..pages end
        label(b,summary,-225,207,20,136,gold)
    end
    if #list==0 and self.query then label(b,"没有匹配的玩家",0,5,25)
    elseif #list==0 then
        label(b,d.cave and "洞穴里暂时没有可跟随的队友" or "地表暂时没有可跟随的队友",0,12,25,630)
        if not d.active then
            label(b,d.rules.roam and "也可以点下方的「自由观战」，自己移动镜头"
                or "队友需要和你同在地表或同在洞穴",0,-34,22,650,gold)
        end
    end
    for i=first,last do
        local id=list[i].id
        -- Centre each row independently, including a short final page.
        local col=(i-first)%rosterColumns
        local rowSize=G.math.min(rosterColumns,last-i+col+1)
        local x=(col-(rowSize-1)/2)*268
        local y=last-first<rosterColumns and -36 or (i-first<rosterColumns and 20 or -96)
        badge(b,id,x-90,y+8,.92)
        label(b,name(id),x+34,d.can and y+22 or y+8,24,166)
        if d.can then
            local pinned=indexOf(favourites,id)
            local function valid()
                return panel==self and self.page==1 and self.data.can and self.drawId==drawId
            end
            if d.active and mode=="follow" and target==id then
                label(b,"正在跟随",x-6,y-20,20,92,gold)
            else
                button(b,"跟随",x-6,y-20,92,function()
                    if valid() then self:Act("watch",id) end
                end,42):SetHoverText("跟随 "..name(id).."，退出观战后返回原位")
            end
            secondary(b,pinned and "已收藏" or "收藏",x+82,y-20,74,function()
                if not valid() or #id>96 or G.string.find(id,"[\r\n]") then return end
                setFavourite(id,not pinned)
                if prefPending then
                    prefPending[#prefPending+1]={id=id,enabled=not pinned}
                else
                    saveFavourites()
                end
                self:Draw()
            end,36):SetHoverText(pinned and "取消本机收藏" or "下次打开时置顶，最多收藏 32 人")
            if indexOf(recent,id) then label(b,"最近",x-90,y-35,18,54,gold) end
        end
    end
    local restore=d.active and active and layout~="standard"
    if restore then
        button(b,"恢复标准界面",0,-188,210,function()
            setLayout("standard")
            self:Draw()
        end)
    end
    if d.rules.roam and not (d.active and mode=="free") then
        button(b,"自由观战",restore and -230 or d.active and -125 or 0,-188,210,function() self:Act("free") end):SetHoverText("用移动键控制镜头，不跟随队友")
    end
    if d.active then button(b,"退出观战",restore and 230 or 125,-188,210,function() self:Act("exit") end) end
end
function Panel:Sessions()
    self.clockBase=self.receivedAt
    self.clockSecond=nil
    local list={}
    for _,r in G.ipairs(self.data.rows) do if r.serial then list[#list+1]=r end end
    local b=self.body
    label(b,"观战中 "..#list.." 人   ·   结束观战不会撤销权限",0,108,24,660,gold)
    if #list==0 then label(b,"暂无玩家观战",0,0,26) end
    local first,last=self:Pages(list,5)
    for i=first,last do
        local r=list[i]
        local y=54-(i-first)*56
        badge(b,r.id,-361,y,.65)
        label(b,name(r.id),-233,y,23,180)
        label(b,r.free and "自由移动" or "跟随 "..name(r.target),-25,y,23,210)
        self.clocks[#self.clocks+1]={elapsed=r.elapsed,text=label(b,"",152,y,22)}
        if self.data.rank>r.rank then
            button(b,"结束观战",300,y,158,function()
                ask("结束观战",name(r.id).." 将返回原位，保留观战权限。",function()
                    send("panel","stop",r.id,r.serial)
                end)
            end,42)
        end
    end
end
function Panel:Permissions()
    local b,d=self.body,self.data
    local first,last=self:Pages(d.rows,5)
    local selected
    for i=first,last do
        local r=d.rows[i]
        local y=86-(i-first)*61
        if self.selected==r.id then selected=r end
        badge(b,r.id,-380,y,.67)
        local btn=button(b,"",-242,y,202,function() self.selected=r.id self:Draw() end,46)
        btn.text:SetTruncatedString(name(r.id),174,24,true)
        if btn.text:GetString()~=name(r.id) then btn:SetHoverText(name(r.id)) end
        label(b,role(r),-69,y,21,126,self.selected==r.id and gold or nil)
    end
    if not selected then label(b,"选择左侧玩家",210,0,26) return end
    local r=selected
    label(b,name(r.id),210,99,27,340,gold)
    label(b,role(r),210,62,22)
    if d.rank<=r.rank then label(b,"不可管理此身份",210,-10,22) return end
    local function change(op,title,x,y,w,body)
        button(b,title,x,y,w,function()
            local function apply() send("panel",op,r.id,d.version) end
            if body then ask(title,name(r.id).." · "..body,apply) else apply() end
        end,46)
    end
    if r.rank==0 and d.rules.access=="grant" then
        if r.grant=="none" then
            change("temp","临时授权",117,12,166)
            label(b,"离线或换分片失效",117,-24,18)
        end
        if r.grant~="long" then
            change("long","长期授权",301,12,166,"授权保留至撤销")
        end
        if r.grant~="none" then
            change("revoke","撤销授权",210,-58,204,"同时结束当前观战")
        end
    elseif r.rank==0 then label(b,"当前准入 · "..values[d.rules.access],210,0,22) end
    if d.rank==2 then
        change(r.rank==1 and "demote" or "promote",r.rank==1 and "解除任命" or "任命观战管理员",
            210,-133,290,"仅变更本分片观战管理权限")
    end
end
function Panel:Settings()
    local b,d=self.body,self.data
    if not self.draft then
        self.draft,self.base=copy(d.rules),d.version
    end
    local draft=self.draft
    for i,key in G.ipairs(fields) do
        local y=108-(i-1)*37
        label(b,titles[i],-182,y,23)
        local value=label(b,values[draft[key]] or G.tostring(draft[key]),155,y,23,210,gold)
        local opts=PSSPolicy.choices[key]
        local function cycle(step)
            for j,v in G.ipairs(opts) do
                if v==draft[key] then
                    draft[key]=opts[(j-1+step)%#opts+1]
                    value:SetString(values[draft[key]] or G.tostring(draft[key]))
                    return
                end
            end
        end
        button(b,"<",10,y,46,function() cycle(-1) end,36)
        button(b,">",300,y,46,function() cycle(1) end,36)
    end
    if self.base~=d.version then
        label(b,"权限或设置已变化", -140,-195,22,270,gold)
        button(b,"重新载入",140,-195,196,function() self.draft=nil self:Draw() end)
    else
        button(b,"恢复开服设置",-140,-195,220,function()
            local version=self.base
            ask("恢复服务器默认配置","清除本分片的设置覆盖，保留授权和管理员。失去资格的玩家将退出观战。",function()
                self.saving=true
                send("panel","reset","",version)
            end)
        end)
        button(b,"保存设置",140,-195,220,function()
            local version=self.base
            ask("保存当前分片设置","失去资格的玩家将退出观战。",function()
                self.saving=true
                send("panel","save",PSSPolicy.pack(draft),version)
            end)
        end)
    end
end
local pages={Panel.Personal,Panel.Sessions,Panel.Permissions,Panel.Settings}
function Panel:Draw()
    self.drawId={}
    local d,b=self.data,self.body
    b:KillAllChildren()
    self.clocks={}
    -- A single destination needs no tab.
    local n=d.rank==2 and 4 or d.rank==1 and 3 or 0
    for i=1,n do
        local btn=button(b,tabs[i],(i-(n+1)/2)*192,164,178,function()
            self.page,self.offset,self.selected=i,0,nil
            self:Draw()
        end)
        if self.page==i then btn:Select() end
    end
    label(b,d.cave and "洞穴" or "地表",-355,207,20,116,gold)
    pages[self.page](self)
end
open=function()
    if not panel and G.ThePlayer and G.ThePlayer.HUD and G.TheFrontEnd:GetActiveScreen()==G.ThePlayer.HUD then
        loadFavourites()
        panel=Panel()
        G.TheFrontEnd:PushScreen(panel)
        send("panel","read")
    end
end

-- The scoreboard reuses six rows. Resolve the current occupant again on release.
local function updateEye(row)
    if not row.pssWatch then return end
    if row.userid and row.userid~="" and row.userid~=G.ThePlayer.userid
        and not (row.ishost and not G.TheNet:GetServerIsClientHosted()) then
        row.pssWatch:Show()
    else
        row.pssWatch:Hide()
    end
end
local function extend(board)
    if not board.root then return end
    if not board.pssOpen then
        board.pssOpen=button(board.root,"观战面板",-190,178,137,function()
            board:Close()
            open()
        end,38)
    end
    for _,row in G.ipairs(board.player_widgets or {}) do
        local align=row.name and row.name._align
        if align and align.x==-286 and align.maxwidth==215 then
            align.maxwidth=162
            if row.displayName then
                row.name:SetTruncatedString(row.displayName,162,align.maxchars,true)
                local width=row.name:GetRegionSize()
                row.name:SetPosition(align.x+width*.5,0)
            end
        end
        if align and align.x==-286 and align.maxwidth<=162 and not row.pssWatch then
            local pressed
            local watch=button(row,"",-94,2,39,function()
                if pressed and row.userid==pressed and row:IsVisible() and pressed~=G.ThePlayer.userid then
                    board:Close()
                    send("request","watch",pressed)
                end
            end,36,{"images/profileflair.xml","profileflair_tallbird_eye.tex"})
            if watch.icon then watch.icon:ScaleToSize(28,28) end
            watch:SetOnDown(function() pressed=row.userid end)
            watch:SetHoverText("跟随观战")
            row.pssWatch=watch
        end
        updateEye(row)
    end
end
AddClassPostConstruct("screens/playerstatusscreen",function(board)
    local init=board.DoInit
    board.DoInit=function(self,...)
        init(self,...)
        extend(self)
        local list=self.scroll_list
        if list and list.updatefn and not list.pssWrapped then
            local update=list.updatefn
            list.pssWrapped=true
            list.updatefn=function(row,...)
                update(row,...)
                updateEye(row)
            end
        end
    end
end)

local choices,page
-- Local to this spectator session. Leave chat, names and the HUD root alone.
local hint,hintUntil
local cinemaTip="鼠标移到屏幕顶部显示操作栏，也可从观战面板恢复标准界面"
local nativeSlots={"inv","status","craftingmenu"}
local hidden,controls={},nil
local function updateSlot(key,hide)
    local w=controls[key]
    if hidden[key]~=w then hidden[key]=nil end
    if not (w and w.inst and w.inst:IsValid() and w.IsVisible and w.Hide and w.Show) then return end
    if hide then
        if w:IsVisible() then
            hidden[key]=w
            w:Hide()
        end
    elseif hidden[key] then
        -- Native gameplay can disable these while we're watching.
        if key~="status" and controls.craftingandinventoryshown==false then return end
        if key=="craftingmenu" and (controls.craftingshown==false or controls.craftingactionsblocked) then return end
        if not w:IsVisible() then w:Show() end
    end
end
local function nativeHud(c)
    if controls and controls~=c then
        for _,key in G.ipairs(nativeSlots) do G.pcall(updateSlot,key,false) end
        hidden={}
    end
    controls=c
    if c then
        for _,key in G.ipairs(nativeSlots) do G.pcall(updateSlot,key,true) end
    end
end
local function showCinemaBar()
    local input=G.TheInput
    if not (input and input.GetScreenPosition and G.TheSim and G.TheSim.GetScreenSize)
        or (input.ControllerAttached and input:ControllerAttached()) then return true end
    local pos=input:GetScreenPosition()
    local width,height=G.TheSim:GetScreenSize()
    if not (pos and pos.x and pos.y and width and height and width>0 and height>0) then return true end
    -- Keep the path to the lower rows open, even under Epic Healthbar.
    peek=pos.y>=height*.95 or (peek and pos.y>=height*.55)
    return peek
end

local settings,slide
local function dockPosition(widget,top,ready)
    if layout=="cinema" or not (bottom or drag) then return top end
    local sim=G.TheSim
    if not (sim and sim.GetScreenSize and widget.GetScale) then cancelDrag() return top end
    local _,height=sim:GetScreenSize()
    local scale=widget:GetScale().y
    if not height or not scale or scale<=0 then cancelDrag() return top end
    -- Leave space for the inventory and for the optional rows of destinations.
    local fourRows=showMarks or settings
    local threeRows=choices
    local margin=collapsed and 200 or fourRows and 286 or threeRows and 244 or 200
    local low=margin-height/scale
    if low>top-100 then cancelDrag() return top end
    if drag then
        local input=G.TheInput
        local pos=ready and input and input:GetScreenPosition()
        if not pos or drag.widget~=widget or scale~=drag.scale then
            cancelDrag()
        else
            local dy=pos.y-drag.start
            local y=G.math.max(low,G.math.min(top,drag.origin+dy/scale))
            if G.math.abs(dy)>=8 then drag.moved=true end
            if not input:IsMouseDown(G.MOUSEBUTTON_LEFT) then
                if drag.moved then chooseDock(y<(top+low)/2) end
                cancelDrag()
            elseif drag.moved then return y end
        end
    end
    return bottom and low or top
end

local function settingStrip(widget,y)
    local backing=add(widget,Image("images/global.xml","square.tex"),42,y)
    backing:SetSize(466,36)
    backing:SetTint(.06,.04,.02,.84)
    backing:SetClickable(false)
end
local function sliderRow(widget,y,title,minimum,initial,read,adjust,reset)
    local value=label(widget,"",147,y,22,80,gold)
    local track=button(widget,"",0,y,216,function() end,34)
    local thumb=add(widget,Image("images/global.xml","square.tex"),0,y)
    thumb:SetSize(6,22)
    thumb:SetTint(1,.83,.44,1)
    thumb:SetClickable(false)
    local function display(n)
        adjust(n)
        n=read()
        thumb:SetPosition((n-minimum)*200/(100-minimum)-100,y)
        value:SetString(n.."%")
    end
    display(read())
    label(widget,title,-145,y,22,68,gold)
    secondary(widget,reset,227,y,80,function() display(initial) end,34)
    track:SetOnDown(function()
        if widget~=bar or not PSSInputReady() then return end
        local function update()
            if widget~=bar or not settings or not PSSInputReady() or not G.TheInput:IsMouseDown(G.MOUSEBUTTON_LEFT) then return false end
            local pos=G.TheInput:GetScreenPosition()
            local scale=widget:GetScale().x
            if not pos or not scale or scale<=0 then return false end
            display(minimum+(1+(pos.x-G.TheSim:GetScreenSize()/2)/scale/100)*(100-minimum)/2)
            return true
        end
        slide=update
        update()
        widget:StartUpdating()
    end)
end
local function drawBar()
    if not bar then return end
    card,nextRead,expires=nil,nil,nil
    cancelDrag()
    if slide then slide=nil bar:StopUpdating() end
    bar:KillAllChildren()
    hint=nil
    if layout=="cinema" and hintUntil and G.GetTime()<hintUntil and not (choices or showMarks or settings) then
        hint=label(bar,cinemaTip,0,collapsed and -43 or -85,22,740,gold)
    end
    local function act(op,id) send("request",op,id or "") end
    local widget=bar
    local switch=secondary(bar,layout=="standard" and "电影模式" or "标准界面",collapsed and -126 or -365,0,112,function()
        if widget~=bar or not active or active~=G.ThePlayer then return end
        setLayout(layout=="standard" and "cinema" or "standard")
    end,38)
    switch:SetHoverText(layout=="standard" and cinemaTip or "恢复标准界面，继续观战")
    if layout=="standard" then
        local grip=secondary(bar,"移位",collapsed and 228 or 336,0,82,function()
            if widget~=bar or not PSSInputReady() then return end
            local moved=drag and drag.moved
            if drag then
                local pos=G.TheInput:GetScreenPosition()
                moved=moved or (pos and G.math.abs(pos.y-drag.start)>=8)
            end
            if not moved then
                cancelDrag()
                chooseDock(not bottom)
            end
        end,36)
        grip:SetHoverText("点击切换上下位置，也可按住拖动")
        grip:SetOnDown(function()
            local input=G.TheInput
            if widget~=bar or not PSSInputReady() or not widget.GetScale
                or not (input and input.GetScreenPosition and input.IsMouseDown and G.MOUSEBUTTON_LEFT) then return end
            local pos=input:GetScreenPosition()
            if not pos then return end
            drag={widget=widget,start=pos.y,origin=widget.pssY,scale=widget:GetScale().y}
            if widget.StartUpdating then widget:StartUpdating() end
        end)
    end
    if collapsed then
        button(bar,"退出观战",126,0,112,function() act("exit") end,38)
        button(bar,"展开观战",0,0,124,function() collapsed=false drawBar() end,38)
        return
    end
    button(bar,"<",-172,0,43,function() act(-1) end,39):SetHoverText("上一位玩家")
    local center=button(bar,"",0,0,286,open,40)
    center.text:SetTruncatedString(viewTitle(),253,22,true)
    center:SetHoverText("打开观战面板")
    button(bar,">",172,0,43,function() act(1) end,39):SetHoverText("下一位玩家")
    secondary(bar,"收起",244,0,82,function()
        choices,showMarks,settings,collapsed=nil,false,false,true
        drawBar()
    end,36)
    local canShowCard=mode=="follow" and not creature and layout=="standard" and viewStamp and viewStamp~=""
        and (scope=="health" or scope=="full")
    if PSSNight then
        local visionButton
        visionButton=secondary(bar,PSSNight.label(),-253,0,104,function()
            PSSNight.cycle()
            if settings then drawBar() else visionButton.text:SetString(PSSNight.label()) end
        end,38)
    end
    if PSSNight and PSSNight.adjust and not (expanded and canShowCard) then
        secondary(bar,settings and "关闭" or "设置",-392,-42,70,function()
            settings=not settings
            choices,showMarks=nil,false
            drawBar()
        end,36):SetHoverText("观战设置")
        if settings then
            settingStrip(bar,-84)
            settingStrip(bar,-126)
            if PSSNight.full() then
                sliderRow(bar,-84,"亮度",20,80,PSSNight.brightness,PSSNight.adjust,"重置")
            else
                label(bar,"切换到完全视野后可调节亮度",42,-84,22,410,gold)
            end
            if allowRoam then
                sliderRow(bar,-126,"移速",10,100,PSSSpeed.read,PSSSpeed.adjust,"全速")
            else
                label(bar,"房主未开放自由移动",42,-126,22,410,gold)
            end
        end
    end
    local actions={}
    if mode=="free" and target~="" then
        local player=client(target)
        local who=player and player.name or "上次跟随的玩家"
        actions[#actions+1]={"恢复跟随",function() act(2) end,"继续跟随 "..who,primary=true}
        if allowJump then actions[#actions+1]={"传送至目标",function() act("jump",target) end,"移到 "..who.." 身边，保持自由观战"} end
    elseif mode=="follow" and allowRoam then
        actions[#actions+1]={"自由移动",function() act("free") end}
    end
    if mode=="free" and allowRoam and allowJump and viewStamp and viewStamp~="" then
        actions[#actions+1]={showMarks and "收起机位" or "机位",function()
            choices=nil
            settings=false showMarks=not showMarks
            drawBar()
        end}
        if showMarks then
            local stamp=viewStamp
            for i=1,3 do
                local slot=i
                local x=(i-2)*143
                local filled=G.string.sub(slots,i,i)=="1"
                local function save() send("request","mark",slot,stamp) end
                if filled then
                    secondary(bar,"返回 "..slot,x,-84,138,function()
                        send("request","recall",slot,stamp)
                    end,38)
                    secondary(bar,"覆盖 "..slot,x,-126,138,function()
                        ask("覆盖机位 "..slot,"将此机位替换为当前观战位置？",save)
                    end,38)
                else
                    secondary(bar,"收藏 "..slot,x,-84,138,save,38)
                end
            end
        end
    end
    if creature then
        actions[#actions+1]={"解除跟随",function() send("request","creature","",viewStamp) end}
    elseif allowRoam and allowJump and PSSCandidates then
        actions[#actions+1]={choices and "收起列表" or "生物与船",function()
            showMarks=false
            settings=false
            if choices then choices=nil else choices,page=PSSCandidates(),1 end
            drawBar()
        end,"查看画面内可跟拍的生物和船，最近的排在前面"}
        if choices then
            if #choices==0 then
                label(bar,"附近没有可跟拍的生物或船",-70,-84,22,300,gold)
                secondary(bar,"重新查找",160,-84,138,function()
                    choices,page=PSSCandidates(),1
                    drawBar()
                end,38)
            end
            local first=(page-1)*3+1
            for i=first,G.math.min(first+2,#choices) do
                local item=choices[i]
                local title=(names[item.entity.prefab] or "生物").." "..item.side.." "..G.math.floor(G.math.sqrt(item.d)+.5)
                local pick=secondary(bar,title,(i-first-1)*155,-84,150,function()
                    choices=nil
                    drawBar()
                    PSSPick(item)
                end,38)
                if i==1 then pick:SetHoverText("最近的目标") end
            end
            if page>1 then secondary(bar,"<",-260,-84,44,function() page=page-1 drawBar() end,38) end
            if first+2<#choices then secondary(bar,">",260,-84,44,function() page=page+1 drawBar() end,38) end
        end
    end
    if canShowCard and not choices then
        actions[#actions+1]={expanded and "收起状态" or "目标状态",function()
            choices=nil
            settings=false expanded=not expanded
            drawBar()
        end}
        if expanded then
            -- Keep the target readout under the name, between the actions.
            local shade=add(bar,Image("images/global.xml","square.tex"),0,-42)
            local full=scope=="full"
            shade:SetSize(full and 330 or 110,34)
            shade:SetTint(.06,.04,.02,.84)
            shade:SetClickable(false)
            card=label(bar,"读取中…",0,-42,22,104,normal)
            card.cells={}
            for i=1,full and 3 or 1 do
                local x=full and (i-2)*110 or 0
                local key=({"health","hunger","sanity"})[i]
                local icon=add(bar,Image("images/scrapbook.xml","icon_"..key..".tex"),x-31,-42)
                icon:SetSize(28,28)
                icon:SetClickable(false)
                icon:Hide()
                local value=label(bar,"",x+15,-42,25,nil,normal)
                value:SetClickable(false)
                value:Hide()
                card.cells[i]={icon=icon,value=value}
            end
            if card.SetClickable then card:SetClickable(false) end
            expires=G.GetTime()+2
            refreshCard()
        end
    end
    -- Keep exit in one place while permissions, targets and card width change.
    button(bar,"退出观战",330,-42,104,function() act("exit") end,38)
    for i,a in G.ipairs(actions) do
        local x,width=(i-(#actions+1)/2)*140-70,130
        if card then
            local left=#actions-1
            x=i<=left and -222-(left-i)*108 or 222
            width=104
        end
        local create=a.primary and button or secondary
        local control=create(bar,a[1],x,-42,width,a[2],38)
        if a[3] then control:SetHoverText(a[3]) end
    end
end
setLayout=function(value)
    if not active or active~=G.ThePlayer then return end
    layout=value
    -- Keep the toolbar under the pointer for immediate undo on first use.
    if layout=="cinema" and not hintUntil then hintUntil=G.GetTime()+3 end
    peek,choices,showMarks,settings=false,nil,false,false
    nativeHud(layout=="cinema" and active.HUD and active.HUD.controls or nil)
    drawBar()
end
local function attach()
    if bar and not bar.inst:IsValid() then bar=nil end
    local hud=G.ThePlayer and G.ThePlayer.HUD
    local root=hud and hud.controls and hud.controls.top_root
    nativeHud(active and root and layout~="standard" and hud.controls or nil)
    if not active or not root then return end
    if bar and bar.parent~=root then bar:Kill() bar=nil end
    loadDock()
    if not bar then
        bar=add(root,Widget("PureSpectatorBar"),0,-33)
        local widget=bar
        widget.pssY=-33
        local function position()
            if bar~=widget then return end
            -- Epic Healthbar shares top_root. Move our controls only.
            local boss=hud.controls and hud.controls.epichealthbar
            -- Other HUDs may replace their widget between two refreshes.
            local visible=boss and boss.inst and boss.inst:IsValid() and boss.IsVisible and boss:IsVisible()
            local same=active and active==G.ThePlayer and active.HUD==hud
            local ready=same and PSSInputReady()
            local y=dockPosition(widget,visible and -133 or -33,ready)
            if widget.pssY~=y then
                widget:SetPosition(0,y)
                widget.pssY=y
            end
            return same,ready
        end
        local function refresh()
            if bar~=widget then return end
            local same,ready=position()
            if not same then nativeHud(nil) end
            if ready and layout~="standard" then nativeHud(hud.controls) end
            if hint and G.GetTime()>=hintUntil then
                hint:Kill()
                hint=nil
            end
            if ready and (layout~="cinema" or showCinemaBar() or hint) then
                bar:Show()
                refreshCard()
            else
                bar:Hide()
            end
        end
        widget.OnUpdate=function()
            if slide and bar==widget and not slide() then slide=nil widget:StopUpdating() end
            if drag and drag.widget==widget and widget==bar then position() end
        end
        refresh()
        bar.inst:DoPeriodicTask(.15,refresh)
    end
    drawBar()
end
PSSView={state=function(id,roam,jump,stamp,marks,kind,vitals)
    local previousTarget,previousCreature,previousMode=target,creature,mode
    settings=false
    scope=vitals
    if id=="" or active~=G.ThePlayer or scope=="off" then expanded=false end
    card,nextRead,expires=nil,nil,nil
    choices=nil
    creature=kind and kind~="" and kind or nil
    viewStamp,slots=stamp,marks or ""
    if id=="" or not jump or not roam then showMarks=false end
    if id=="" or active~=G.ThePlayer then
        nativeHud(nil)
        layout,peek,collapsed="standard",false,false
        hint,hintUntil=nil,nil
    end
    active=id~="" and G.ThePlayer or nil
    mode=G.string.sub(id,1,1)=="@" and "free" or "follow"
    target=mode=="free" and G.string.sub(id,2) or id
    if active and mode=="follow" then remember(recent,target,3) end
    allowRoam,allowJump=roam,jump
    if active and panel and panel.page==1 and panel.data and panel.data.active
        and (previousTarget~=target or previousCreature~=creature or previousMode~=mode) then
        panel:Draw()
    end
    if not active then
        cancelDrag()
        if bar and bar.inst:IsValid() then bar:Kill() end
        bar,collapsed,slide=nil,false,nil
    else
        attach()
    end
end}
AddClassPostConstruct("screens/playerhud",function(hud)
    hud.inst:DoTaskInTime(0,function()
        loadFavourites()
        if active and active~=G.ThePlayer then PSSView.state("") else attach() end
    end)
end)
