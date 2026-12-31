local _,P=...
local colors={
    idle={.65,.78,.82}, info={.38,.93,.81},
    warn={1,.78,.33}, stop={1,.41,.32},
}
local white={.95,.97,1}
local ink={.04,.075,.104}
local font=GameFontNormal:GetFont()
local w,h=442,111
local function box(frame,x,y,width,height,c)
    local t=frame:CreateTexture(nil,"BACKGROUND")
    t:SetPoint("TOPLEFT",frame,"TOPLEFT",x,-y)
    t:SetSize(width,height)
    t:SetColorTexture(unpack(c))
    return t
end
local function text(frame,x,y,width,height,size,align)
    local t=frame:CreateFontString(nil,"OVERLAY","GameFontNormal")
    t:SetSize(width,height)
    t:SetPoint("TOPLEFT",frame,"TOPLEFT",x,-y)
    t:SetFont(font,size,"OUTLINE")
    t:SetJustifyH(align or "LEFT")
    t:SetWordWrap(false)
    t:SetTextColor(unpack(white))
    return t
end

-- Keep all secure actions stationary. Only their art and independent labels
-- change during combat. Never parent them to an optional addon's frame.
local function makeButton(panel,key,i)
    local name="FeralPilot_"..key
    local b=CreateFrame("Button",name,panel,"SecureActionButtonTemplate")
    b:SetSize(34,49)
    b:SetPoint("TOPLEFT",panel,"TOPLEFT",6+36*(i-1),-58)
    b:RegisterForClicks("AnyDown","AnyUp")
    b:SetAttribute("useOnKeyDown",false)
    b.border=box(b,0,0,34,34,{.22,.31,.36})
    b.icon=b:CreateTexture(nil,"ARTWORK")
    b.icon:SetPoint("TOPLEFT",b,"TOPLEFT",2,-2)
    b.icon:SetSize(30,30)
    b.icon:SetTexCoord(.07,.93,.07,.93)
    local glow=b:CreateTexture(nil,"HIGHLIGHT")
    glow:SetAllPoints(b.icon)
    glow:SetColorTexture(1,1,1,.23)
    b.caption=text(b,0,34,34,16,12,"CENTER")
    b.caption:SetText(P.short[key])
    b:SetScript("OnEnter",function(self)
        local spell=panel.book[key]
        GameTooltip:SetOwner(self,"ANCHOR_BOTTOM")
        GameTooltip:AddLine(spell and spell.name or P.short[key],1,.83,.51)
        if spell then
            GameTooltip:AddLine(P.tips[key],.85,.93,1,true)
            if spell.steps then
                GameTooltip:AddLine(spell.steps,.46,.98,.78,true)
                GameTooltip:AddLine(spell.assisted and "右键请求一次客户端辅助战斗。" or "当前未检测到客户端辅助战斗。",.8,.86,.94,true)
            end
        else
            GameTooltip:AddLine("技能或形态未识别，按钮不可用。",.96,.73,.53,true)
        end
        local a,binding=P.read(GetBindingKey,"CLICK "..name..":LeftButton")
        GameTooltip:AddLine(a and ("按键  "..a..(binding and (" / "..binding) or "")) or "可在按键设置中绑定",.7,.8,.9)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave",function() GameTooltip:Hide() end)
    return b
end

function P.fit(panel,db)
    if InCombatLockdown() then return end
    local pw,ph=UIParent:GetWidth(),UIParent:GetHeight()
    local base=UIParent:GetEffectiveScale() or 1
    local scale=math.min(db.scale/base,(pw-10)/w,(ph-10)/h)
    panel:ClearAllPoints()
    panel:SetScale(scale)
    if db.x and db.y then
        panel:SetPoint("CENTER",UIParent,"BOTTOMLEFT",db.x*pw/scale,db.y*ph/scale)
    else
        -- Between the controller hints and the buff row at 1280 x 800.
        panel:SetPoint("TOP",UIParent,"TOP",-.05*pw/scale,-5)
    end
    panel:SetShown(not db.hidden)
end

function P.panel(db)
    local f=CreateFrame("Frame","FeralPilotPanel",UIParent)
    f:SetSize(w,h)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f.book={}
    f.buttons={}
    box(f,0,0,w,h,{.022,.042,.064,.96})
    f.edge=box(f,0,0,3,52,colors.info)
    f.title=text(f,11,3,260,25,17)
    f.run=text(f,270,3,162,25,13,"RIGHT")
    f.run:SetTextColor(.72,.83,.9)
    f.detail=text(f,11,26,355,23,14)
    f.health=text(f,369,26,61,23,14,"RIGHT")
    f.track=box(f,7,51,428,3,{.16,.22,.25})
    f.fill=box(f,7,51,428,3,colors.info)
    local drag=CreateFrame("Frame",nil,f)
    drag:SetPoint("TOPLEFT")
    drag:SetSize(w,51)
    drag:EnableMouse(true)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart",function()
        if not InCombatLockdown() then f:StartMoving() end
    end)
    drag:SetScript("OnDragStop",function()
        if InCombatLockdown() then return end
        f:StopMovingOrSizing()
        local x,y=f:GetCenter()
        db.x,db.y=x*f:GetScale()/UIParent:GetWidth(),y*f:GetScale()/UIParent:GetHeight()
    end)
    for i,key in ipairs(P.order) do f.buttons[key]=makeButton(f,key,i) end
    P.fit(f,db)
    return f
end

function P.refresh(panel,book)
    if not P.installActions(panel.buttons,book) then return false end
    panel.book=book
    for key,b in pairs(panel.buttons) do
        local spell=book[key]
        b.icon:SetTexture(spell and spell.icon or 134400)
        b.icon:SetDesaturated(not spell)
        b.icon:SetAlpha(spell and 1 or .28)
        b.caption:SetTextColor(unpack(spell and white or {.42,.49,.54}))
    end
    return true
end
function P.paint(f,cue,hp)
    local c=colors[cue.level] or colors.idle
    f.title:SetText(cue.title)
    f.title:SetTextColor(unpack(c))
    f.edge:SetColorTexture(unpack(c))
    f.detail:SetText(cue.detail)
    f.run:SetText("奔跑键  "..(P.runKey() or "未绑定"))
    f.health:SetText(hp and string.format("%.0f%%",hp) or "未知")
    f.fill:SetWidth(math.max(.1,428*(hp or 0)/100))
    f.fill:SetColorTexture(unpack(cue.level=="stop" and colors.stop or colors.info))
    for key,b in pairs(f.buttons) do
        local picked=cue.pick==key and f.book[key]
        local border=picked and c or ink
        b.border:SetColorTexture(unpack(border))
        b.caption:SetTextColor(unpack(picked and c or (f.book[key] and white or colors.idle)))
    end
end
