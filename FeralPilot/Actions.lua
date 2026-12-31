local _, P = ...
local function checked(ok, ...)
    if not ok then return nil end
    if issecretvalue then
        for i = 1, select("#", ...) do
            if issecretvalue((select(i, ...))) then return nil end
        end
    end
    return ...
end

function P.read(fn, ...)
    if type(fn) ~= "function" then return nil end
    return checked(pcall(fn, ...))
end
local read = P.read

-- Keep both the button order and the secure binding names stable.
P.order = {"cat","prowl","attack","chain","rake","claw","shred","rip","bite","rejuv","regrowth","touch"}
local names = {
    cat={"猎豹形态"}, prowl={"潜行"}, attack={"自动攻击"}, chain={"正面连招"},
    rake={"扫击","斜掠"}, claw={"爪击"}, shred={"撕碎"}, rip={"撕扯","割裂"},
    bite={"凶猛撕咬"}, rejuv={"回春术"}, regrowth={"愈合"}, touch={"治疗之触"},
}
P.short = {
    cat="变猫", prowl="潜行", attack="普攻", chain="连招", rake="扫击", claw="爪击",
    shred="撕碎", rip="撕扯", bite="撕咬", rejuv="回春", regrowth="愈合", touch="触",
}
P.tips = {
    cat="切换到猎豹形态。已是猎豹时保持猫形。", prowl="脱战后以猎豹形态潜行。",
    attack="左键对当前敌人开始自动攻击。右键停止。不会自动选敌。",
    chain="猫形正面连招。每按一次施放一步，另开普攻。换目标或停按 8 秒重置。",
    rake="起手流血并积攒连击点。", claw="正面攻击并积攒连击点。",
    shred="需要背后位置。正面用爪击。", rip="四到五星，适合长战。",
    bite="高星收尾。", rejuv="停止攻击、退形，对自己施放瞬发持续治疗。",
    regrowth="停止攻击、退形，对自己读条治疗。先站稳。", touch="停止攻击、退形，对自己读条治疗。先站稳。",
}
local selfHeal = {rejuv=true, regrowth=true, touch=true}
local keyForName = {}
BINDING_HEADER_FERALPILOT = "FeralPilot 野德领航"
for _,key in ipairs(P.order) do
    for _,name in ipairs(names[key]) do keyForName[name]=key end
    local suffix = selfHeal[key] and "（退形自疗）" or ""
    _G["BINDING_NAME_CLICK FeralPilot_"..key..":LeftButton"] = names[key][1]..suffix
end
BINDING_NAME_FERALPILOT_PANEL = "显示或隐藏野德领航"
_G["BINDING_NAME_CLICK FeralPilot_attack:RightButton"]="停止自动攻击"
_G["BINDING_NAME_CLICK FeralPilot_chain:RightButton"]="客户端辅助战斗（若可用）"

local function scan()
    local api = C_SpellBook or {}
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
    local kind = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Spell or 1
    local book = {}
    for i=1,read(api.GetNumSpellBookSkillLines) or 0 do
        local line=read(api.GetSpellBookSkillLineInfo,i)
        if line and not line.isGuild and not line.offSpecID then
            for j=1,line.numSpellBookItems do
                local slot=line.itemIndexOffset+j
                local v=read(api.GetSpellBookItemInfo,slot,bank)
                if v and v.itemType==kind and not v.isPassive and not v.isOffSpec
                    and not read(api.IsSpellBookItemLowRank,slot,bank) then
                    local id=v.spellID or v.actionID
                    local info=id and read(C_Spell and C_Spell.GetSpellInfo,id)
                    local name=v.name
                    if not name or name=="" then name=info and info.name end
                    local key=keyForName[name]
                    if id and key and key~="chain" and key~="attack" then
                        book[key]={name=name,id=id,icon=v.iconID or (info and info.iconID)}
                    end
                end
            end
        end
    end
    -- Macro form:N requires a stance bar index, not GetShapeshiftFormID().
    local stance
    for i=1,read(GetNumShapeshiftForms) or 0 do
        local _,_,_,id=read(GetShapeshiftFormInfo,i)
        local name=read(C_Spell and C_Spell.GetSpellName,id)
        if id==768 or name=="猎豹形态" or (book.cat and book.cat.id==id) then
            stance=i
            break
        end
    end
    return book,stance
end

-- These strings contain only constants and whitelisted player spell names.
-- No target selection, saved macro creation or input simulation.
local function build(book,stance)
    local enemy="[@target,exists,harm,nodead]"
    book.attack={name="自动攻击",id=6603,icon=132269,macro="/startattack "..enemy}
    if book.cat then book.cat.macro="/cast !"..book.cat.name end
    for key in pairs(selfHeal) do
        if book[key] then
            book[key].macro="/stopattack\n/cancelform [form]\n/cast [@player] "..book[key].name
        end
    end
    if stance and book.claw and book.rake then
        local cond="[@target,exists,harm,nodead,form:"..stance.."]"
        local seq=book.rake.name..", "..book.claw.name..", "..book.claw.name..", "..book.claw.name
        book.chain={name="正面连招",icon=132347,steps=seq,
            macro="/startattack "..cond.."\n/castsequence "..cond.." reset=target/8 "..seq}
        -- A fixed client action, never a predicted next spell.
        local ac=C_AssistedCombat
        if ac and read(ac.IsAvailable)==true then
            local id=read(ac.GetActionSpell)
            if type(id)=="number" and id>0 and read(C_Spell and C_Spell.GetSpellName,id) then
                book.chain.assisted=id
            end
        end
    end
    return book
end

function P.spellbook()
    local ok,book,stance=pcall(scan)
    if not ok then return build({},nil),false end
    return build(book,stance),book.cat~=nil
end

-- Only called during initialization or while out of combat.
function P.installActions(buttons,book)
    if InCombatLockdown() then return false end
    for _,key in ipairs(P.order) do
        local b,v=buttons[key],book[key]
        b:SetAttribute("type1",nil)
        b:SetAttribute("spell1",nil)
        b:SetAttribute("macrotext1",nil)
        if v then
            if v.macro then
                b:SetAttribute("macrotext1",v.macro)
                b:SetAttribute("type1","macro")
            else
                b:SetAttribute("spell1",v.name)
                b:SetAttribute("type1","spell")
            end
        end
        if key=="attack" then
            b:SetAttribute("macrotext2","/stopattack")
            b:SetAttribute("type2","macro")
        elseif key=="chain" then
            b:SetAttribute("type2",nil)
            b:SetAttribute("spell2",v and v.assisted)
            if v and v.assisted then b:SetAttribute("type2","spell") end
        end
    end
    return true
end

-- A temporary native binding, never a simulated keypress. Do not displace an
-- existing key and do not write to the account's or character's saved bindings.
local owner,customKey
function P.runKey()
    if customKey and read(GetBindingAction,customKey,true)=="TOGGLEAUTORUN" then return customKey end
    return read(GetBindingKey,"TOGGLEAUTORUN")
end
function P.bindRun(key)
    key=key:upper()
    if InCombatLockdown() then return false,"请脱战后设置。" end
    if key=="OFF" then
        if owner then ClearOverrideBindings(owner) end
        customKey=nil
        return true,"已清除本插件的临时奔跑键。"
    end
    if key=="" then return true,"自动奔跑键 "..(P.runKey() or "未绑定") end
    if not (key:match("^F%d%d?$") or key:match("^PAD[A-Z0-9]+$") or key:match("^BUTTON%d+$")
        or key:match("^NUMPAD%d$") or key:match("^[A-Z0-9]$")) then
        return false,"请输入单个空闲键，例如 /fp run F9。"
    end
    local before=read(GetBindingAction,key,true)
    if before==nil then return false,"无法核对按键，未修改。" end
    if before~="" then return false,"按键已占用，未覆盖。" end
    if customKey then return false,"先用 /fp run off 清除旧临时键。" end
    owner=owner or CreateFrame("Frame",nil,UIParent)
    local ok=pcall(SetOverrideBinding,owner,false,key,"TOGGLEAUTORUN")
    if not ok or read(GetBindingAction,key,true)~="TOGGLEAUTORUN" then
        ClearOverrideBindings(owner)
        return false,"绑定未生效，请在游戏按键设置中选择自动奔跑。"
    end
    customKey=key
    return true,key.." 切换游戏自动奔跑，本次界面会话有效。"
end
