local FOLDER_NAME, private = ...

local Locale = LibStub("AceLocale-3.0"):GetLocale(private.addon_name)

local Spacing = private.Core.Utils.Spacing

--[[
    EntityFilterStripTemplate.lua

    The filter strip above the Characters and Factions rails.

    Two rows, at most one selection between them:

      * An A to Z jump row. Clicking a letter sets the rail's currentLetterFilter, an anchored match on
        the first character. Letters with no entries behind them are drawn dim and stop responding.
      * Chips: "All", one per collection, then one per allegiance or race when the records carry any.
        Both fields are free text authored per record and the shipped data leaves them empty; the
        collection is on every record, so the row always has something to narrow by. A chip sets the
        rail's currentCollectionFilter or currentFieldFilter.

    The strip owns no data. It reads the rail's allItems and writes the rail's letter and field filters,
    so a change of collection or a settings toggle refreshes it through the same path that refreshes the
    rail. Selecting either clears the typed search; typing afterwards narrows within the selection.
]]

-- =============================================================================================
-- LETTER
-- =============================================================================================

EntityFilterLetterMixin = {}

--[[
    @param letter [string] The single character this button jumps to
    @param strip [table] The owning strip
    @param hasEntries [boolean] Whether any entry starts with this letter
]]
function EntityFilterLetterMixin:Init(letter, strip, hasEntries)
    if not self.plateSliced then
        private.Core.Utils.UIUtils.ApplyPlateSlicing(self.Background, self.HighlightTexture, self.SelectedGlow)
        self.plateSliced = true
    end

    self.letter = letter
    self.strip = strip
    self.hasEntries = hasEntries

    self.Text:SetText(letter)
    self:SetEnabled(hasEntries)

    self:SetSelected(false)
end

-- Gold on the selected one, as on the zoom buttons and the event-type chips
function EntityFilterLetterMixin:SetSelected(selected)
    self.isSelected = selected
    self.SelectedGlow:SetShown(selected)

    if selected then
        self.Text:SetTextColor(NORMAL_FONT_COLOR:GetRGB())
    elseif self.hasEntries then
        self.Text:SetTextColor(HIGHLIGHT_FONT_COLOR:GetRGB())
    else
        -- Dim rather than hidden: the alphabet is a fixed target the reader aims at by position, and a
        -- row with holes in it is harder to use than one with greyed-out letters.
        self.Text:SetTextColor(DISABLED_FONT_COLOR:GetRGB())
    end
end

function EntityFilterLetterMixin:OnClick()
    if not self.hasEntries or not self.strip then
        return
    end

    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    self.strip:ToggleLetter(self.letter)
end

function EntityFilterLetterMixin:OnEnter()
    if self.HighlightTexture and self.hasEntries then
        self.HighlightTexture:Show()
    end
end

function EntityFilterLetterMixin:OnLeave()
    if self.HighlightTexture then
        self.HighlightTexture:Hide()
    end
end

-- =============================================================================================
-- CHIP
-- =============================================================================================

EntityFilterChipMixin = {}

--[[
    @param data [table] {kind, value, text, names}: kind is "all", "collection", "field" or "more";
                        names lists what a "more" chip stands for
    @param strip [table] The owning strip
    @param selected [boolean]
]]
function EntityFilterChipMixin:Init(data, strip, selected)
    if not self.plateSliced then
        private.Core.Utils.UIUtils.ApplyPlateSlicing(self.Background, self.SelectedGlow)
        self.plateSliced = true
    end

    self.data = data
    self.strip = strip

    self.Text:SetText(data.text)
    self.SelectedGlow:SetShown(selected)
    if selected then
        self.Text:SetTextColor(NORMAL_FONT_COLOR:GetRGB())
    else
        self.Text:SetTextColor(HIGHLIGHT_FONT_COLOR:GetRGB())
    end
end

function EntityFilterChipMixin:OnClick()
    if not self.strip or self.data.kind == "more" then
        return
    end

    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    self.strip:ToggleChip(self.data)
end

-- Every other chip shows its whole text; only "+N" stands for something it does not name
function EntityFilterChipMixin:OnEnter()
    if self.data and self.data.names then
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(table.concat(self.data.names, "\n"), HIGHLIGHT_FONT_COLOR:GetRGB())
        GameTooltip:Show()
    end
end

function EntityFilterChipMixin:OnLeave()
    GameTooltip:Hide()
end

-- =============================================================================================
-- STRIP
-- =============================================================================================

EntityFilterStripMixin = {}

local function initialOf(item)
    return string.upper(string.sub(item.name or "", 1, 1))
end

local function chipMatchesItem(chip, item)
    if chip.kind == "collection" then
        return item.source == chip.value
    end
    return item.allegiance == chip.value or item.race == chip.value
end

local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
local LETTER_WIDTH = 40
local CHIP_HEIGHT = 25
local CHIP_GAP = 6
-- Clears the plate's 6 pixel bevelled ends with a little air on each side
local CHIP_TEXT_PADDING = 18
-- What fits under the letters in the 175 band, above the divider
local MAX_CHIP_LINES = 3
-- The "+N" chip that closes a row with no room left
local MORE_CHIP_WIDTH = 50
-- ChipRow's width, for the pass before the first layout, when it still reports zero
local CHIP_ROW_WIDTH = 1176

function EntityFilterStripMixin:OnLoad()
    self.letterPool = {}
    self.chipPool = {}
    self.activeLetter = nil
    -- {kind, value} of the selected chip, nil for "All"
    self.activeChip = nil

    -- Refreshed on the same signals the rail is: a collection toggle or an event-type toggle changes
    -- which entries exist, and therefore which letters and chips are live.
    private.Core.registerCallback(private.constants.events.UIRefresh, self.Refresh, self)
    private.Core.registerCallback(private.constants.events.AddonStartup, self.Refresh, self)
end

--[[
    Which rail this strip filters.

    The strip is a sibling of the rail inside a tab frame, and the tabs name their rails differently
    (MyCharacterList, MyFactionList), so the link is made by looking for the one sibling that carries the
    rail's contract rather than by hardcoding a key per tab.

    @return [table|nil]
]]
function EntityFilterStripMixin:GetRail()
    if self.rail then
        return self.rail
    end

    local parent = self:GetParent()
    if not parent then
        return nil
    end

    for _, child in ipairs({parent:GetChildren()}) do
        if child ~= self and type(child.FilterItemsByName) == "function" and child.allItems then
            self.rail = child
            return child
        end
    end

    return nil
end

--[[
    Rebuild both rows from what the rail currently holds.

    Pooled, like the timeline's periods: the alphabet is fixed at 26 but the chip set is data-driven, and
    creating frames per refresh would leak one set per settings toggle.
]]
function EntityFilterStripMixin:Refresh()
    local rail = self:GetRail()
    if not rail then
        return
    end

    -- UIRefresh reaches the strip and the rail in no set order: have the rail read its entries first, so
    -- the strip never counts the previous ones
    rail:RefreshItemList()
    local items = rail.allItems or {}

    if self:DropStaleSelection(items) then
        self:SetRailFilters(rail)
    end

    self:BuildLetterRow(items)
    self:BuildChipRow(items)
end

--[[
    Forget a letter or chip whose entries are gone (their collection was just disabled)

    It would leave the rail empty, filtered by something no longer on screen to click off.

    @param items [table] The rail's entries
    @return [boolean] Whether something was dropped
]]
function EntityFilterStripMixin:DropStaleSelection(items)
    if not self.activeLetter and not self.activeChip then
        return false
    end

    for _, item in ipairs(items) do
        local matches
        if self.activeLetter then
            matches = initialOf(item) == self.activeLetter
        else
            matches = chipMatchesItem(self.activeChip, item)
        end
        if matches then
            return false
        end
    end

    self.activeLetter = nil
    self.activeChip = nil
    return true
end

--[[
    @param items [table] The rail's entries
]]
function EntityFilterStripMixin:BuildLetterRow(items)
    local UIUtils = private.Core.Utils.UIUtils
    if not UIUtils or not self.LetterRow then
        return
    end

    -- Which initials are represented, so a letter with nothing behind it can be dimmed
    local present = {}
    for _, item in ipairs(items) do
        present[initialOf(item)] = true
    end

    for index = 1, #ALPHABET do
        local letter = string.sub(ALPHABET, index, index)
        local button = UIUtils.AcquirePooledFrame(self.letterPool, "EntityFilterLetterTemplate", self.LetterRow, index, "Button")

        button:ClearAllPoints()
        if index == 1 then
            button:SetPoint("LEFT", self.LetterRow, "LEFT", 0, 0)
        else
            button:SetPoint("LEFT", self.letterPool[index - 1], "RIGHT", Spacing.xs, 0)
        end
        button:SetWidth(LETTER_WIDTH)

        button:Init(letter, self, present[letter] == true)
        if self.activeLetter == letter then
            button:SetSelected(true)
        end
    end

    UIUtils.ReleaseFramesAbove(self.letterPool, #ALPHABET)
end

--[[
    The chips a set of entries calls for: "All", the collections, then the allegiances and races

    @param items [table] The rail's entries
    @return [table] Sequential array of {kind, value, text}
]]
function EntityFilterStripMixin:CollectChips(items)
    local collectionCounts, fieldCounts, fields = {}, {}, {}
    for _, item in ipairs(items) do
        if item.source then
            collectionCounts[item.source] = (collectionCounts[item.source] or 0) + 1
        end

        for _, value in ipairs({item.allegiance or "", item.race or ""}) do
            if value ~= "" then
                if not fieldCounts[value] then
                    table.insert(fields, value)
                end
                fieldCounts[value] = (fieldCounts[value] or 0) + 1
            end
        end
    end
    table.sort(fields)

    local function chip(kind, value, name, count)
        return {kind = kind, value = value, text = string.format(Locale["EventListTypeChip"], name, count)}
    end

    local chips = {chip("all", nil, Locale["EventListTypeAll"], #items)}
    -- In the order Settings lists the collections
    for _, collection in ipairs(private.Core.Cache.getCollectionsNames()) do
        local count = collectionCounts[collection.name]
        if count then
            table.insert(chips, chip("collection", collection.name, Locale[collection.name] or collection.name, count))
        end
    end
    for _, value in ipairs(fields) do
        table.insert(chips, chip("field", value, value, fieldCounts[value]))
    end

    return chips
end

--[[
    Lay the chips out, wrapping onto up to MAX_CHIP_LINES lines

    Nothing bounds how many collections or values plugins may add. Past the last line a "+N" chip
    closes the row and names the rest in its tooltip.

    @param items [table] The rail's entries
]]
function EntityFilterStripMixin:BuildChipRow(items)
    local UIUtils = private.Core.Utils.UIUtils
    if not UIUtils or not self.ChipRow then
        return
    end

    local chips = self:CollectChips(items)
    local rowWidth = self.ChipRow:GetWidth()
    if rowWidth <= 0 then
        rowWidth = CHIP_ROW_WIDTH
    end

    local x, line, used = 0, 1, 0
    for index, data in ipairs(chips) do
        local button = UIUtils.AcquirePooledFrame(self.chipPool, "EntityFilterChipTemplate", self.ChipRow, index, "Button")
        button:Init(data, self, self:IsChipActive(data))
        local width = button.Text:GetStringWidth() + CHIP_TEXT_PADDING

        -- On the last line, keep room for the "+N" chip unless this is the last one to place
        local limit = rowWidth
        if line == MAX_CHIP_LINES and index < #chips then
            limit = rowWidth - MORE_CHIP_WIDTH - CHIP_GAP
        end

        local isOver = false
        if x > 0 and x + width > limit then
            if line < MAX_CHIP_LINES then
                x = 0
                line = line + 1
            else
                local names = {}
                for hidden = index, #chips do
                    table.insert(names, chips[hidden].text)
                end
                button:Init({kind = "more", text = string.format("+%d", #names), names = names}, self, false)
                width = MORE_CHIP_WIDTH
                isOver = true
            end
        end

        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", self.ChipRow, "TOPLEFT", x, -(line - 1) * (CHIP_HEIGHT + CHIP_GAP))
        button:SetSize(math.min(width, rowWidth), CHIP_HEIGHT)
        x = x + width + CHIP_GAP
        used = index

        if isOver then
            break
        end
    end

    UIUtils.ReleaseFramesAbove(self.chipPool, used)
end

function EntityFilterStripMixin:IsChipActive(data)
    local active = self.activeChip
    if not active then
        return data.kind == "all" and not self.activeLetter
    end
    return data.kind == active.kind and data.value == active.value
end

-- =============================================================================================
-- FILTERING
-- =============================================================================================

--[[
    Hand the strip's current letter and chip to the rail and redraw it

    The letter used to travel as a "^X" search term written into the rail's search box, which put the
    marker on screen as text the reader never typed. Letter and chip are fields of their own on the rail.

    @param rail [table]
]]
function EntityFilterStripMixin:SetRailFilters(rail)
    local chip = self.activeChip

    rail.currentLetterFilter = self.activeLetter
    rail.currentCollectionFilter = chip and chip.kind == "collection" and chip.value or nil
    rail.currentFieldFilter = chip and chip.kind == "field" and chip.value or nil

    rail:RefreshItemList()
end

--[[
    Apply a letter or chip the reader just clicked

    The box is cleared so it only ever shows what was typed. The rail is refreshed directly rather than
    through the box's OnTextChanged: clearing a box that is already empty is not a change, so a filter
    that relied on it would silently not apply.
]]
function EntityFilterStripMixin:ApplySelection()
    local rail = self:GetRail()
    if not rail then
        return
    end

    if rail.SearchBox and rail.SearchBox.SetText then
        rail.SearchBox:SetText("")
    end
    if rail.searchThrottle then
        rail.searchThrottle:Cancel()
        rail.searchThrottle = nil
    end
    rail.currentSearchTerm = ""

    for _, button in ipairs(self.letterPool) do
        button:SetSelected(button.letter == self.activeLetter)
    end
    self:SetRailFilters(rail)
    self:BuildChipRow(rail.allItems or {})
end

--[[
    Select a letter, or clear it when the selected one is clicked again.

    @param letter [string]
]]
function EntityFilterStripMixin:ToggleLetter(letter)
    self.activeLetter = self.activeLetter ~= letter and letter or nil
    self.activeChip = nil
    self:ApplySelection()
end

--[[
    Select a chip, or clear it when the selected one is clicked again. "All" always clears.

    @param data [table] {kind, value}
]]
function EntityFilterStripMixin:ToggleChip(data)
    local isClearing = data.kind == "all" or (self.activeChip ~= nil and self:IsChipActive(data))

    self.activeChip = not isClearing and {kind = data.kind, value = data.value} or nil
    self.activeLetter = nil
    self:ApplySelection()
end
