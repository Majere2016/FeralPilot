-- From the repository root: lua5.1 tests/combat.lua
local P,secret={},{}
local function checked(ok,...)
    if not ok then return nil end
    for i=1,select("#",...) do if select(i,...)==secret then return nil end end
    return ...
end
function P.read(fn,...)
    if type(fn)~="function" then return nil end
    return checked(pcall(fn,...))
end

local hp,max,combat,dead,speed,form=1000,1000,false,false,0,1
local hostile,targetDead=true,false
local cast,channel,plates=nil,nil,{}
function UnitHealth() return hp end
function UnitHealthMax() return max end
function UnitIsDeadOrGhost(u)
    if u=="player" then return dead end
    if u=="target" then return targetDead end
    return plates[u] and plates[u].dead or false
end
function UnitAffectingCombat(u)
    if u=="player" then return combat end
    return plates[u] and plates[u].combat
end
function UnitExists(u) return plates[u]~=nil end
function UnitIsUnit(a,b)
    assert(b=="player")
    local p=plates[a:gsub("target$","")]
    if p then return p.onMe end
end
function UnitThreatSituation(_,u) return plates[u].threat end
function UnitCanAttack(_,u)
    if u=="target" then return hostile end
    return plates[u] and not plates[u].friendly
end
function GetUnitSpeed() return speed end
function UnitCastingInfo() return cast,secret end
function UnitChannelInfo() return channel end
function GetShapeshiftFormID() return form end
function GetShapeshiftForm() return form==nil and 3 or 0 end
function GetShapeshiftFormInfo(i) assert(i==3); return nil,true,true,768 end
local book={}
for k,name in pairs({cat="猎豹形态",prowl="潜行",rake="扫击",claw="爪击",shred="撕碎",
    rip="撕扯",bite="凶猛撕咬",attack="自动攻击",regrowth="愈合",rejuv="回春术",touch="治疗之触"}) do
    book[k]={name=name,id=k=="cat" and 768 or 100}
end
assert(loadfile("FeralPilot/Combat.lua"))("FeralPilot",P)
local ticks=0
local function chars(str) return select(2,str:gsub("[^\128-\191]","")) end
local function check(level,pick,part,threshold,spells)
    ticks=ticks+1
    spells=spells or book
    local a,extra=P.advice(ticks/5,spells,threshold)
    assert(type(a)=="table" and extra==nil)
    assert(a.level==level and a.pick==pick and (not pick or spells[pick]),
        ("tick %d expected %s/%s got %s/%s %s"):format(ticks,level,tostring(pick),a.level,tostring(a.pick),a.title))
    assert(not part or a.title:find(part,1,true),a.title)
    assert(type(a.dead)=="boolean" and type(a.combat)=="boolean")
    assert(a.hp==nil or (a.hp>=0 and a.hp<=100))
    assert(chars(a.title)<=14 and chars(a.detail)<=22)
    return a
end
assert(check("idle").hp==100)
dead,hp=true,secret
assert(check("stop",nil,"倒地").dead)
dead=false
assert(check("stop",nil,"不可读").hp==nil)
hp=0
check("stop",nil,"零")
hp,max=800,0
check("stop",nil,"不可读")
max=1000
check("idle")
hp=700
check("idle")
hp=699
check("stop","regrowth","退形")
speed=5
check("stop","rejuv")
speed=secret
check("stop","rejuv")
speed=0
check("stop","touch",nil,nil,{touch=book.touch})
check("stop",nil,nil,nil,{})
cast,form="愈合",0
check("warn",nil,"治疗")
hp=secret
check("stop",nil,"不可读")
hp,cast=899,nil
check("warn","regrowth","九成")
hp=900
check("idle")
hp=750
check("stop","regrowth",nil,80)
hp,channel=1000,"治疗之触"
check("warn",nil,"治疗")
combat=true
check("warn",nil,"治疗")
channel=nil
check("info",nil,"猫形态")
form=1
assert(check("info",nil,"条件").combat)

local function text(s)
    return {value=s,GetText=function(self) return self.value end}
end
local panel={state=text("即时建议"),title=text("野性战斗  /  输出 · 单体"),
    cards={{title=text("扫击"),frame={IsShown=function() return true end}}},
    visible=true,IsVisible=function(self) return self.visible end}
BattleLensPanel=panel
check("info","rake","即时")
BattleLensPanel={IsVisible=panel.IsVisible,visible=true,state=5}
check("info",nil,"条件")
BattleLensPanel=panel
form=nil
check("info","rake","即时")
form=1
for _,state in ipairs({"条件卡","受限 · 条件卡","系统提示","待刷新 · 条件卡",secret}) do
    panel.state.value=state
    check("info",nil,"条件")
end
panel.state.value="即时建议"
panel.visible=false
check("info",nil,"条件")
panel.visible=true
panel.title.value="野性战斗  /  治疗 · 单体"
check("info",nil,"条件")
panel.title.value="野性战斗  /  输出 · 单体"
panel.cards[1].frame.IsShown=function() return false end
check("info",nil,"条件")
panel.cards[1].frame=nil
panel.cards[1].title.value="撕碎"
check("info","shred","即时")
check("info",nil,"条件",nil,{claw=book.claw})
panel.cards[1].title.value="愈合"
check("info",nil,"条件")
panel.cards[1].title.value="爪击"
targetDead=true
check("warn",nil,"目标")
targetDead,hostile=false,secret
check("warn",nil,"目标")
hostile=true
plates.nameplate1={onMe=true,combat=true}
plates.nameplate2={onMe=true,friendly=true}
plates.nameplate3={onMe=true,dead=true}
plates.nameplate4={onMe=false,combat=true}
check("info","claw")
plates.nameplate40={threat=3}
check("stop",nil,"多名")
hp=600
check("stop","rejuv","多怪低血")
check("stop",nil,"多怪低血",nil,{regrowth=book.regrowth})
cast="愈合"
check("warn",nil,"正在治疗")
cast=nil
hp=820
check("stop","rejuv","撤离")
hp=900
check("stop",nil,"多名")
plates.nameplate40={onMe=secret,combat=true,threat=secret}
check("warn",nil,"周围")
plates={}
check("info","claw")
cast="愈合"
check("warn",nil,"治疗")
cast=nil
hp=secret
check("stop",nil,"不可读")
hp,combat=1000,false
check("idle")
print(("Combat OK (%d advice snapshots)"):format(ticks))
