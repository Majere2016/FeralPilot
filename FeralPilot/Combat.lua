local _,P=...
local read=P.read
local recovering=false
local heals={"regrowth","rejuv","touch"}
local attacks={"rake","claw","shred","rip","bite","attack"}

local function health()
    local hp=read(UnitHealth,"player")
    local max=read(UnitHealthMax,"player")
    if type(hp)=="number" and type(max)=="number" and max>0 and hp>=0 and hp<=max then
        return hp*100/max
    end
end

local function isCat(book)
    local id=read(GetShapeshiftFormID)
    if id==1 then return true end
    local index=read(GetShapeshiftForm)
    if index==0 then return false end
    if index and index>0 then
        local _,_,_,spell=read(GetShapeshiftFormInfo,index)
        if spell then return spell==768 or (book.cat~=nil and spell==book.cat.id) end
    end
    if id~=nil then return false end
end

local function matches(book,keys,name)
    if type(name)~="string" or name=="" then return end
    for _,key in ipairs(keys) do
        if book[key] and book[key].name==name then return key end
    end
end

-- Select only the public name when other cast fields (e.g. IDs) are private.
local function castName(api)
    if api then return (api("player")) end
end

-- The panel publishes rendered strings only. Never interpret a condition row,
-- hidden page or client-assisted "系统提示" as a live BattleLens recommendation.
local function visible(frame)
    return frame and read(frame.IsVisible or frame.IsShown,frame)==true
end
local function label(widget)
    if not widget then return end
    if (widget.IsVisible or widget.IsShown) and not visible(widget) then return end
    return read(widget.GetText,widget)
end
local function livePick(book)
    local panel=BattleLensPanel
    if not visible(panel) or label(panel.state)~="即时建议" then return end
    local header=label(panel.title)
    if type(header)~="string" or not header:match("/%s*输出%s*·") then return end
    local row=panel.cards and panel.cards[1]
    if not row or (row.frame and not visible(row.frame)) then return end
    return matches(book,attacks,label(row.title))
end

-- Count only distinct, visible enemy plates. Nearby fights alone are not proof
-- that the player has aggro. An unseen enemy can never be ruled out.
local function multiple()
    local onMe,unclear=0,0
    for i=1,40 do
        local unit="nameplate"..i
        if read(UnitExists,unit) and read(UnitCanAttack,"player",unit)
           and not read(UnitIsDeadOrGhost,unit) then
            local target=read(UnitIsUnit,unit.."target","player")
            local threat=read(UnitThreatSituation,"player",unit)
            if target or (type(threat)=="number" and threat>=2) then
                onMe=onMe+1
                if onMe>=2 then return true end
            elseif target==nil and threat==nil and read(UnitAffectingCombat,unit) then
                unclear=unclear+1
            end
        end
    end
    return false,onMe+unclear>=2
end

local function healChoice(book)
    local speed=read(GetUnitSpeed,"player")
    if speed==0 then
        if book.regrowth then return "regrowth","站定对自己施放愈合" end
        if book.touch then return "touch","安全站定后对自己施放治疗之触" end
    end
    if book.rejuv then return "rejuv","对自己施放回春术，安全后站定" end
    if book.regrowth then return "regrowth","先停步，再对自己施放愈合" end
    if book.touch then return "touch","先停步，再对自己施放治疗之触" end
    return nil,"确认自身血条，手动自疗或撤离"
end

function P.advice(now,book,threshold)
    book=book or {}
    threshold=tonumber(threshold) or 70
    local combat=read(UnitAffectingCombat,"player")
    if combat==nil then combat=read(InCombatLockdown) end
    local hp=health()
    local dead=read(UnitIsDeadOrGhost,"player")
    local result={combat=not not combat,dead=not not dead,hp=hp}
    local function show(level,title,detail,pick)
        result.level,result.title,result.detail,result.pick=level,title,detail,pick
        return result
    end

    if dead then
        recovering=false
        return show("stop","角色已倒地","确认角色状态，暂停行动")
    end
    if hp==0 then return show("stop","生命值为零","确认角色状态，暂停行动") end
    if hp and hp<threshold then recovering=true
    elseif hp and hp>=90 then recovering=false end

    local cast=read(castName,UnitCastingInfo) or read(castName,UnitChannelInfo)
    local healing=matches(book,heals,cast) or cast=="愈合" or cast=="治疗之触" or cast=="回春术"
    if not hp then
        return show("stop","血量不可读",healing and "正在治疗，等读条结束再看血条" or "查看自身血条，危险时退形自疗")
    end
    if healing then
        return show("warn","正在治疗","等读条结束，确认血量后再行动")
    end
    if recovering then
        if combat and multiple() then
            local pick = book.rejuv and "rejuv" or nil
            local note = pick and "退形自用回春，检查退路和减伤" or "检查退路和减伤，安全后自疗"
            return show("stop",hp<threshold and "多怪低血，立即自疗" or "多怪，先撤离恢复",note,pick)
        end
        local key,detail=healChoice(book)
        if hp<threshold then
            return show("stop",isCat(book) and "低血，立即退形自疗" or "低血，立即自疗",detail,key)
        end
        return show("warn","恢复到九成再继续",detail,key)
    end
    if not combat then return show("idle","","") end

    local danger,uncertain=multiple()
    if danger then return show("stop","多名敌人盯上你","暂停拉怪，手动减伤或撤离") end
    if uncertain then return show("warn","周围有多个交战目标","仇恨不明，先看血条与退路") end
    if cast then return show("info","正在施法","等施法结束后再选招") end
    if not read(UnitCanAttack,"player","target") or read(UnitIsDeadOrGhost,"target")~=false then
        return show("warn","确认攻击目标","手动确认敌人、距离与朝向")
    end
    local cat=isCat(book)
    if cat==nil then return show("warn","形态未确认","检查当前形态和自身血条") end
    if not cat then return show("info","当前不在猫形态","安全且无需治疗时再变猫") end

    local pick=read(livePick,book)
    if pick then
        local hint=pick=="shred" and "仅绕背使用，正面改用爪击" or "核对距离与朝向，手动施放"
        return show("info","即时建议·"..book[pick].name,hint,pick)
    end
    -- These are examples, not assertions about energy, position or cooldown.
    local condition="查看已学技能，按条件手动选招"
    if book.claw and book.shred then condition="正面用爪击，绕背用撕碎"
    elseif book.claw then condition="正面可用爪击攒星"
    elseif book.rake then condition="长战起手可挂流血攒星"
    elseif book.shred then condition="绕到目标背后再用撕碎" end
    return show("info","条件提示·手动选招",condition)
end
