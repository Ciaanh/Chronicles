--[[
    Loads the whole addon against a mock widget API, for the specs that need the pieces together:
    state, data and the UI mixins reacting to each other.

    Every addon file listed by Chronicles.xml runs in its own environment, whose globals fall back to
    the real ones, so nothing here leaks into the other specs. The mock draws nothing: a widget
    remembers what the specs read back (text, shown, texture, size, points, scripts) and ignores the
    other setters. Frames declared in XML are built here by hand, with the children the mixins use.
]]

local uiHarness = {}

local ROOT = _G.H.repoRoot

-- -------------------------
-- Widgets
-- -------------------------

local Widget = {}

local function newWidget(parent)
    return setmetatable({shown = true, parent = parent, points = {}, scripts = {}}, Widget)
end

Widget.__index = function(_, key)
    local method = rawget(Widget, key)
    if method then
        return method
    end
    -- Setters the specs do not read back
    if type(key) == "string" and (key:match("^Set%u") or key:match("^Clear%u") or key:match("^Register%u")) then
        return function() end
    end
    return nil
end

function Widget:Show() self.shown = true end
function Widget:Hide() self.shown = false end
function Widget:SetShown(shown) self.shown = shown and true or false end
function Widget:IsShown() return self.shown end
function Widget:SetEnabled(enabled) self.enabled = enabled end
function Widget:Enable() self.enabled = true end
function Widget:Disable() self.enabled = false end
function Widget:SetText(text) self.text = text end
function Widget:GetText() return self.text end
function Widget:SetTextColor(r, g, b) self.textColor = {r, g, b} end
function Widget:GetStringWidth() return #(self.text or "") * 7 end
function Widget:GetFontString() return nil end
function Widget:SetTexture(texture) self.texture = texture end
function Widget:SetChecked(checked) self.checked = checked and true or false end
function Widget:GetChecked() return self.checked end
function Widget:SetSize(width, height) self.width, self.height = width, height end
function Widget:SetWidth(width) self.width = width end
function Widget:SetHeight(height) self.height = height end
function Widget:GetWidth() return self.width or 0 end
function Widget:GetHeight() return self.height or 0 end
function Widget:SetScale(scale) self.scale = scale end
function Widget:GetScale() return self.scale or 1 end
function Widget:SetScript(name, handler) self.scripts[name] = handler end
function Widget:GetParent() return self.parent end
function Widget:GetName() return nil end
function Widget:ClearAllPoints() self.points = {} end
function Widget:SetPoint(...) table.insert(self.points, {...}) end
function Widget:GetPoint(index) return unpack(self.points[index or 1] or {}) end
function Widget:CreateFontString() return newWidget(self) end
function Widget:CreateTexture() return newWidget(self) end
function Widget:ClearFocus() end
function Widget:SetOwner() end
function Widget:AddLine() end
function Widget:SetDataProvider(elements) self.elements = elements end
function Widget:ForEachFrame() end

local function mix(target, ...)
    for index = 1, select("#", ...) do
        for key, value in pairs((select(index, ...))) do
            target[key] = value
        end
    end
    return target
end

-- -------------------------
-- Environment
-- -------------------------

-- Lua mixin of each template the addon creates frames from
local TEMPLATE_MIXINS = {
    TimelineLabelTemplate = "TimelineLabelMixin",
    TimelinePeriodTemplate = "TimelinePeriodMixin",
    EventListYearBarTemplate = "EventListYearBarMixin",
    EventListTypeChipTemplate = "EventListTypeChipMixin",
    CategoryButtonTemplate = "CategoryButtonMixin",
    EntityFilterLetterTemplate = "EntityFilterLetterMixin",
    EntityFilterChipTemplate = "EntityFilterChipMixin"
}

local function color(r, g, b)
    return {
        GetRGB = function()
            return r, g, b
        end,
        WrapTextInColorCode = function(_, text)
            return text
        end
    }
end

local function newEnvironment(locale)
    local env = setmetatable({}, {__index = _G})
    env._G = env

    env.timers = {}
    env.C_Timer = {
        After = function(_, callback)
            table.insert(env.timers, callback)
        end,
        NewTimer = function(_, callback)
            table.insert(env.timers, callback)
            return newWidget()
        end
    }

    env.EventRegistry = {callbacks = {}}
    function env.EventRegistry:RegisterCallback(event, callback, owner)
        self.callbacks[event] = self.callbacks[event] or {}
        self.callbacks[event][owner] = callback
    end
    function env.EventRegistry:UnregisterCallback(event, owner)
        if self.callbacks[event] then
            self.callbacks[event][owner] = nil
        end
    end
    function env.EventRegistry:TriggerEvent(event, ...)
        for owner, callback in pairs(self.callbacks[event] or {}) do
            callback(owner, ...)
        end
    end
    function env.EventRegistry:SetUndefinedEventsAllowed() end
    function env.EventRegistry:GenerateCallbackEvents() end

    env.CreateFrame = function(_, _, parent, template)
        local frame = newWidget(parent)
        for _, key in ipairs({"Text", "Background", "Bar", "Label", "SelectedGlow"}) do
            frame[key] = newWidget(frame)
        end
        local mixinName = TEMPLATE_MIXINS[template]
        return mixinName and mix(frame, env[mixinName]) or frame
    end

    env.UIParent = newWidget()
    env.UIParent:SetSize(1920, 1080)
    env.GameTooltip = newWidget()
    env.GameTooltip_Hide = function() end
    env.UISpecialFrames = {}
    env.NORMAL_FONT_COLOR = color(1, 0.82, 0)
    env.HIGHLIGHT_FONT_COLOR = color(1, 1, 1)
    env.WHITE_FONT_COLOR = color(1, 1, 1)
    env.GRAY_FONT_COLOR = color(0.5, 0.5, 0.5)
    env.DISABLED_FONT_COLOR = color(0.5, 0.5, 0.5)
    env.RED_FONT_COLOR = color(1, 0.1, 0.1)
    env.ScrollBoxConstants = {}
    env.ScrollUtil = {InitScrollBoxListWithScrollBar = function() end}
    env.CreateScrollBoxListLinearView = function()
        return newWidget()
    end
    env.CreateDataProvider = function(elements)
        return elements
    end
    env.time = os.time
    env.wipe = function(target)
        for key in pairs(target) do
            target[key] = nil
        end
        return target
    end

    -- AceLocale: the default table, overlaid by the requested language
    local strings = {}
    local library = {}
    function library:NewLocale(_, code, isDefault)
        if not isDefault and code ~= locale then
            return nil
        end
        return setmetatable(
            {},
            {
                __newindex = function(_, key, value)
                    strings[key] = value == true and key or value
                end
            }
        )
    end
    function library:GetLocale()
        return strings
    end
    env.LibStub = setmetatable(
        {
            GetLibrary = function()
                return library
            end
        },
        {
            __call = function()
                return library
            end
        }
    )
    env.strings = strings

    return env
end

-- Run every Lua file Chronicles.xml lists, in its order, Libs and Chronicles.lua aside
local function loadAddon(env, private)
    local function loadXml(path)
        local directory = path:match("^(.*/)") or ""
        local file = assert(io.open(ROOT .. path))
        local source = file:read("*a"):gsub("<!%-%-.-%-%->", "")
        file:close()

        for tag, name in source:gmatch('<(%a+) file="([^"]+)"') do
            local target = directory .. name:gsub("\\", "/")
            if not target:match("^Libs/") then
                if tag == "Include" then
                    loadXml(target)
                elseif tag == "Script" and target ~= "Chronicles.lua" then
                    local chunk = assert(loadfile(ROOT .. target))
                    setfenv(chunk, env)
                    chunk("Chronicles", private)
                end
            end
        end
    end

    loadXml("Chronicles.xml")
end

local function addChildren(frame, ...)
    for index = 1, select("#", ...) do
        frame[(select(index, ...))] = newWidget(frame)
    end
    return frame
end

-- -------------------------
-- Entry point
-- -------------------------

--[[
    Load the addon as a login does: files first (frames run OnLoad), then SavedVariables.

    @param options [table|nil] {
        ui, eventTypes, collections = saved sections of db.global,
        locale = client language (default enUS)
    }
    @return [table] {env, private, state, timeline, rail, settings, characters, strip, main, flush}
]]
function uiHarness.login(options)
    options = options or {}

    local env = newEnvironment(options.locale or "enUS")
    local private = {}
    private.Chronicles = newWidget()
    env.Chronicles = private.Chronicles
    loadAddon(env, private)

    local ui = {env = env, private = private, state = private.Core.StateManager}

    function ui.flush()
        while #env.timers > 0 do
            table.remove(env.timers, 1)()
        end
    end

    local timeline = mix(newWidget(), env.TimelineMixin)
    addChildren(timeline, "Previous", "Next", "Grid", "RangeIndicator", "DensityLegend", "Toolbar", "ZoomToggle")
    addChildren(timeline, "Navigator", "DateSearchInput")
    addChildren(timeline.RangeIndicator, "Background", "Text")
    addChildren(timeline.Navigator, "YearLabel", "ZoomLabel", "EraLabel", "YearStatus")
    timeline:OnLoad()
    ui.timeline = timeline

    local rail = mix(newWidget(), env.EventListMixin)
    addChildren(rail, "EventScrollList", "EventScrollBar", "YearBars", "TypeRow", "PeriodTitle", "CountLabel")
    rail:OnLoad()
    ui.rail = rail

    local settings = mix(newWidget(), env.SettingsMixin)
    addChildren(settings, "TabUI", "CategoriesList")
    addChildren(settings.CategoriesList, "HeaderSeparator")
    for _, name in ipairs({"EventTypes", "Collections"}) do
        local page = addChildren(newWidget(settings.TabUI), "ScrollFrame", "Description")
        addChildren(page.ScrollFrame, "Content")
        settings.TabUI[name] = page
    end
    settings:OnLoad()
    ui.settings = settings

    local tab = newWidget()
    local characters = mix(newWidget(tab), env.VerticalListMixin)
    addChildren(characters, "ItemList", "ItemListScrollBar", "CountLabel", "SearchBox")
    local strip = mix(newWidget(tab), env.EntityFilterStripMixin)
    addChildren(strip, "LetterRow", "ChipRow")
    function tab:GetChildren()
        return strip, characters
    end
    strip:OnLoad()
    characters:OnLoad()
    characters:ConfigureForCharacters()
    ui.characters, ui.strip = characters, strip

    ui.main = mix(newWidget(), env.MainFrameUIMixin)
    ui.main:SetSize(1525, 875)

    -- ADDON_LOADED
    private.Chronicles.db = {
        global = {
            uiState = options.ui or {},
            timelineState = {},
            settingsState = {eventTypes = options.eventTypes or {}, collections = options.collections or {}},
            dataState = {}
        }
    }
    ui.state.init()
    private.Chronicles.Data:Load()
    private.Core.triggerEvent(private.constants.events.TimelineInit, {}, "ui_harness")
    ui.state.rehydrate(ui.state.buildUIStateKey("selectedPeriod"))
    ui.state.rehydrate(ui.state.buildUIStateKey("settingsCategory"))
    ui.flush()

    timeline:OnShow()

    return ui
end

return uiHarness
