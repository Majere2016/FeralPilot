-- Run from the repository root with Lua 5.1. No game client required.
local P, restricted = {}, {}
function P.read(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if not ok or a == restricted or b == restricted then return nil end
    return a, b
end
assert(loadfile("FeralPilot/Nav.lua"))("FeralPilot", P)

local visible, arrow, dead, inWorld, lockdown = true, true, false, true, false
local speed, moving, facing, map = 0, false, 0, 1437
local point = {x=.347, y=.4618}
function InCombatLockdown() return lockdown end
function UnitIsDeadOrGhost() return dead end
function IsPlayerInWorld() return inWorld end
function GetPlayerFacing() return facing end
function GetUnitSpeed() return speed end
function IsPlayerMoving() return moving end
C_Map = {
    GetBestMapForUnit=function() return map end,
    GetPlayerMapPosition=function() return point end,
}
local straight, route = "直行   26 码", "126码  发现历史"
local title, detail = straight, route
local compass = {
    IsVisible=function() return visible end,
    arrow={IsVisible=function() return arrow end},
    title={GetText=function() return title end},
    detail={GetText=function() return detail end},
}
local count = 0
local function check(now, expected, level, combat)
    local r, extra = P.navigation(now, combat or false)
    assert(type(r) == "table" and extra == nil)
    assert(r.straight == expected and (not level or r.level == level),
        tostring(title).." / "..tostring(detail).." -> "..r.level.." "..r.title.." "..r.detail)
    assert(r.title ~= "" and r.detail ~= "")
    local _, chars = r.detail:gsub("[^\128-\191]", "")
    assert(chars <= 22, r.detail)
    count = count + 1
    return r
end

check(0, false, "idle")
DeckAtlasCompass = compass
check(1, true, "info")
check(10, true, "info") -- a stationary player has no movement intent
visible = false
check(11, false, "idle")
visible, arrow = true, false
check(12, false, "stop")
arrow = true
detail = "余程 201 码  湿地"
title = "直行   16 码"
check(13, true)
title = "直行   15 码"
check(14, false, "warn")
title, detail = straight, "12码  任务"
check(15, false, "warn")
title, detail = straight, "153码  |cffff7d13地下城前置 小鳄鱼皮|r"
check(16, true)

for _, s in ipairs({"左转45°   52 码", "右偏20°   22 码", "回头   110 码",
    "已到达", "已到附近 · 9码", "偏离路线，重新规划", "正在规划路线", "下一段  东  45 码",
    "无可靠通路，请换点", "直行", "直行 27 码 ？", restricted}) do
    title = s
    check(17, false)
end
title = straight
for _, s in ipairs({"|cffff8056有怪|r 126码  发现历史", "余程 90 码  |cffff8056注意野怪|r",
    "余程 127 码  无怪物资料", "余程 56 码  查询刷新点", "部分 100码  地图目标",
    "至附近 75码  地图目标", "末段缺 43 码  ·  已规划 500 码", "到路边 309 码  湿地",
    "任务目标坐标待更新", "前方需游泳 · 余55码", "前方落差，先确认 · 余82码",
    "前方升降梯 · 余38码", "木栏 · 靠桥中间", "沟壑 · 确认落脚点", "80码 · 乘船至奥伯丁",
    "换乘后自动继续", "找萨纳斯传送 · 50码", "", restricted}) do
    detail = s
    check(18, false, "stop")
end
detail = route
speed = 7
DeckAtlasDB = {questFocus=299}
check(20, true)
check(22, true)
assert(check(22.1, false, "stop").title:find("卡住"))
check(22.2, false, "stop")
point.x = .348
check(22.3, true)
facing = .25
check(24, true)
check(25.5, true)
DeckAtlasDB.questFocus = 943
check(26.5, true)
map = 1417
check(30, true)
facing = .01
check(31, true)
facing = 2*math.pi - .01
assert(check(33.1, false).title:find("卡住"))
speed = 0
check(34, true)
moving = true
check(35, true)
check(37.1, false, "stop")
check(38, false, "stop", true)
check(41, true)
lockdown = true
check(42, false, "stop")
lockdown, dead = false, true
check(43, false, "stop")
dead = false
check(50, true)
inWorld = false
check(51, false, "stop")
inWorld = true
check(60, true)
P.resetNav()
check(64, true)
visible = false
assert(check(65, false, "stop").title:find("罗盘消失"))
check(66, false, "stop")
moving = false
check(67, false, "idle")
moving = true
check(68, false, "idle")
visible = true
check(70, true)
point = {x=0, y=0}
check(71, false)
point = {GetXY=function() return .35, .5 end}
check(76, true)
point = {GetXY=function() error("unavailable") end}
check(77, false)
point = {x=.3, y=restricted}
check(78, false)
point = {x=.3, y=.4}
facing = restricted
check(79, false)
facing, map = 0, nil
check(80, false)
print("nav: "..count.." compass, risk, movement and reset checks passed")
