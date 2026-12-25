local FOLDER_NAME, private = ...
local Locale = LibStub("AceLocale-3.0"):GetLocale(private.addon_name)

local Spacing = private.Core.Utils.Spacing

-- -------------------------
-- Timeline
-- -------------------------
TimelineMixin = {}

function TimelineMixin:SetupEventCallbacks()
    if self._eventCallbacksActive then
        return
    end

    if not self._eventCallbackDefinitions then
        self._eventCallbackDefinitions = {
            {event = private.constants.events.TimelineInit, handler = self.OnTimelineInit},
            {event = private.constants.events.TimelinePreviousButtonVisible, handler = self.OnTimelinePreviousButtonVisible},
            {event = private.constants.events.TimelineNextButtonVisible, handler = self.OnTimelineNextButtonVisible},
            {event = private.constants.events.DisplayEventsForYear, handler = self.OnDisplayEventsForYear}
        }
    end

    for _, definition in ipairs(self._eventCallbackDefinitions) do
        private.Core.registerCallback(definition.event, definition.handler, self)
    end

    self._eventCallbacksActive = true
end

function TimelineMixin:ShutdownEventCallbacks()
    if not self._eventCallbacksActive or not self._eventCallbackDefinitions then
        return
    end

    if private.Core.unregisterCallback then
        for _, definition in ipairs(self._eventCallbackDefinitions) do
            private.Core.unregisterCallback(definition.event, self)
        end
    end

    self._eventCallbacksActive = false
end

function TimelineMixin:InitializeStateSubscriptions()
    if not private.Core.StateManager then
        return
    end

    if not self._stateSubscriptionDefs then
        local timelineKey = private.Core.StateManager.buildTimelineKey("currentStep")
        local subscriptionId = (self:GetName() or "TimelineMixin") .. "_CurrentStep"
        self._stateSubscriptionDefs = {
            {
                key = timelineKey,
                id = subscriptionId,
                callback = function(newStep)
                    self:UpdateZoomLevelIndicator(newStep)
                end
            },
            {
                -- The search's message describes the searched year, so it goes when another period is
                -- selected
                key = private.Core.StateManager.buildUIStateKey("selectedPeriod"),
                id = (self:GetName() or "TimelineMixin") .. "_SelectedPeriod",
                callback = function(newPeriod)
                    if not newPeriod or not newPeriod.isYearSpecific then
                        self:ShowYearStatus(nil)
                    end
                end
            }
        }
    end
end

function TimelineMixin:EnableStateSubscriptions()
    if self._stateSubscriptionsActive or not self._stateSubscriptionDefs then
        return
    end

    for _, definition in ipairs(self._stateSubscriptionDefs) do
        private.Core.StateManager.subscribe(definition.key, definition.callback, definition.id)
    end

    self._stateSubscriptionsActive = true
end

function TimelineMixin:DisableStateSubscriptions()
    if not self._stateSubscriptionsActive or not self._stateSubscriptionDefs then
        return
    end

    for _, definition in ipairs(self._stateSubscriptionDefs) do
        private.Core.StateManager.unsubscribe(definition.key, definition.id)
    end

    self._stateSubscriptionsActive = false
end

--[[
    Build (or reuse) the label and period frames for a page size

    The count used to be frozen in XML as nine hand-chained Label frames and eight Period frames,
    which both restated config.timeline.pageSize and leaked seventeen frame globals. Sizing the
    pools from the same constant the pagination uses means a different page size renders a
    different grid with no XML change.

    Periods sit above the labels, each straddling the boundary between its label and the next, so
    there is always one more label than there are periods.

    @param pageSize [number] Periods on a page; labels are the boundaries, so pageSize + 1 of them
]]
function TimelineMixin:RefreshTimelinePools(pageSize)
    local UIUtils = private.Core.Utils.UIUtils
    if not UIUtils or not pageSize or pageSize < 1 then
        return
    end

    local labelCount = pageSize + 1

    self.labelPool = self.labelPool or {}
    self.periodPool = self.periodPool or {}

    for index = 1, labelCount do
        local label = UIUtils.AcquirePooledFrame(self.labelPool, "TimelineLabelTemplate", self, index, "Frame")

        label:ClearAllPoints()
        if index == 1 then
            -- The Grid column, not the timeline: the timeline spans the tab and its left column is
            -- the Navigator above the rail.
            label:SetPoint("BOTTOMLEFT", self.Grid or self, "BOTTOMLEFT", Spacing.md, Spacing.md)
        else
            label:SetPoint("LEFT", self.labelPool[index - 1], "RIGHT", 0, 0)
        end

        label:Initialize(index)
    end
    UIUtils.ReleaseFramesAbove(self.labelPool, labelCount)

    for index = 1, pageSize do
        local period = UIUtils.AcquirePooledFrame(self.periodPool, "TimelinePeriodTemplate", self, index, "Button")

        -- Anchoring the period's left edge to its label's TOP puts it at that label's centre line,
        -- so the period spans from one year mark to the next. The offset is the label art's own
        -- inset, previously a bare 5.
        period:ClearAllPoints()
        period:SetPoint("BOTTOMLEFT", self.labelPool[index], "TOP", Spacing.xs, 0)

        period:Initialize(index)
    end
    UIUtils.ReleaseFramesAbove(self.periodPool, pageSize)

    self.visibleLabelCount = labelCount
    self.visiblePeriodCount = pageSize
end

--[[
    Build the density legend from the tier ladder.

    Swatch art and label text both come from config.timeline.densityTiers: a legend that restated
    "< 10 / < 25 / 25+" in a locale file would be a third copy of the ladder, and the copy nobody
    updates. The locale strings are format strings only.

    Built once in OnLoad rather than per redraw: the ladder is a constant, so the legend never changes
    after load. Frames are created here rather than declared in XML for the same reason the period grid
    is: the count comes from the data.
]]
function TimelineMixin:BuildDensityLegend()
    local legend = self.DensityLegend
    if not legend or legend.built then
        return
    end

    local timelineConfig = private.constants.config.timeline
    local tiers = timelineConfig.densityTiers or {}

    -- One entry per tier, as a range ("1-9", "10-24"), plus the dense case above them all. A period with
    -- no event draws the empty cell, so the first tier starts at 1.
    local entries = {}
    local floor = 1
    for _, tier in ipairs(tiers) do
        table.insert(
            entries,
            {texture = tier.texture, text = string.format(Locale["TimelineDensityLegendRange"], floor, tier.below - 1)}
        )
        floor = tier.below
    end

    local highestCeiling = #tiers > 0 and tiers[#tiers].below or 0
    table.insert(
        entries,
        {
            texture = timelineConfig.denseTexture,
            text = string.format(Locale["TimelineDensityLegendOver"], highestCeiling)
        }
    )

    local title = legend:CreateFontString(nil, "ARTWORK", "ChroniclesFontFamily_Text_Medium")
    title:SetPoint("LEFT", legend, "LEFT", 0, 0)
    title:SetText(Locale["TimelineDensityLegendTitle"])
    title:SetTextColor(0.66, 0.61, 0.52)
    legend.Title = title

    local width = title:GetStringWidth()
    local previous = title
    for index, entry in ipairs(entries) do
        local swatch = legend:CreateTexture(nil, "ARTWORK")
        swatch:SetTexture("Interface\\AddOns\\Chronicles\\Art\\" .. entry.texture)
        swatch:SetSize(20, 10)
        swatch:SetPoint("LEFT", previous, "RIGHT", Spacing.md, 0)

        local label = legend:CreateFontString(nil, "ARTWORK", "ChroniclesFontFamily_Text_Shadow_Small")
        label:SetPoint("LEFT", swatch, "RIGHT", Spacing.xs, 0)
        label:SetText(entry.text)
        label:SetTextColor(HIGHLIGHT_FONT_COLOR:GetRGB())

        previous = label
        legend["Swatch" .. index] = swatch
        legend["Label" .. index] = label
        width = width + Spacing.md + 20 + Spacing.xs + label:GetStringWidth()
    end

    -- The legend is anchored by its right edge only (LayoutGridHeader), so it needs its own width
    legend:SetWidth(math.ceil(width))
    legend.built = true
end

--[[
    Restate the span the visible page covers, read off the outermost year marks

    Derived from the labels rather than from the pagination data so it cannot disagree with what is
    on screen, and so it needs no event of its own. Only shown labels count: a label with no year to
    show hides itself, and quoting one of those would name a boundary the page does not have.
]]
function TimelineMixin:UpdateRangeIndicator()
    if not self.RangeIndicator or not self.RangeIndicator.Text or not self.labelPool then
        return
    end

    local lower, upper
    for index = 1, self.visibleLabelCount or #self.labelPool do
        local label = self.labelPool[index]
        local text = label and label:IsShown() and label.Text and label.Text:GetText()

        if text and text ~= "" then
            lower = lower or text
            upper = text
        end
    end

    if not lower then
        self.RangeIndicator.Text:SetText("")
        return
    end

    self.RangeIndicator.Text:SetText(lower .. Locale["RangeSeparator"] .. upper)
end

function TimelineMixin:OnLoad()
    -- Set localized button text
    self.Previous:SetText(Locale["Previous Page"])
    self.Next:SetText(Locale["Next Page"])
    self.Previous:SetScript("OnClick", self.TimelinePrevious)
    self.Next:SetScript("OnClick", self.TimelineNext)

    self:BuildZoomToggle()
    self:LayoutGridHeader()

    -- Before any Display* event fires: the pooled frames are what register for those events.
    self:RefreshTimelinePools(private.constants.config.timeline.pageSize)

    self:BuildDensityLegend()

    self:InitializeStateSubscriptions()

    -- Immediately initialize the timeline when UI is loaded
    -- This ensures timeline is populated even if TimelineInit event hasn't been triggered
    C_Timer.After(
        0.1,
        function()
            self:OnTimelineInit()
        end
    )

    -- Initialize zoom level indicator
    local initialStepValue
    if private.Core.StateManager then
        initialStepValue =
            private.Core.StateManager.getState(private.Core.StateManager.buildTimelineKey("currentStep"))
    end
    self:UpdateZoomLevelIndicator(initialStepValue or private.constants.config.stepValues[1])

    -- Initialize date search
    self:InitializeDateSearch()

    self:InitializeNavigator()

end

--[[
    The grid's header row, as on the validated board: the paging arrows with the range between them on
    the left, then a note on what year 0 means, and the density legend on the right.

    Anchored here rather than in XML because the chain runs left to right through controls declared in
    the other order (Next, RangeIndicator, Previous), and XML cannot anchor to a sibling declared later.
]]
function TimelineMixin:LayoutGridHeader()
    self.Previous:ClearAllPoints()
    self.Previous:SetPoint("LEFT", self.Toolbar, "LEFT", 0, 0)

    self.RangeIndicator:ClearAllPoints()
    self.RangeIndicator:SetPoint("LEFT", self.Previous, "RIGHT", Spacing.sm, 0)
    -- The range reads as the row's title, not as a plate among the controls
    self.RangeIndicator.Background:Hide()

    self.Next:ClearAllPoints()
    self.Next:SetPoint("LEFT", self.RangeIndicator, "RIGHT", Spacing.sm, 0)

    if not self.YearZeroNote then
        self.YearZeroNote = self.Grid:CreateFontString(nil, "ARTWORK", "ChroniclesFontFamily_Text_Medium")
        self.YearZeroNote:SetTextColor(0.66, 0.61, 0.52)
    end
    self.YearZeroNote:ClearAllPoints()
    self.YearZeroNote:SetPoint("LEFT", self.Next, "RIGHT", Spacing.lg, 0)
    self.YearZeroNote:SetText(Locale["TimelineYearZeroNote"])

    -- Right-aligned: BuildDensityLegend gives the legend the width of its content
    self.DensityLegend:ClearAllPoints()
    self.DensityLegend:SetPoint("RIGHT", self.Toolbar, "RIGHT", 0, 0)
end

-- -------------------------
-- Zoom toggle (Navigator, second row)
-- -------------------------

local ZOOM_BUTTON_GAP = 4 -- Spacing.xs

function TimelineMixin:BuildZoomToggle()
    local toggle = self.ZoomToggle
    local UIUtils = private.Core.Utils.UIUtils
    if not toggle or not UIUtils then
        return
    end

    local steps = private.constants.config.stepValues
    local width = (toggle:GetWidth() > 0 and toggle:GetWidth() or 244)
    local buttonWidth = (width - ZOOM_BUTTON_GAP * (#steps - 1)) / #steps

    self.zoomButtons = self.zoomButtons or {}
    for index, stepValue in ipairs(steps) do
        local button = UIUtils.AcquirePooledFrame(self.zoomButtons, "TimelineZoomButtonTemplate", toggle, index, "Button")
        button:ClearAllPoints()
        button:SetPoint("LEFT", toggle, "LEFT", (index - 1) * (buttonWidth + ZOOM_BUTTON_GAP), 0)
        button:SetSize(buttonWidth, 25)
        button:SetText(tostring(stepValue))
        button.stepValue = stepValue
        button:SetScript(
            "OnClick",
            function()
                PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
                private.Core.Timeline.SetStepValue(stepValue)
            end
        )
        UIUtils.ApplyPlateSlicing(button.Background, button.SelectedGlow, button.Highlight)
    end
    UIUtils.ReleaseFramesAbove(self.zoomButtons, #steps)
end

-- -------------------------
-- Navigator (the column above the rail)
-- -------------------------

function TimelineMixin:InitializeNavigator()
    local navigator = self.Navigator
    if navigator then
        navigator.YearLabel:SetText(Locale["TimelineGoToYear"])
        navigator.ZoomLabel:SetText(Locale["TimelineZoom"])
        navigator.EraLabel:SetText(Locale["TimelineJumpToEra"])
    end

    self:InitializeEraJump()
end

--[[
    Wire the "jump to era" menu

    The generator runs each time the menu opens, so it always lists the eras of the collections that
    are enabled right now. Picking one navigates exactly like the year search does, minus the
    year-specific mode: it selects the period that holds the era's first year at the current zoom.
]]
function TimelineMixin:InitializeEraJump()
    local dropdown = self.EraDropdown
    if not dropdown or not dropdown.SetupMenu then
        return
    end

    dropdown:SetDefaultText(Locale["TimelineChooseEra"])

    local config = private.constants.config

    dropdown:SetupMenu(
        function(_, rootDescription)
            rootDescription:SetScrollMode(360)

            local events = private.Core.Cache.getSearchEvents(config.mythos, config.futur)
            local entries = private.Core.Data.TimelineBusiness.buildEraEntries(events)

            if #entries == 0 then
                rootDescription:CreateTitle(Locale["TimelineNoEras"])
                return
            end

            for _, entry in ipairs(entries) do
                local text = string.format(Locale["TimelineEraEntry"], entry.year, entry.label)
                rootDescription:CreateButton(
                    text,
                    function()
                        self:NavigateToYear(entry.year)
                    end
                )
            end
        end
    )
end

function TimelineMixin:OnShow()
    self:SetupEventCallbacks()
    self:InitializeStateSubscriptions()
    self:EnableStateSubscriptions()

    if private.Core.StateManager then
        local currentStep = private.Core.StateManager.getState(private.Core.StateManager.buildTimelineKey("currentStep"))
        if currentStep then
            self:UpdateZoomLevelIndicator(currentStep)
        end
    end
end

function TimelineMixin:OnHide()
    self:DisableStateSubscriptions()
    self:ShutdownEventCallbacks()
end

-- -------------------------
-- Year-Specific Event Display
-- -------------------------

function TimelineMixin:OnDisplayEventsForYear(eventData)
    if not eventData or not eventData.year or not eventData.events then
        return
    end

    local year = eventData.year
    local events = eventData.events

    -- Update the selected period to show year-specific information
    if private.Core.StateManager then
        -- Create a special period data for year-specific display
        local yearSpecificPeriod = {
            lower = year,
            upper = year,
            -- This string is stored *into* state as selectedPeriod.text and persisted, so a saved value
            -- from before this key existed keeps its old English text until the next selection. That is
            -- acceptable; it is one label and it corrects itself on first use, which is cheaper than a
            -- migration for a value that is rewritten every time the reader picks a period.
            text = string.format(Locale["TimelineYearLabel"], year),
            nbEvents = #events,
            hasEvents = #events > 0,
            isYearSpecific = true
        }

        local selectedPeriodKey = private.Core.StateManager.buildUIStateKey("selectedPeriod")
        private.Core.StateManager.setState(selectedPeriodKey, yearSpecificPeriod, "Year-specific period selected")
    end
end

-- -------------------------
-- Date Search Functionality
-- -------------------------

function TimelineMixin:InitializeDateSearch()
    -- Set initial state
    if self.DateSearchInput then
        self.DateSearchInput:SetText("")
        -- Set localized placeholder text
        if self.DateSearchInput.PlaceholderText then
            self.DateSearchInput.PlaceholderText:SetText(Locale["Enter year..."] or "Enter year...")
        end
        self:UpdateDateSearchPlaceholder()

        self.DateSearchInput:SetScript(
            "OnEditFocusGained",
            function()
                self:OnDateSearchFocusGained()
            end
        )
        self.DateSearchInput:SetScript(
            "OnEditFocusLost",
            function()
                self:OnDateSearchFocusLost()
            end
        )
        self.DateSearchInput:SetScript(
            "OnEnterPressed",
            function()
                self:OnDateSearchEnterPressed()
            end
        )
        self.DateSearchInput:SetScript(
            "OnEscapePressed",
            function()
                self:OnDateSearchEscapePressed()
            end
        )
        self.DateSearchInput:SetScript(
            "OnTextChanged",
            function()
                self:OnDateSearchTextChanged()
            end
        )
    end

    -- Set localized button text
    if self.DateSearchButton then
        self.DateSearchButton:SetText(Locale["Go"] or "Go")
        self.DateSearchButton:SetScript(
            "OnClick",
            function()
                self:OnDateSearchButtonClick()
            end
        )
    end
end

function TimelineMixin:OnDateSearchFocusGained()
    if self.DateSearchInput.PlaceholderText then
        self.DateSearchInput.PlaceholderText:Hide()
    end
end

function TimelineMixin:OnDateSearchFocusLost()
    self:UpdateDateSearchPlaceholder()
end

function TimelineMixin:OnDateSearchTextChanged()
    self:UpdateDateSearchPlaceholder()
    self:ShowYearStatus(nil)
end

function TimelineMixin:UpdateDateSearchPlaceholder()
    if not self.DateSearchInput or not self.DateSearchInput.PlaceholderText then
        return
    end

    local text = self.DateSearchInput:GetText()
    if text and text ~= "" then
        self.DateSearchInput.PlaceholderText:Hide()
    else
        self.DateSearchInput.PlaceholderText:Show()
    end
end

function TimelineMixin:OnDateSearchEnterPressed()
    self:PerformDateSearch()
end

function TimelineMixin:OnDateSearchEscapePressed()
    if self.DateSearchInput then
        self.DateSearchInput:SetText("")
        self.DateSearchInput:ClearFocus()
        self:UpdateDateSearchPlaceholder()
    end
end

function TimelineMixin:OnDateSearchButtonClick()
    self:PerformDateSearch()
end

--[[
    Answer a year search next to the box: how many events the year holds, or why the input was refused

    @param message [string|nil] Localised text; nil clears the line
    @param isError [boolean|nil] Drawn in red when the input was refused
]]
function TimelineMixin:ShowYearStatus(message, isError)
    local status = self.Navigator and self.Navigator.YearStatus
    if not status then
        return
    end

    status:SetText(message or "")
    status:SetTextColor((isError and RED_FONT_COLOR or HIGHLIGHT_FONT_COLOR):GetRGB())
end

function TimelineMixin:PerformDateSearch()
    if not self.DateSearchInput then
        return
    end

    local searchText = self.DateSearchInput:GetText()
    if not searchText or searchText == "" then
        return
    end

    local year = tonumber(searchText)
    if not year or year ~= math.floor(year) then
        self:ShowYearStatus(Locale["TimelineYearInvalid"], true)
        return
    end

    local minYear = private.constants.config.historyStartYear
    local maxYear = private.constants.config.futur

    if year < minYear or year > maxYear then
        self:ShowYearStatus(string.format(Locale["TimelineYearOutOfRange"], minYear, maxYear), true)
        return
    end

    self:NavigateToYear(year)
    local count = self:DisplayEventsForYear(year) or 0
    self:ShowYearStatus(count > 0 and string.format(Locale["ListCountEvents"], count) or Locale["TimelineYearEmpty"])
    self.DateSearchInput:ClearFocus()
end

function TimelineMixin:NavigateToYear(year)
    -- Find the period containing this year and display events
    if not year then
        return
    end

    -- Use Timeline business logic to find the correct page for this year
    if private.Core.Timeline and private.Core.Timeline.NavigateToYear then
        private.Core.Timeline.NavigateToYear(year)
    else
        -- Fallback implementation
        self:FallbackNavigateToYear(year)
    end
end

--[[
    Select a single year, listing only its events

    @param year [number]
    @return [number|nil] How many events the year holds
]]
function TimelineMixin:DisplayEventsForYear(year)
    if not year or not private.Core then
        return
    end

    local triggerEvent = private.Core.triggerEvent
    if not triggerEvent or not private.constants or not private.constants.events then
        return
    end

    local eventsProvider = private.Core.Cache and private.Core.Cache.getSearchEvents and private.Core.Cache.getSearchEvents(year, year) or {}

    local filteredEvents = eventsProvider
    if private.Core.Events and private.Core.Events.FilterEvents then
        filteredEvents = private.Core.Events.FilterEvents(eventsProvider)
    end

    local stateManager = private.Core.StateManager
    if stateManager then
        stateManager.setState(
            stateManager.buildTimelineKey("yearSpecificMode"),
            true,
            "Year-specific search activated"
        )
        stateManager.setState(
            stateManager.buildTimelineKey("yearSpecificTarget"),
            year,
            "Year-specific search target"
        )
    end

    -- The event payload below carries the events themselves. They are deliberately not written to
    -- state: timeline.* persists to SavedVariables, so storing whole event records (labels, HTML
    -- chapters) would write the content of every year searched to disk for nobody to read back.

    triggerEvent(
        private.constants.events.DisplayEventsForYear,
        {
            year = year,
            events = filteredEvents
        },
        "TimelineMixin:DisplayEventsForYear"
    )

    return #filteredEvents
end

function TimelineMixin:FallbackNavigateToYear(year)
    -- Simple fallback that sets the selected year and refreshes timeline
    if private.Core.StateManager then
        private.Core.StateManager.setState(
            private.Core.StateManager.buildTimelineKey("selectedYear"),
            year,
            "Date search navigation"
        )
    end

    -- Trigger timeline refresh
    if private.Core.Timeline and private.Core.Timeline.ComputeTimelinePeriods then
        private.Core.Timeline.ComputeTimelinePeriods()
        private.Core.Timeline.DisplayTimelineWindow()
    end
end

function TimelineMixin:OnTimelineInit(eventData)
    -- Ahead of the compute, so a changed page size has its frames before the Display* events fire
    self:RefreshTimelinePools(private.constants.config.timeline.pageSize)

    private.Core.Timeline.ComputeTimelinePeriods()
    private.Core.Timeline.DisplayTimelineWindow()
end

function TimelineMixin:TimelinePrevious()
    private.Core.Timeline.ChangePage(-1)
end

function TimelineMixin:OnTimelinePreviousButtonVisible(eventData)
    if eventData and eventData.visible then
        self.Previous:Enable()
    else
        self.Previous:Disable()
    end
end

function TimelineMixin:TimelineNext()
    private.Core.Timeline.ChangePage(1)
end

function TimelineMixin:OnTimelineNextButtonVisible(eventData)
    if eventData and eventData.visible then
        self.Next:Enable()
    else
        self.Next:Disable()
    end
end

function TimelineMixin:OnMouseWheel(value)
    if (value > 0) then
        private.Core.Timeline.ChangePage(-1)
    else
        private.Core.Timeline.ChangePage(1)
    end
end

-- Light the zoom button of the current step; the name is kept from the readout it replaced
function TimelineMixin:UpdateZoomLevelIndicator(stepValue)
    for _, button in ipairs(self.zoomButtons or {}) do
        local selected = button.stepValue == stepValue
        button.SelectedGlow:SetShown(selected)
        local fontString = button:GetFontString()
        if fontString then
            if selected then
                fontString:SetTextColor(NORMAL_FONT_COLOR:GetRGB())
            else
                fontString:SetTextColor(HIGHLIGHT_FONT_COLOR:GetRGB())
            end
        end
    end
end

-- -------------------------
-- TimelineLabel
-- -------------------------
TimelineLabelMixin = {}

--[[
    Claim a position in the timeline and subscribe to the event that fills it

    Replaces an OnLoad that read an "index" KeyValue. Pooled frames are created without one, so the
    position arrives here instead; the DisplayTimelineLabel<index> naming that Timeline.lua fires
    against is unchanged. Calling this again on an already-initialized frame is a no-op, so
    re-laying-out the pool does not stack duplicate subscriptions.

    @param index [number] Position in the label row, 1-based from the left
]]
function TimelineLabelMixin:Initialize(index)
    if self.index then
        return
    end

    self.index = index

    local eventName = private.constants.events.DisplayTimelineLabel .. tostring(index)
    private.Core.registerCallback(eventName, self.OnDisplayTimelineLabel, self)
end

function TimelineLabelMixin:OnDisplayTimelineLabel(data)
    if (data ~= nil and data ~= "") then
        self:Show()
        self.Text:SetText(tostring(data))
    else
        self:Hide()
    end

    local timeline = self:GetParent()
    if timeline and timeline.UpdateRangeIndicator then
        timeline:UpdateRangeIndicator()
    end
end

-- -------------------------
-- TimelinePeriod
-- -------------------------
TimelinePeriodMixin = {}

local ART_PATH = "Interface\\AddOns\\Chronicles\\Art\\"

-- How many event labels a period's tooltip lists before it stops naming them
local TOOLTIP_EVENT_LIMIT = 5

--[[
    Claim a position in the timeline and subscribe to the event that fills it

    @param index [number] Position in the period row, 1-based from the left
]]
function TimelinePeriodMixin:Initialize(index)
    if self.index then
        return
    end

    self.index = index

    local eventName = private.constants.events.DisplayTimelinePeriod .. tostring(index)
    private.Core.registerCallback(eventName, self.OnDisplayTimelinePeriod, self)
end

--[[
    Paint the period's background for how many events it holds

    @param selected [boolean] Use the "-selected" variant of whichever density texture applies
]]
function TimelinePeriodMixin:ApplyEventDensityTexture(selected)
    local data = self.data

    -- The "-selected" variant is the whole selected state: its art carries a blue rounded border
    -- around the crystals. A separate white outline drawn on top of it read as a second selection.
    if not data or not data.hasEvents then
        self.Background:SetTexture(ART_PATH .. private.constants.config.timeline.noEventsTexture)
        return
    end

    -- The ladder lives in constants and is walked in one place, TimelineBusiness, so the legend below
    -- the toolbar cannot describe a threshold the crystals do not use.
    local textureName = private.Core.Data.TimelineBusiness.getEventDensityTexture(data.nbEvents)

    self.Background:SetTexture(ART_PATH .. textureName .. (selected and "-selected" or ""))
end

--[[
    Name what this period holds, on hover.

    Reads the same cache call EventListMixin:UpdateFromSelectedPeriod makes, so hovering a period the
    reader has already selected costs nothing, and runs it through the same event-type filter, so the
    tooltip never names an event the reader has switched off in settings.
]]
function TimelinePeriodMixin:OnEnter()
    local data = self.data
    if not data then
        return
    end

    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(
        string.format(Locale["TimelinePeriodTooltipSpan"], data.lower, data.upper),
        HIGHLIGHT_FONT_COLOR:GetRGB()
    )

    local events = private.Core.Cache.getSearchEvents(data.lower, data.upper)
    events = private.Core.Events.FilterEvents(events) or {}

    GameTooltip:AddLine(string.format(Locale["TimelinePeriodTooltipCount"], #events), NORMAL_FONT_COLOR:GetRGB())

    for index, event in ipairs(events) do
        if index > TOOLTIP_EVENT_LIMIT then
            GameTooltip:AddLine(
                string.format(Locale["TimelinePeriodTooltipMore"], #events - TOOLTIP_EVENT_LIMIT),
                GRAY_FONT_COLOR:GetRGB()
            )
            break
        end

        GameTooltip:AddLine(event.label or event.name or "", WHITE_FONT_COLOR:GetRGB())
    end

    GameTooltip:Show()
end

function TimelinePeriodMixin:OnLeave()
    GameTooltip:Hide()
end

function TimelinePeriodMixin:OnDisplayTimelinePeriod(periodData)
    self.data = periodData

    local selectedPeriodKey = private.Core.StateManager.buildUIStateKey("selectedPeriod")
    local selectedPeriod = private.Core.StateManager.getState(selectedPeriodKey)
    local isSelected = private.Core.Data.TimelineBusiness.isPeriodSelected(periodData, selectedPeriod)

    if (periodData ~= nil and periodData.hasEvents) then
        self.Text:SetText(periodData.nbEvents)
    else
        self.Text:SetText("")
    end

    self:ApplyEventDensityTexture(isSelected)

    self.Background:SetVertexColor(1, 1, 1)

    -- White count everywhere. The font family's dark shadow carries the contrast over both the
    -- dark unselected crystals and the lighter "-selected" ones. The old black-for-selected branch
    -- assumed every "-selected" texture was light, but a low-density selected period keeps a dark
    -- teal crystal, and black-on-teal was unreadable.
    if self.Text and self.Text.SetTextColor then
        self.Text:SetTextColor(1, 1, 1)
    end
end

--[[
    Return every period on the page to its unselected texture

    Walks the parent's pool. This used to read a literal eight-element list of Period1..Period8
    globals, which both hardcoded the page size and depended on frames being named.
]]
function TimelinePeriodMixin:ResetAllPeriodTextures()
    local timeline = self:GetParent()
    local pool = timeline and timeline.periodPool
    if not pool then
        return
    end

    for index = 1, (timeline.visiblePeriodCount or #pool) do
        local period = pool[index]
        if period then
            period:ApplyEventDensityTexture(false)
        end
    end
end

function TimelinePeriodMixin:OnClick()
    -- A cell past the last period has no data: DistributeTimelinePeriods hands it nil whenever there
    -- are fewer periods than the page holds (most collections switched off, for instance). The cell is
    -- still drawn and still takes clicks, so there is nothing to select rather than a nil to index.
    if not self.data then
        return
    end

    -- Clear year-specific mode when clicking on timeline periods (normal navigation)
    if private.Core.StateManager then
        private.Core.StateManager.setState(
            private.Core.StateManager.buildTimelineKey("yearSpecificMode"),
            false,
            "Year-specific mode cleared due to period selection"
        )
    end

    -- Create a period data structure for state storage
    -- Only store essential data, not calculated values
    local periodData = {
        lower = self.data.lower,
        upper = self.data.upper,
        text = self.data.text,
        nbEvents = self.data.nbEvents,
        hasEvents = self.data.hasEvents
    }

    -- Update state instead of triggering event - provides single source of truth
    if private.Core.StateManager then
        local selectedPeriodKey = private.Core.StateManager.buildUIStateKey("selectedPeriod")
        local currentSelection = private.Core.StateManager.getState(selectedPeriodKey)

        if currentSelection and currentSelection.lower == periodData.lower and currentSelection.upper == periodData.upper then
            return
        end

        private.Core.StateManager.setState(
            selectedPeriodKey,
            periodData,
            "Timeline period selected"
        )
    end

    self:ResetAllPeriodTextures()

    -- Set the selected texture for this period
    self:ApplyEventDensityTexture(true)
end
