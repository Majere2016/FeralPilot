local _,P=...
local controller=CreateFrame("Frame")
local db,panel,dirty,layout,active,retry,retries
local function say(s) print("|cff66e3ce野德领航|r  "..s) end
local function reset()
    db.x,db.y,db.hidden,db.scale=nil,nil,false,1
end
local function init()
    if type(FeralPilotDB)~="table" then FeralPilotDB={} end
    db=FeralPilotDB
    if type(db.x)~="number" or type(db.y)~="number" then db.x,db.y=nil,nil end
    db.scale=math.max(.7,math.min(1.5,tonumber(db.scale) or 1))
    db.threshold=math.max(50,math.min(85,tonumber(db.threshold) or 70))
    dirty,layout,active,retries=true,true,true,0
end

local function refresh(now)
    if InCombatLockdown() then return end
    if not panel then panel=P.panel(db) end
    if layout then P.fit(panel,db); layout=nil end
    if dirty or (retry and now>=retry) then
        retry=nil
        local book,complete=P.spellbook()
        if not P.refresh(panel,book) then return end
        dirty=nil
        if not complete and retries<4 then retries=retries+1; retry=now+retries end
    end
end
local function advice(now)
    local combat=P.advice(now,panel.book,db.threshold)
    if combat.dead or combat.combat or combat.level~="idle" then
        P.resetNav()
        return combat,combat.hp
    end
    local nav=P.navigation(now,false)
    if nav.level=="idle" then
        return {level="idle",title="野德领航",detail="手动选敌 · 普攻持续，连招逐次按键"},combat.hp
    end
    return nav,combat.hp
end
local function update(now)
    if not db or not active then return end
    if not panel or dirty or layout or retry then refresh(now) end
    if not panel or not panel:IsShown() then return end
    local ok,cue,hp=pcall(advice,now)
    if not ok then
        P.resetNav()
        cue,hp={level="stop",title="状态受限，请看血条",detail="暂停行动，确认自身和周围环境"},nil
    end
    P.paint(panel,cue,hp)
end

SLASH_FERALPILOT1="/fp"
SLASH_FERALPILOT2="/feralpilot"
local function command(input)
    if not db then say("请在德鲁伊角色登录后使用。"); return end
    local cmd,arg=input:lower():match("^%s*(%S*)%s*(.-)%s*$")
    local n=tonumber(arg)
    if cmd=="run" then
        local _,note=P.bindRun(arg)
        say(note)
        return
    elseif cmd=="info" then
        local count=0
        if panel then for _ in pairs(panel.book) do count=count+1 end end
        say("已配置 "..count.."/12 个按钮 · 低血线 "..db.threshold.."% · 奔跑键 "..(P.runKey() or "未绑定"))
        say("DeckAtlas 罗盘"..(DeckAtlasCompass and "已创建" or "未发现").." · BattleLens 面板"..(BattleLensPanel and "已创建" or "未发现"))
        local chain=panel and panel.book.chain
        say(chain and chain.assisted and "辅助战斗可用，右键点连招。" or "未检测到可用的辅助战斗按钮。")
        return
    elseif cmd=="hp" and n and n>=50 and n<=85 then
        db.threshold=math.floor(n); say("低于 "..db.threshold.."% 提醒，恢复到 90% 解除。"); return
    elseif cmd=="reset" then reset()
    elseif cmd=="scale" and n and n>=.7 and n<=1.5 then db.scale=n
    elseif cmd=="scan" then retries=0; dirty=true
    elseif cmd=="show" then db.hidden=false
    elseif cmd=="hide" then db.hidden=true
    elseif cmd=="" then db.hidden=not db.hidden
    else
        say("/fp 显隐 · info 检查 · scan 重读 · reset 重置位置和大小")
        say("/fp hp 70（50–85） · scale 1（0.7–1.5） · run 查询自动奔跑键")
        say("/fp run F9 临时绑定空闲键 · run off 清除临时键")
        return
    end
    layout=true
    P.resetNav()
    if InCombatLockdown() then say("界面变更将在脱战后生效。"); return end
    update(GetTime())
end
SlashCmdList.FERALPILOT=command
function FeralPilotToggle() command("") end

local events={"PLAYER_LOGIN","PLAYER_LEAVING_WORLD","PLAYER_ENTERING_WORLD","PLAYER_DEAD",
    "PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","SPELLS_CHANGED","UPDATE_SHAPESHIFT_FORMS",
    "DISPLAY_SIZE_CHANGED","UI_SCALE_CHANGED","PLAYER_ALIVE","PLAYER_UNGHOST"}
for _,event in ipairs(events) do pcall(controller.RegisterEvent,controller,event) end
controller:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_LOGIN" then
        local _,class=P.read(UnitClass,"player")
        if class~="DRUID" then return end
        init()
        say("/fp help 查看命令。按键设置搜索「野德领航」。")
    elseif not db then return
    elseif event=="PLAYER_LEAVING_WORLD" then
        active=false; P.resetNav(); return
    elseif event=="PLAYER_ENTERING_WORLD" then
        active=true; retries=0; dirty=true; layout=true; P.resetNav()
    elseif event=="PLAYER_DEAD" or event=="PLAYER_REGEN_DISABLED" then
        P.resetNav()
    elseif event=="UI_SCALE_CHANGED" or event=="DISPLAY_SIZE_CHANGED" then
        layout=true
    elseif event=="SPELLS_CHANGED" or event=="UPDATE_SHAPESHIFT_FORMS" then
        dirty=true; retries=0
        return
    end
    update(GetTime())
end)
local elapsed=0
controller:SetScript("OnUpdate",function(_,dt)
    if not db or not active then return end
    elapsed=elapsed+dt
    if elapsed>=.2 then elapsed=0; update(GetTime()) end
end)
