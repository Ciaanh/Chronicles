--[[
    The window's parts reacting to each other, on the shipped data: see ui_harness.lua.

    Each of these was seen wrong with the parts wired together while every part passed on its own.
]]

local T = _G.T
local UI = _G.UI
local assert_ = T.assert

local function click(button)
    button.scripts.OnClick(button)
end

local function checkboxes(page)
    local shown = {}
    for _, container in ipairs(page.ScrollFrame.Content.checkboxes or {}) do
        if container:IsShown() then
            table.insert(shown, container.Checkbox)
        end
    end
    return shown
end

-- Index of the highlighted cell, and how many there are
local function selectedCell(ui)
    local found, count = nil, 0
    for _, period in ipairs(ui.timeline.periodPool) do
        if period.Background.texture and period.Background.texture:match("%-selected$") then
            found = period
            count = count + 1
        end
    end
    return found, count
end

local function rowCount(ui)
    return tonumber(ui.rail.CountLabel:GetText():match("^%d+"))
end

T.describe("Timeline navigation", function()
    T.it("moves the grid to the year it navigates to", function()
        local ui = UI.login()
        ui.private.Core.Timeline.SetStepValue(100)
        ui.state.setState("timeline.currentPage", 1)
        ui.private.Core.Timeline.DisplayTimelineWindow()

        ui.timeline:NavigateToYear(20)

        local cell, count = selectedCell(ui)
        assert_.equals(count, 1, "exactly one cell is highlighted")
        assert_.isTrue(cell.data.lower <= 20 and cell.data.upper >= 20, "and it holds the year")
    end)

    T.it("keeps the period highlighted while a single year of it is listed", function()
        local ui = UI.login()
        ui.timeline.DateSearchInput:SetText("20")
        ui.timeline:PerformDateSearch()
        ui.private.Core.Timeline.DisplayTimelineWindow()

        local cell, count = selectedCell(ui)
        assert_.equals(count, 1)
        assert_.isTrue(cell.data.lower <= 20 and cell.data.upper >= 20)
    end)
end)

T.describe("Year search message", function()
    local function search(ui, text)
        ui.timeline.DateSearchInput:SetText(text)
        ui.timeline:PerformDateSearch()
        return ui.timeline.Navigator.YearStatus:GetText()
    end

    T.it("says how many events the year holds", function()
        local ui = UI.login()
        local expected = #ui.private.Core.Cache.getSearchEvents(25, 25)
        assert_.isTrue(expected > 1, "the shipped data has events in year 25")
        assert_.equals(search(ui, "25"), expected .. " |4event:events;")
    end)

    T.it("says a year is empty", function()
        assert_.equals(search(UI.login(), "-149999"), "No events that year")
    end)

    T.it("refuses text, a fraction and a year out of range, without moving", function()
        local ui = UI.login()
        for _, text in ipairs({"abc", "12.5"}) do
            assert_.equals(search(ui, text), "Enter a whole number")
        end
        assert_.equals(search(ui, "9999999"), "-150000 to 999999 only")
        assert_.isNil(ui.state.getState("ui.selectedPeriod"))
    end)

    T.it("goes away when another period is selected", function()
        local ui = UI.login()
        search(ui, "25")
        ui.timeline:NavigateToYear(-1000)
        assert_.equals(ui.timeline.Navigator.YearStatus:GetText(), "")
    end)
end)

T.describe("Event rail after a settings change", function()
    local function toggle(ui, eventTypeId, isActive)
        ui.private.Core.triggerEvent(
            ui.private.constants.events.SettingsEventTypeChecked,
            {eventTypeId = eventTypeId, isActive = isActive},
            "spec"
        )
        ui.flush()
    end

    T.it("lists the selected period again, without the type switched off", function()
        local ui = UI.login()
        ui.timeline:NavigateToYear(20)
        ui.flush()
        local before = rowCount(ui)
        local wars = ui.private.Core.Data.TimelineBusiness.countEventsByType(ui.rail.periodEvents)[3]
        assert_.isTrue(wars > 0)

        toggle(ui, 3, false)
        assert_.equals(rowCount(ui), before - wars)

        toggle(ui, 3, true)
        assert_.equals(rowCount(ui), before)
    end)

    T.it("drops the narrowing to a type that was just switched off", function()
        local ui = UI.login()
        ui.timeline:NavigateToYear(20)
        ui.flush()
        ui.rail:ToggleType(3)

        toggle(ui, 3, false)
        assert_.isNil(ui.rail.activeType)
        assert_.isTrue(rowCount(ui) > 0)
    end)

    T.it("empties when no period is selected", function()
        local ui = UI.login()
        toggle(ui, 3, false)
        assert_.equals(rowCount(ui), 0)
    end)
end)

T.describe("Settings panel after login", function()
    T.it("shows the saved event types and their counts", function()
        local ui = UI.login({eventTypes = {["4"] = false}})
        ui.settings:OnShow()

        local boxes = checkboxes(ui.settings.TabUI.EventTypes)
        assert_.equals(#boxes, 7)
        for _, box in ipairs(boxes) do
            assert_.equals(box:GetChecked(), box.entryKey ~= 4, "event type " .. box.entryKey)
        end
        assert_.isNotNil(boxes[4].Text:GetText():match("^Battle — %d+ "), "with its event count")
    end)

    T.it("lights the category it opens on", function()
        local ui = UI.login({ui = {settingsCategory = "Collections"}})

        assert_.isTrue(ui.settings.TabUI.Collections:IsShown())
        assert_.isFalse(ui.settings.TabUI.EventTypes:IsShown())
        for _, button in pairs(ui.settings.Buttons) do
            assert_.equals(button.isSelected, button.category.TabName == "Collections")
        end
    end)

    T.it("keeps a page open when the saved category no longer exists", function()
        local ui = UI.login({ui = {settingsCategory = "SettingsHome"}})
        assert_.isTrue(ui.settings.TabUI.EventTypes:IsShown())
    end)

    T.it("lists the collections in registration order, a late plugin included", function()
        local ui = UI.login()
        ui.settings:OnShow()
        local before = #checkboxes(ui.settings.TabUI.Collections)

        ui.private.Chronicles.Data:RegisterEventDB("LatePlugin", {})
        ui.settings:OnShow()

        local boxes = checkboxes(ui.settings.TabUI.Collections)
        assert_.equals(#boxes, before + 1)
        assert_.equals(boxes[1].entryKey, "Expansions")
        assert_.equals(boxes[2].entryKey, "Origins")
        assert_.equals(boxes[#boxes].entryKey, "LatePlugin")
    end)

    T.it("writes the setting a click changes", function()
        local ui = UI.login()
        ui.settings:OnShow()
        local box = checkboxes(ui.settings.TabUI.Collections)[2]

        box:SetChecked(false)
        click(box)
        assert_.isFalse(ui.private.Chronicles.Data:GetCollectionStatus("Origins"))
    end)
end)

T.describe("Character filter strip", function()
    local function chipFor(ui, value)
        for _, chip in ipairs(ui.strip.chipPool) do
            if chip:IsShown() and chip.data.value == value then
                return chip
            end
        end
    end

    T.it("offers one chip per collection holding characters, with its count", function()
        local ui = UI.login()
        ui.strip:Refresh()

        local chip = chipFor(ui, "Greatwars")
        local expected = #ui.characters:FilterItemsByCollection(ui.characters.allItems, "Greatwars")
        assert_.equals(chip.Text:GetText(), "The Great Wars " .. expected)
        assert_.isNil(chipFor(ui, "Origins"), "Origins has no character")
    end)

    T.it("narrows the rail to the chip, and clears on All", function()
        local ui = UI.login()
        ui.strip:Refresh()
        local total = #ui.characters.ItemList.elements

        chipFor(ui, "Legion"):OnClick()
        for _, element in ipairs(ui.characters.ItemList.elements) do
            assert_.equals(element.item.source, "Legion")
        end
        assert_.isTrue(chipFor(ui, "Legion").SelectedGlow:IsShown())

        ui.strip.chipPool[1]:OnClick()
        assert_.equals(#ui.characters.ItemList.elements, total)
    end)

    T.it("forgets a chip whose collection was disabled", function()
        local ui = UI.login()
        ui.strip:Refresh()
        chipFor(ui, "Legion"):OnClick()

        ui.private.Core.triggerEvent(
            ui.private.constants.events.SettingsCollectionChecked,
            {collectionName = "Legion", isActive = false},
            "spec"
        )

        assert_.isNil(ui.strip.activeChip)
        assert_.equals(#ui.characters.ItemList.elements, #ui.characters.allItems)
    end)

    T.it("wraps, and names what does not fit in a closing chip", function()
        local ui = UI.login()
        local items = {}
        for index = 1, 60 do
            table.insert(items, {name = "N" .. index, race = "A fairly long race " .. index})
        end
        ui.strip:BuildChipRow(items)

        local shown, last = 0, nil
        for _, chip in ipairs(ui.strip.chipPool) do
            if chip:IsShown() then
                shown = shown + 1
                last = chip
                local _, _, _, x, y = chip:GetPoint(1)
                assert_.isTrue(x + chip:GetWidth() <= 1176, "inside the row")
                assert_.isTrue(-y + chip:GetHeight() <= 87, "inside the band")
            end
        end
        assert_.equals(last.data.kind, "more")
        -- 60 values and "All"
        assert_.equals(#last.data.names, 61 - (shown - 1))
    end)
end)

T.describe("Main window", function()
    T.it("fits a screen smaller than itself and never grows", function()
        local fit = UI.login().env.MainFrameUIMixin.ComputeFitScale
        assert_.equals(fit(1920, 1080, 1525, 875), 1)
        assert_.near(fit(1365, 768, 1525, 875), 768 / 895)
        assert_.near(fit(1024, 768, 1525, 875), 1024 / 1545)
    end)

    T.it("comes back to the same spot at another scale", function()
        local ui = UI.login()
        ui.main:SetScale(0.5)
        ui.main:SetPoint("TOPLEFT", ui.env.UIParent, "TOPLEFT", 100, -40)
        ui.main:SaveFramePosition()

        ui.main:SetScale(1)
        ui.main:RestoreFramePosition()
        local _, _, _, x, y = ui.main:GetPoint(1)
        assert_.equals(x, 50)
        assert_.equals(y, -20)
    end)

    T.it("opens and closes without the panel functions the game refuses in combat", function()
        local ui = UI.login()
        ui.env.MainFrameUI = ui.main
        ui.env.ShowUIPanel = function() error("refused in combat") end
        ui.env.HideUIPanel = ui.env.ShowUIPanel

        ui.main:Hide()
        ui.private.Chronicles.UI.DisplayWindow()
        assert_.isTrue(ui.main:IsShown())
        ui.private.Chronicles.UI.DisplayWindow()
        assert_.isFalse(ui.main:IsShown())
    end)
end)

T.describe("Locales", function()
    local function strings(locale)
        return UI.login({locale = locale}).env.strings
    end

    -- The keys frFR.lua itself sets, without the enUS fallback
    local function keysSetBy(path)
        local keys = {}
        for line in io.lines(_G.H.repoRoot .. path) do
            local key = line:match('^%s*L%["(.-)"%]')
            if key then
                keys[key] = true
            end
        end
        return keys
    end

    T.it("translates every key, with the same placeholders", function()
        local english, french = strings("enUS"), strings("frFR")
        local translated = keysSetBy("Locales/frFR.lua")

        local function placeholders(text)
            local found = {}
            for placeholder in text:gmatch("%%[ds]") do
                table.insert(found, placeholder)
            end
            return table.concat(found)
        end

        for key, text in pairs(english) do
            if keysSetBy("Locales/enUS.lua")[key] then
                assert_.isTrue(translated[key] == true, "frFR misses " .. key)
                assert_.equals(placeholders(french[key]), placeholders(text), key)
            end
        end
        for key in pairs(translated) do
            assert_.isNotNil(english[key], "frFR has an unknown key " .. key)
        end
    end)
end)
