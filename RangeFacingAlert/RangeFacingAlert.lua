local addonName, ns = ...

-- Range & Facing Alert
-- The game already tells us why an ability failed: it fires UI_ERROR_MESSAGE
-- with a localized string. We match that string against Blizzard's own
-- global-string constants (so it works in any client language), plus a
-- substring fallback, and turn the small red error text into a big warning.
-- No combat log, no range polling, no protected calls.

local PREFIX = "|cffd4a85a[RFA]|r "

local DEFAULTS = {
    enabled = true,
    onlyInCombat = true, -- warnings only while fighting (default on)
    sound = true,
    debug = false,
    size = 44,
    duration = 1.4,
    language = "auto", -- auto | en | zh
    showRange = true,
    showFacing = true,
    showClose = true,
    showBehind = true,
    point = "CENTER",
    relPoint = "CENTER",
    x = 0,
    y = 180,
}

local db
local RegisterSettings -- forward declaration; defined with the settings panel below

local function IsChinese()
    if db and db.language == "zh" then return true end
    if db and db.language == "en" then return false end
    local locale = GetLocale and GetLocale() or ""
    return locale == "zhCN" or locale == "zhTW"
end

local function L(en, zh)
    return IsChinese() and zh or en
end

local WARNINGS = {
    range = {
        en = "TOO FAR  -  MOVE CLOSER",
        zh = "距离太远 - 靠近目标",
        r = 1.0, g = 0.25, b = 0.2,
    },
    facing = {
        en = "WRONG WAY  -  FACE THE TARGET",
        zh = "方向不对 - 面对目标",
        r = 1.0, g = 0.75, b = 0.1,
    },
    close = {
        en = "TOO CLOSE  -  BACK UP",
        zh = "距离太近 - 后退一点",
        r = 0.35, g = 0.8, b = 1.0,
    },
    behind = {
        en = "WRONG POSITION  -  GET BEHIND",
        zh = "位置不对 - 绕到背后",
        r = 1.0, g = 0.75, b = 0.1,
    },
}

-- Exact matches from Blizzard global strings. These are already localized
-- by the client, so a zhCN client matches zhCN error text automatically.
local exactMatch = {}
local function AddExact(globalName, kind)
    local value = _G[globalName]
    if type(value) == "string" and value ~= "" then
        exactMatch[value] = kind
    end
end

AddExact("ERR_OUT_OF_RANGE", "range")            -- Out of range.
AddExact("ERR_SPELL_OUT_OF_RANGE", "range")      -- Out of range.
AddExact("SPELL_FAILED_OUT_OF_RANGE", "range")   -- Out of range
AddExact("ERR_BADATTACKPOS", "range")            -- You are too far away!
AddExact("ERR_BADATTACKFACING", "facing")        -- You are facing the wrong way!
AddExact("SPELL_FAILED_UNIT_NOT_INFRONT", "facing") -- Target needs to be in front of you
AddExact("SPELL_FAILED_NOT_INFRONT", "facing")   -- You must be in front of your target
AddExact("SPELL_FAILED_TOO_CLOSE", "close")      -- Target too close
AddExact("SPELL_FAILED_NOT_BEHIND", "behind")    -- You must be behind your target
AddExact("SPELL_FAILED_UNIT_NOT_BEHIND", "behind") -- Target needs to be behind you

-- Substring fallback, in case Forever uses a string we did not list.
-- Checked in order: close first so "too close" never reads as range.
local FALLBACKS = {
    { kind = "close", patterns = { "too close", "目标太近", "距离太近", "太近了" } },
    { kind = "facing", patterns = {
        "facing the wrong way", "in front of you", "must be in front",
        "面朝错误", "方向不对", "必须在你面前", "在你面前", "背对",
    } },
    { kind = "behind", patterns = { "behind your target", "behind you", "目标背后", "在你背后" } },
    { kind = "range", patterns = {
        "out of range", "too far away", "not in range",
        "超出范围", "超出射程", "距离太远", "不在射程", "射程之外", "太远了",
    } },
}

local function Classify(message)
    if type(message) ~= "string" then return nil end
    if type(issecretvalue) == "function" and issecretvalue(message) then
        return nil -- secret string: cannot compare it, do not try
    end
    local kind = exactMatch[message]
    if kind then return kind end
    local lower = string.lower(message)
    for _, entry in ipairs(FALLBACKS) do
        for _, pattern in ipairs(entry.patterns) do
            if string.find(lower, pattern, 1, true) then
                return entry.kind
            end
        end
    end
    return nil
end

-- Display frame ------------------------------------------------------------

local frame = CreateFrame("Frame", nil, UIParent)
frame:SetSize(760, 96)
frame:SetFrameStrata("HIGH")
frame:SetClampedToScreen(true)
frame:EnableMouse(false) -- never block clicks while playing
frame:Hide()

local bg = frame:CreateTexture(nil, "BACKGROUND")
bg:SetAllPoints(frame)
bg:SetColorTexture(0, 0, 0, 0.45)

local text = frame:CreateFontString(nil, "OVERLAY")
text:SetPoint("CENTER", frame, "CENTER", 0, 0)
text:SetJustifyH("CENTER")

local function ApplyFont()
    -- Reuse the client's own font so Chinese text renders on a zhCN client.
    local fontPath = GameFontNormal and GameFontNormal:GetFont()
    if fontPath then
        text:SetFont(fontPath, db and db.size or DEFAULTS.size, "OUTLINE")
    else
        text:SetFontObject(GameFontNormalLarge)
    end
end

local function ApplyPosition()
    frame:ClearAllPoints()
    frame:SetPoint(db.point, UIParent, db.relPoint, db.x, db.y)
end

local hideAt = 0
local lastSoundAt = 0
local unlocked = false

local function ShowWarning(kind)
    local warning = WARNINGS[kind]
    if not warning then return end
    text:SetText(IsChinese() and warning.zh or warning.en)
    text:SetTextColor(warning.r, warning.g, warning.b)
    ApplyFont()
    frame:SetAlpha(1)
    frame:Show()
    hideAt = GetTime() + (db.duration or DEFAULTS.duration)

    if db.sound and GetTime() - lastSoundAt > 0.9 then
        lastSoundAt = GetTime()
        if SOUNDKIT and SOUNDKIT.RAID_WARNING then
            PlaySound(SOUNDKIT.RAID_WARNING, "Master")
        end
    end
end

frame:SetScript("OnUpdate", function(self)
    if unlocked then return end
    local now = GetTime()
    if now >= hideAt then
        self:Hide()
    elseif hideAt - now < 0.35 then
        self:SetAlpha((hideAt - now) / 0.35)
    else
        -- gentle pulse so it catches the eye without strobing
        self:SetAlpha(0.85 + 0.15 * math.sin(now * 10))
    end
end)

-- Dragging, only while unlocked ---------------------------------------------

frame:SetMovable(true)
frame:RegisterForDrag("LeftButton")
frame:SetScript("OnDragStart", function(self)
    if unlocked then self:StartMoving() end
end)
frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relPoint, x, y = self:GetPoint()
    db.point, db.relPoint, db.x, db.y = point, relPoint, x, y
end)

local function SetUnlocked(value)
    unlocked = value
    frame:EnableMouse(value)
    if value then
        text:SetText(IsChinese() and "拖动我到合适的位置" or "Drag me, then /rfa lock")
        text:SetTextColor(1, 1, 1)
        ApplyFont()
        frame:SetAlpha(1)
        frame:Show()
    else
        frame:Hide()
    end
end

-- Events ---------------------------------------------------------------------

local events = CreateFrame("Frame")

function events:ADDON_LOADED(loaded)
    if loaded ~= addonName then return end
    RangeFacingAlertDB = RangeFacingAlertDB or {}
    db = RangeFacingAlertDB
    for key, value in pairs(DEFAULTS) do
        if db[key] == nil then db[key] = value end
    end
    ns.db = db
    ApplyPosition()
    ApplyFont()
    RegisterSettings()
    self:UnregisterEvent("ADDON_LOADED")
end

function events:PLAYER_LOGIN()
    print(PREFIX .. (IsChinese()
        and "已加载。技能因距离/方向失败时会大字警告。/rfa 查看命令。"
        or "loaded. Big warning on range/facing failures. /rfa for commands."))
end

function events:UI_ERROR_MESSAGE(messageType, message)
    -- Modern clients pass (messageType, message); very old ones passed
    -- only the message. Handle both.
    if type(messageType) == "string" and message == nil then
        message = messageType
        messageType = nil
    end

    if db and db.debug then
        local shown = "<secret>"
        if type(message) == "string"
            and not (type(issecretvalue) == "function" and issecretvalue(message)) then
            shown = message
        end
        print(PREFIX .. "debug type=" .. tostring(messageType) .. " msg=" .. shown)
    end

    if not db or not db.enabled then return end

    if db.onlyInCombat then
        local inCombat = UnitAffectingCombat and UnitAffectingCombat("player")
        -- If the answer ever comes back secret, show the warning rather
        -- than silently swallowing it.
        local secret = type(issecretvalue) == "function" and issecretvalue(inCombat)
        if not secret and not inCombat then return end
    end

    local kind = Classify(message)

    -- If the message itself was secret, ask the game for the plain text
    -- belonging to this message type and classify that instead.
    if not kind and messageType ~= nil and type(GetGameMessageInfo) == "function" then
        local ok, infoText = pcall(GetGameMessageInfo, messageType)
        if ok then
            kind = Classify(infoText)
        end
    end

    local KIND_SETTING = {
        range = "showRange", facing = "showFacing",
        close = "showClose", behind = "showBehind",
    }
    if kind and db[KIND_SETTING[kind]] ~= false then
        ShowWarning(kind)
    end
end

events:SetScript("OnEvent", function(self, event, ...)
    if self[event] then
        self[event](self, ...)
    end
end)

events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("UI_ERROR_MESSAGE")


-- Settings panel (Esc > Options > AddOns) ------------------------------------
-- Native vertical layout; each control binds straight to a key in db, so
-- the panel, slash commands and SavedVariables can never drift apart.

local settingsCategory
local PrintHelp

local function RegisterSettingsInternal()
    local category = Settings.RegisterVerticalLayoutCategory(
        L("Range & Facing Alert", "距离与方向警告"))
    settingsCategory = category

    local function Checkbox(key, en, zh, tipEn, tipZh)
        local setting = Settings.RegisterAddOnSetting(category,
            "RangeFacingAlert_" .. key, key, db,
            Settings.VarType.Boolean, L(en, zh), DEFAULTS[key])
        Settings.CreateCheckbox(category, setting, L(tipEn, tipZh))
        return setting
    end

    local function Slider(key, en, zh, minValue, maxValue, step, format, tipEn, tipZh, onChanged)
        local setting = Settings.RegisterAddOnSetting(category,
            "RangeFacingAlert_" .. key, key, db,
            Settings.VarType.Number, L(en, zh), DEFAULTS[key])
        local options = Settings.CreateSliderOptions(minValue, maxValue, step)
        if MinimalSliderWithSteppersMixin and options.SetLabelFormatter then
            options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right,
                function(value) return string.format(format, value) end)
        end
        Settings.CreateSlider(category, setting, options, L(tipEn, tipZh))
        if onChanged and setting.SetValueChangedCallback then
            setting:SetValueChangedCallback(onChanged)
        end
        return setting
    end

    Checkbox("enabled", "Enabled", "启用",
        "Show warnings when an ability fails for range or facing.",
        "技能因距离或方向失败时显示警告。")
    Checkbox("onlyInCombat", "Only in combat", "仅战斗中",
        "Only warn while you are in combat. Out-of-combat failures (e.g. a pull that is out of range) stay quiet.",
        "仅在战斗中警告。脱战时的失败（例如开怪距离不够）不会提示。")
    Checkbox("sound", "Play sound", "播放音效",
        "Raid-warning sound with the warning (throttled).",
        "警告时播放音效（有节流，不会连响）。")
    Checkbox("showRange", "Warn: too far", "警告：距离太远",
        "Target out of range / too far away.", "目标超出距离。")
    Checkbox("showFacing", "Warn: wrong facing", "警告：方向不对",
        "Facing the wrong way / target must be in front of you.",
        "面朝错误方向 / 目标必须在你面前。")
    Checkbox("showClose", "Warn: too close", "警告：距离太近",
        "Target too close (e.g. Feral Charge minimum range).",
        "目标太近（例如野性冲锋的最小距离）。")
    Checkbox("showBehind", "Warn: wrong position", "警告：位置不对",
        "Must be behind your target.", "必须在目标背后。")

    Slider("size", "Text size", "文字大小", 24, 72, 2, "%d",
        "Warning text size.", "警告文字大小。",
        function() ApplyFont() end)
    Slider("duration", "Show for (seconds)", "显示时长（秒）", 0.6, 3.0, 0.1, "%.1f",
        "How long the warning stays on screen.", "警告停留时间。")

    Checkbox("debug", "Debug: print error messages", "调试：打印错误信息",
        "Print every UI error message to chat. Use this if a failure does not trigger a warning, and send the line to the author.",
        "把每条界面错误信息打印到聊天框。如果某次失败没有触发警告，打开它并把那一行发给作者。")

    Settings.RegisterAddOnCategory(category)
end

function RegisterSettings()
    if not Settings or not Settings.RegisterVerticalLayoutCategory
        or not Settings.RegisterAddOnSetting then
        return -- older client: slash commands still work
    end
    local ok, err = pcall(RegisterSettingsInternal)
    if not ok and db and db.debug then
        print(PREFIX .. "settings panel failed: " .. tostring(err))
    end
end

local function OpenSettings()
    if settingsCategory and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(settingsCategory:GetID())
    else
        PrintHelp()
    end
end
ns.OpenSettings = OpenSettings

-- Addon Compartment (minimap addon menu) entry; names must be global and
-- match the TOC fields.
function RangeFacingAlert_OnAddonCompartmentClick()
    OpenSettings()
end

function RangeFacingAlert_OnAddonCompartmentEnter(addonName, menuButtonFrame)
    GameTooltip:SetOwner(menuButtonFrame or UIParent, "ANCHOR_LEFT")
    GameTooltip:SetText(L("Range & Facing Alert", "距离与方向警告"))
    GameTooltip:AddLine(L("Click to open settings. /rfa test previews a warning.",
        "点击打开设置。/rfa test 预览警告。"), 1, 1, 1)
    GameTooltip:Show()
end

function RangeFacingAlert_OnAddonCompartmentLeave()
    GameTooltip:Hide()
end

-- Slash commands ---------------------------------------------------------------

function PrintHelp()
    print(PREFIX .. "commands:")
    print("  /rfa                            - open settings")
    print("  /rfa test [range|facing|close]  - preview a warning")
    print("  /rfa lang auto|en|zh            - warning language")
    print("  /rfa combat                     - toggle only-in-combat (now " .. (db.onlyInCombat and "on" or "off") .. ")")
    print("  /rfa unlock | lock              - move the warning")
    print("  /rfa size <24-72>               - text size (now " .. tostring(db.size) .. ")")
    print("  /rfa sound                      - toggle sound (now " .. (db.sound and "on" or "off") .. ")")
    print("  /rfa on | off                   - enable/disable (now " .. (db.enabled and "on" or "off") .. ")")
    print("  /rfa debug                      - print every error message to chat (now " .. (db.debug and "on" or "off") .. ")")
    print("  /rfa reset                      - back to defaults")
end

SLASH_RANGEFACINGALERT1 = "/rfa"
SlashCmdList["RANGEFACINGALERT"] = function(input)
    local cmd, arg = string.match(string.lower(input or ""), "^%s*(%S*)%s*(%S*)")
    if cmd == "" or cmd == "config" or cmd == "settings" or cmd == "options" then
        OpenSettings()
    elseif cmd == "help" then
        PrintHelp()
    elseif cmd == "lang" then
        if arg == "auto" or arg == "en" or arg == "zh" then
            db.language = arg
            ShowWarning("range")
        else
            print(PREFIX .. "usage: /rfa lang auto|en|zh")
        end
    elseif cmd == "test" then
        ShowWarning(WARNINGS[arg] and arg or "range")
    elseif cmd == "unlock" then
        SetUnlocked(true)
    elseif cmd == "lock" then
        SetUnlocked(false)
        print(PREFIX .. "locked.")
    elseif cmd == "size" then
        local size = tonumber(arg)
        if size and size >= 24 and size <= 72 then
            db.size = size
            ApplyFont()
            ShowWarning("range")
        else
            print(PREFIX .. "size must be 24-72.")
        end
    elseif cmd == "combat" then
        db.onlyInCombat = not db.onlyInCombat
        print(PREFIX .. "only in combat " .. (db.onlyInCombat and "on." or "off."))
    elseif cmd == "sound" then
        db.sound = not db.sound
        print(PREFIX .. "sound " .. (db.sound and "on" or "off") .. ".")
    elseif cmd == "on" then
        db.enabled = true
        print(PREFIX .. "on.")
    elseif cmd == "off" then
        db.enabled = false
        frame:Hide()
        print(PREFIX .. "off.")
    elseif cmd == "debug" then
        db.debug = not db.debug
        print(PREFIX .. "debug " .. (db.debug and "on - every UI error prints to chat." or "off."))
    elseif cmd == "reset" then
        for key, value in pairs(DEFAULTS) do
            db[key] = value
        end
        ApplyPosition()
        ApplyFont()
        print(PREFIX .. "reset to defaults.")
    else
        PrintHelp()
    end
end
