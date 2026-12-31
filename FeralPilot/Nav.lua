local _, P = ...

-- DeckAtlas 0.11 exposes a named compass, but no public route object.
-- Never reuse hidden text or treat the total route length as the next leg.
local read = P.read
local anchor, guiding

function P.resetNav()
    anchor, guiding = nil, nil
end

local function result(level, title, detail, straight)
    return {level=level, title=title, detail=detail, straight=straight == true}
end

local function pause(level, title, detail)
    P.resetNav()
    return result(level, title, detail)
end

local function number(n)
    return type(n) == "number" and n > -math.huge and n < math.huge
end

local function textOf(label)
    local s = label and read(label.GetText, label)
    if type(s) ~= "string" then return "" end
    return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):match("^%s*(.-)%s*$"))
end

local function focus()
    return DeckAtlasDB and DeckAtlasDB.questFocus
end

local function coordinates(v)
    if v.GetXY then return v:GetXY() end
    return v.x, v.y
end

-- A visible instruction by itself is not evidence of movement. Compare
-- actual map positions and headings while the client reports movement.
local function progress(now)
    local map = read(C_Map and C_Map.GetBestMapForUnit, "player")
    local facing = read(GetPlayerFacing)
    if not number(now) or not number(map) or map <= 0 or not number(facing) then return end
    local v = read(C_Map.GetPlayerMapPosition, map, "player")
    if not v then return end
    local x, y = read(coordinates, v)
    if not number(x) or not number(y) or x < 0 or y < 0 or x > 1 or y > 1 or (x == 0 and y == 0) then return end

    local speed = read(GetUnitSpeed, "player")
    local moving = read(IsPlayerMoving)
    if not number(speed) and moving == nil then return end
    if not (number(speed) and speed > 0) and not moving then
        P.resetNav()
        return "idle"
    end
    local quest = read(focus)
    local a = anchor
    -- 0.01% of the Wetlands map is about 0.4 yd. Ignore tiny position
    -- jitter. cos handles a change of facing across north (2*pi to 0).
    if not a or now < a.time or map ~= a.map or quest ~= a.quest
        or (x-a.x)^2 + (y-a.y)^2 >= 1e-8 or math.cos(facing-a.facing) < .9962 then
        anchor = {time=now, map=map, quest=quest, x=x, y=y, facing=facing}
    elseif now - a.time > 2 then
        return "stuck"
    end
    return "moving"
end

local warnings = {
    {"有怪", "附近有怪，先停下观察"},
    {"注意野怪", "附近有怪，先停下观察"},
    {"无怪物资料", "缺少野怪资料，先观察周围"},
    {"查询刷新点", "等待野怪资料更新"},
    {"末段缺", "末段路线不完整，检查地图"},
    {"到路边", "后续通路未知，检查地图"},
    {"部分 ", "路线不完整，检查地图"},
    {"至附近", "只到目标附近，确认入口"},
    {"木栏", "检查木栏和桥面"},
    {"沟壑", "确认沟壑边缘和落脚点"},
    {"落差", "前方有落差，确认落脚点"},
    {"游泳", "检查水域和上岸位置"},
    {"升降梯", "确认升降梯位置"},
    {"换乘", "确认换乘和下车位置"},
    {"传送", "确认传送位置"},
}

function P.navigation(now, combat)
    if combat or read(InCombatLockdown) then
        return pause("stop", "战斗中，先停下", "脱战后再核对路线")
    end
    if read(UnitIsDeadOrGhost, "player") or read(UnitExists, "player") == false
        or read(IsPlayerInWorld) == false then
        return pause("stop", "暂停导航", "等待角色回到场景")
    end
    local hud = DeckAtlasCompass
    if not hud or not read(hud.IsVisible, hud) then
        if guiding then
            local speed = read(GetUnitSpeed, "player")
            if speed ~= 0 or read(IsPlayerMoving) then
                anchor = nil
                return result("stop", "罗盘消失，先停下", "核对路线后再开启自动奔跑")
            end
        end
        return pause("idle", "先停下", "未显示导航，请核对地图")
    end
    local title, detail = textOf(hud.title), textOf(hud.detail)
    if title == "已到达" or title:find("^已到附近") then
        return pause("stop", "到达附近，先停下", "确认任务目标和交互位置")
    end
    if detail == "任务目标坐标待更新" then
        return pause("stop", "先停下", "等待任务坐标更新")
    end
    for _, warning in ipairs(warnings) do
        if detail:find(warning[1], 1, true) then
            return pause("stop", "先停下", warning[2])
        end
    end
    if title:find("^左偏") or title:find("^左转") or title:find("^右偏")
        or title:find("^右转") or title:find("^回头") then
        return pause("warn", "先停下再转向", "按罗盘调整朝向")
    end

    -- Recognize only the plain quest and waypoint forms. Other text
    -- includes transfers, manual instructions and changing route states.
    local leg = tonumber(title:match("^直行%s+(%d+)%s*码$"))
    local remaining, label = detail:match("^(%d+)%s*码%s+(.+)$")
    if not remaining then remaining, label = detail:match("^余程%s*(%d+)%s*码%s+(.+)$") end
    remaining = tonumber(remaining)
    if not number(leg) or not number(remaining) or label:find("^·")
        or (hud.arrow and not read(hud.arrow.IsVisible, hud.arrow)) then
        return pause("stop", "先停下", "等待明确的路线指引")
    end
    if leg <= 15 or remaining <= 15 then
        return pause("warn", "接近路点，先停下", "确认下一段方向")
    end
    local state = progress(now)
    if not state then
        return pause("stop", "先停下", "无法确认位置或朝向")
    end
    if state == "stuck" then
        return result("stop", "可能卡住，先停下", "两秒未前进，检查障碍物")
    end
    guiding = true
    return result("info", "直行", string.format("下一路点约%d码，留意周围", math.min(leg, 999999)), true)
end
