-- Lua 5.1. Exercise the client boundary with the actual .toc load order.
local P,frames,locked,now={}, {},false,1
local protectedChanges,checks=0,0
local function check(value,why)
    assert(value,why or ("check "..(checks+1)))
    checks=checks+1
end
local obj={}
function obj:SetAttribute(k,v)
    assert(not locked,"attribute changed in combat")
    protectedChanges=protectedChanges+1
    self.attrs[k]=v
end
function obj:SetScript(k,v) self.scripts[k]=v end
function obj:RegisterEvent(e) self.events[e]=true end
function obj:RegisterForClicks(...) self.clicks={...} end
function obj:SetShown(value) assert(not locked); self.shown=value end
function obj:IsShown() return self.shown end
function obj:SetText(t) self.text=t end
function obj:GetText() return self.text end
function obj:GetWidth() return 1280 end
function obj:GetHeight() return 800 end
function obj:GetEffectiveScale() return 1 end
function obj:SetScale(v) assert(not locked); self.scale=v end
function obj:SetPoint(...) assert(not locked) end
function obj:ClearAllPoints() assert(not locked) end
function obj:GetFont() return "test" end
for _,fn in ipairs({"SetSize","SetColorTexture","SetTextColor","SetFont","SetJustifyH",
    "SetWordWrap","SetClampedToScreen","SetMovable","EnableMouse","RegisterForDrag",
    "SetTexture","SetTexCoord","SetAlpha","SetAllPoints","SetWidth","SetDesaturated"}) do
    obj[fn]=function() end
end
function CreateFrame(kind,name,parent,template)
    assert(not locked,"created a frame in combat")
    local f=setmetatable({attrs={},scripts={},events={},shown=true,template=template},{__index=obj})
    frames[#frames+1]=f
    if name then _G[name]=f end
    return f
end
function obj:CreateFontString() return CreateFrame() end
function obj:CreateTexture() return CreateFrame() end
GameFontNormal=obj
UIParent=obj
SlashCmdList={}
local class,secret,hp,form,assisted,visible="MAGE",{},1509,3,false,true
function issecretvalue(v) return v==secret end
function UnitClass() return "德鲁伊",class end
function InCombatLockdown() return locked end
function UnitAffectingCombat() return locked end
function UnitHealth() return hp end
function UnitHealthMax() return 1509 end
function UnitIsDeadOrGhost(unit) return unit=="player" and hp==0 end
function UnitCanAttack() return true end
function UnitExists(u) return u=="player" or u=="target" end
function GetShapeshiftFormID() return 1 end
function GetShapeshiftFormInfo(i) if i==form then return 0,true,true,768 end end
function GetNumShapeshiftForms() return 3 end
function GetUnitSpeed() return 0 end
function GetTime() return now end
local spells={"猎豹形态","潜行","斜掠","爪击","撕碎","割裂","凶猛撕咬","回春术","愈合","治疗之触","扫击"}
C_SpellBook={
    GetNumSpellBookSkillLines=function() return 1 end,
    GetSpellBookSkillLineInfo=function() return {numSpellBookItems=#spells,itemIndexOffset=0} end,
    GetSpellBookItemInfo=function(i) return {spellID=i,name=spells[i],itemType=1,iconID=i} end,
    IsSpellBookItemLowRank=function(i) return i==11 end,
}
C_Spell={GetSpellName=function(id) if id==768 then return spells[1] elseif id==99 then return "系统辅助" end end}
C_AssistedCombat={IsAvailable=function() return assisted end, GetActionSpell=function() return 99 end}
C_Map={GetBestMapForUnit=function() return 1437 end,GetPlayerMapPosition=function() return {x=.45,y=.23} end}
function GetPlayerFacing() return 1 end
local dir="直行   53 码"
DeckAtlasCompass={IsVisible=function() return visible end,title={GetText=function() return dir end},
    detail={GetText=function() return "150码  归还雕像" end},arrow={IsVisible=function() return true end}}
local keys={F7="JUMP",F8="TOGGLEAUTORUN"}
function GetBindingKey(cmd) if cmd=="TOGGLEAUTORUN" then return "F8" end end
function GetBindingAction(k) return keys[k] or "" end
function SetOverrideBinding(_,_,k,cmd) assert(not locked and not keys[k]); keys[k]=cmd end
function ClearOverrideBindings() assert(not locked);keys.F9=nil end
for line in io.lines("FeralPilot/FeralPilot.toc") do
    if line:match("%.lua$") then assert(loadfile("FeralPilot/"..line))("FeralPilot",P) end
end
local c=frames[1]
local function event(e)
    assert(c.events[e])
    c.scripts.OnEvent(c,e)
end
local function tick() now=now+.21; c.scripts.OnUpdate(c,.21) end
local function cmd(s) SlashCmdList.FERALPILOT(s) end
event("PLAYER_LOGIN")
check(not FeralPilotPanel)
class,locked="DRUID",true
event("PLAYER_LOGIN")
check(not FeralPilotPanel)
locked=false
event("PLAYER_REGEN_ENABLED")
local panel=FeralPilotPanel
check(panel and panel.title.text=="直行")
check(#P.order==12)
for _,k in ipairs(P.order) do
    local b=panel.buttons[k]
    check(b.template=="SecureActionButtonTemplate" and b.scripts.OnClick==nil)
    check(b.attrs.type1~=nil and b.attrs.useOnKeyDown==false)
    check(_G["BINDING_NAME_CLICK FeralPilot_"..k..":LeftButton"])
end
local attrs=panel.buttons.chain.attrs
check(attrs.macrotext1:find("form:3",1,true))
check(attrs.macrotext1:find("reset=target/8 斜掠, 爪击, 爪击, 爪击",1,true))
check(not attrs.type2)
check(panel.buttons.rip.attrs.spell1=="割裂")
check(panel.buttons.attack.attrs.macrotext2=="/stopattack")
for _,k in ipairs({"rejuv","regrowth","touch"}) do
    local m=panel.buttons[k].attrs.macrotext1
    check(m=="/stopattack\n/cancelform [form]\n/cast [@player] "..panel.book[k].name)
end
dir="左转45°   23 码";tick()
check(panel.title.text:find("停下"))
visible=false;tick()
check(panel.title.text=="野德领航")
check(not P.bindRun("F7") and keys.F7=="JUMP")
check(P.bindRun("F9") and P.runKey()=="F9")
check(not P.bindRun("F10"))
local before=protectedChanges
locked=true
event("PLAYER_REGEN_DISABLED")
check(not P.bindRun("OFF") and keys.F9=="TOGGLEAUTORUN")
assisted=true
event("SPELLS_CHANGED")
cmd("hide")
hp=599;tick()
check(panel.shown and panel.title.text:find("低血") and panel.health.text=="40%")
hp=secret;tick()
check(panel.title.text:find("不可读") and panel.health.text=="未知")
check(protectedChanges==before and not attrs.type2)
locked=false
event("PLAYER_REGEN_ENABLED")
check(not panel.shown and attrs.type2=="spell" and attrs.spell2==99)
cmd("show");cmd("run off")
check(P.runKey()=="F8" and keys.F9==nil and keys.F7=="JUMP")
hp=0;event("PLAYER_DEAD")
check(panel.title.text:find("倒地"))
hp=1509;event("PLAYER_ALIVE")
form=nil;event("SPELLS_CHANGED");tick()
check(not attrs.type2 and not attrs.type1 and not attrs.macrotext1)
form=3;cmd("scan")
check(attrs.type1=="macro")
cmd("hp 76");cmd("scale 1.2")
check(panel.scale==1.2 and FeralPilotDB.threshold==76)
cmd("reset");check(panel.scale==1 and panel.shown)
event("PLAYER_LEAVING_WORLD"); tick()
event("PLAYER_ENTERING_WORLD")
check(panel.shown)
print("Integration OK ("..checks.." assertions)")
