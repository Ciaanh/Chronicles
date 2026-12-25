--[[
    Chronicles Timeline Business Logic Module
    
    Phase 3 of Clean Code Reorganization - Timeline Business Logic Extraction
    
    This module extracts pure timeline business logic from Timeline.lua, separating:
    - Timeline calculation algorithms from UI display logic
    - Period generation and management from UI event distribution
    - Event counting and filtering from display coordination
    
    EXTRACTED RESPONSIBILITIES:
    - Timeline period calculation and generation
    - Event counting and aggregation within periods
    - Timeline configuration computation (overlapping, boundaries, etc.)
    - Period filtering and consolidation logic
    - Timeline pagination calculations
      DEPENDENCIES:
    - Chronicles.Data (for event data access)
    - private.Core.StateManager (for timeline state)
    - private.constants.config (for configuration values)
    
    USAGE:
    - Used by Timeline.lua for pure business logic
    - Used by UI components for timeline data
    - Maintains separation from presentation logic
--]]
local FOLDER_NAME, private = ...

-- Initialize TimelineBusiness module
if not private.Core then
    private.Core = {}
end
if not private.Core.Data then
    private.Core.Data = {}
end
private.Core.Data.TimelineBusiness = {}
local TimelineBusiness = private.Core.Data.TimelineBusiness

-- -------------------------
-- Timeline Configuration Logic
-- -------------------------

--[[
    Calculate timeline configuration based on data boundaries
    @param minYear [number] Minimum event year
    @param maxYear [number] Maximum event year  
    @param stepValue [number] Current timeline step value
    @return [table] Timeline configuration object
]]
function TimelineBusiness.calculateTimelineConfig(minYear, maxYear, stepValue)
    local chronicles = private.Core.Utils.HelperUtils.getChronicles()
    if not chronicles or not chronicles.Data then
        return {
            isOverlapping = false,
            pastEvents = false,
            futurEvents = false,
            before = 0,
            after = 0,
            minYear = 0,
            maxYear = 0,
            numberOfTimelineBlock = 0
        }
    end

    if not private.constants or not private.constants.config then
        return {
            isOverlapping = false,
            pastEvents = false,
            futurEvents = false,
            before = 0,
            after = 0,
            minYear = 0,
            maxYear = 0,
            numberOfTimelineBlock = 0
        }
    end

    local config = private.constants.config
    if not config.historyStartYear or not config.currentYear then
        return {
            isOverlapping = false,
            pastEvents = false,
            futurEvents = false,
            before = 0,
            after = 0,
            minYear = 0,
            maxYear = 0,
            numberOfTimelineBlock = 0
        }
    end

    local timelineConfig = {
        isOverlapping = false,
        pastEvents = false,
        futurEvents = false,
        before = 0,
        after = 0,
        minYear = minYear,
        maxYear = maxYear,
        numberOfTimelineBlock = 0
    }

    if (minYear < config.historyStartYear) then
        timelineConfig.minYear = config.historyStartYear
        timelineConfig.pastEvents = true
    end

    if (maxYear > config.currentYear) then
        timelineConfig.maxYear = config.currentYear
        timelineConfig.futurEvents = true
    end

    if (timelineConfig.minYear < 0 and timelineConfig.maxYear > 0) then
        timelineConfig.isOverlapping = true
    end

    if (timelineConfig.minYear < 0) then
        local beforeLength = math.abs(timelineConfig.minYear)
        timelineConfig.before = math.ceil(beforeLength / stepValue)
    end

    if (timelineConfig.maxYear > 0) then
        local afterLength = math.abs(timelineConfig.maxYear)
        timelineConfig.after = math.ceil(afterLength / stepValue)
    end

    if (timelineConfig.isOverlapping) then
        timelineConfig.numberOfTimelineBlock = timelineConfig.before + timelineConfig.after
    else
        local length = math.abs(timelineConfig.minYear - timelineConfig.maxYear)
        timelineConfig.numberOfTimelineBlock = math.ceil(length / stepValue)
    end

    if (timelineConfig.pastEvents == true) then
        timelineConfig.numberOfTimelineBlock = timelineConfig.numberOfTimelineBlock + 1
        if (timelineConfig.isOverlapping) then
            timelineConfig.before = timelineConfig.before + 1
        end
    end

    if (timelineConfig.futurEvents == true) then
        timelineConfig.numberOfTimelineBlock = timelineConfig.numberOfTimelineBlock + 1
        if (timelineConfig.isOverlapping) then
            timelineConfig.after = timelineConfig.after + 1
        end
    end

    return timelineConfig
end

-- -------------------------
-- Event Counting and Analysis
-- -------------------------

--[[
    Get date profile index for current step value
    @param date [number] The date to get index for
    @return [number] Date index for current step
]]
function TimelineBusiness.getDateCurrentStepIndex(date)
    local chronicles = private.Core.Utils.HelperUtils.getChronicles()

    if not chronicles or not chronicles.Data or not chronicles.Data.ComputeEventDateProfile then
        return 0
    end
    local dateProfile = chronicles.Data:ComputeEventDateProfile(date)
    local currentStepValue =
        private.Core.StateManager.getState(private.Core.StateManager.buildTimelineKey("currentStep"))

    if (currentStepValue == 1000) then
        return dateProfile.mod1000 or 0
    elseif (currentStepValue == 500) then
        return dateProfile.mod500 or 0
    elseif (currentStepValue == 100) then
        return dateProfile.mod100 or 0
    elseif (currentStepValue == 10) then
        return dateProfile.mod10 or 0
    else
        return 0
    end
end

--[[
    Get periods filling data for current step
    @return [table] Periods filling data organized by step value
]]
function TimelineBusiness.getCurrentStepPeriodsFilling()
    local chronicles = private.Core.Utils.HelperUtils.getChronicles()
    if not chronicles or not chronicles.Data then
        return {}
    end

    local eventDates = private.Core.Cache.getPeriodsFillingBySteps()
    if eventDates == nil then
        return {}
    end
    local currentStepValue =
        private.Core.StateManager.getState(private.Core.StateManager.buildTimelineKey("currentStep"))

    if (currentStepValue == 1000) then
        return eventDates.mod1000 or {}
    elseif (currentStepValue == 500) then
        return eventDates.mod500 or {}
    elseif (currentStepValue == 100) then
        return eventDates.mod100 or {}
    elseif (currentStepValue == 10) then
        return eventDates.mod10 or {}
    else
        return {}
    end
end

--[[
    Count events within a timeline period block
    @param block [table] Timeline period block with lower and upper
    @return [number] Number of events in the period
]]
function TimelineBusiness.countEventsInPeriod(block)
    local chronicles = private.Core.Utils.HelperUtils.getChronicles()
    if not chronicles or not chronicles.Data then
        return 0
    end

    if not private.constants or not private.constants.config then
        return 0
    end

    local config = private.constants.config
    if not config.mythos or not config.futur or not config.historyStartYear or not config.currentYear then
        return 0
    end

    local eventCount = 0
    local originalLower = block.lower
    local originalUpper = block.upper

    local isMytosPeriod = (originalLower == config.mythos)
    local isFuturePeriod = (originalUpper == config.futur)
    if isMytosPeriod then
        -- For mythos period: manually search for events before historyStartYear
        local mythosYearEnd = config.historyStartYear - 1
        local foundEvents = private.Core.Cache.getSearchEvents(config.mythos, mythosYearEnd)
        if foundEvents ~= nil then
            eventCount = #foundEvents
        end
    elseif isFuturePeriod then
        -- For future period: manually search for events beyond currentYear
        local futureYearStart = config.currentYear + 1
        local foundEvents = private.Core.Cache.getSearchEvents(futureYearStart, config.futur)
        if foundEvents ~= nil then
            eventCount = #foundEvents
        end
    else
        -- Regular period processing
        local lowerBound = originalLower
        local upperBound = originalUpper
        if (lowerBound < config.historyStartYear) then
            lowerBound = config.historyStartYear
        end
        if (upperBound > config.currentYear) then
            upperBound = config.currentYear
        end

        local lowerDateIndex = TimelineBusiness.getDateCurrentStepIndex(lowerBound)
        local upperDateIndex = TimelineBusiness.getDateCurrentStepIndex(upperBound)

        if upperDateIndex == nil or lowerDateIndex == nil then
            return eventCount
        end

        local periodsFilling = TimelineBusiness.getCurrentStepPeriodsFilling()
        if periodsFilling == nil then
            return eventCount
        end

        local lastDateIndex = upperDateIndex
        if (lowerDateIndex < upperDateIndex) then
            lastDateIndex = upperDateIndex - 1
        elseif (lowerDateIndex > upperDateIndex) then
            return eventCount
        end

        -- An event spanning several buckets is listed in every one of them, so
        -- the ids are collected into a set before being counted.
        local countedEventIds = {}
        for dateIndex = lowerDateIndex, lastDateIndex, 1 do
            local periodEvents = periodsFilling[dateIndex]
            if (periodEvents ~= nil) then
                for _, eventId in ipairs(periodEvents) do
                    if not countedEventIds[eventId] then
                        countedEventIds[eventId] = true
                        eventCount = eventCount + 1
                    end
                end
            end
        end
    end

    return eventCount
end

-- -------------------------
-- Timeline Period Generation
-- -------------------------

--[[
    Generate timeline periods based on configuration
    @param stepValue [number] Current timeline step value
    @return [table] Array of timeline periods with bounds and event data
]]
function TimelineBusiness.generateTimelinePeriods(stepValue)
    local cache = private.Core.Cache
    if not cache or not cache.getMinEventYear or not cache.getMaxEventYear then
        return TimelineBusiness.generateDefaultPeriods(stepValue)
    end

    -- Both bounds are nil when no enabled collection holds an event; the
    -- default periods keep an empty timeline navigable.
    local minYear = cache.getMinEventYear()
    local maxYear = cache.getMaxEventYear()

    if not minYear or not maxYear or minYear > maxYear then
        return TimelineBusiness.generateDefaultPeriods(stepValue)
    end

    local timelineConfig = TimelineBusiness.calculateTimelineConfig(minYear, maxYear, stepValue)
    local timelineBlocks = {}

    for blockIndex = 1, timelineConfig.numberOfTimelineBlock do
        local minValue = 0
        local maxValue = 0

        if (timelineConfig.isOverlapping) then
            if (blockIndex <= timelineConfig.before) then
                minValue = -((timelineConfig.before - blockIndex + 1) * stepValue)
                maxValue = -((timelineConfig.before - blockIndex) * stepValue) - 1
            else
                minValue = ((blockIndex - timelineConfig.before - 1) * stepValue)
                maxValue = ((blockIndex - timelineConfig.before) * stepValue) - 1
            end
        else
            if (timelineConfig.pastEvents == true and blockIndex == 1) then
                minValue = timelineConfig.minYear - 2
                maxValue = timelineConfig.minYear - 1
            elseif (timelineConfig.futurEvents == true and blockIndex == timelineConfig.numberOfTimelineBlock) then
                minValue = timelineConfig.maxYear + 1
                maxValue = timelineConfig.maxYear + 2
            else
                minValue = timelineConfig.minYear + ((blockIndex - 1) * stepValue) + 1
                maxValue = timelineConfig.minYear + (blockIndex * stepValue)
            end
        end
        local period = {
            lower = minValue,
            upper = maxValue,
            text = nil,
            hasEvents = nil
        }

        if (maxValue > private.constants.config.currentYear) then
            if (minValue > private.constants.config.currentYear) then
                period.lower = private.constants.config.currentYear + 1
                period.upper = private.constants.config.futur
                period.text = nil
            else
                period.upper = private.constants.config.currentYear
            end
        elseif (maxValue < private.constants.config.historyStartYear) then
            if (minValue < private.constants.config.historyStartYear) then
                period.lower = private.constants.config.mythos
                period.upper = private.constants.config.historyStartYear - 1
                period.text = nil
            else
                period.upper = private.constants.config.historyStartYear
            end
        end

        -- Calculate event data for this period
        local nbEvents = TimelineBusiness.countEventsInPeriod(period)
        period.hasEvents = nbEvents > 0
        period.nbEvents = nbEvents

        table.insert(timelineBlocks, period)
    end

    return timelineBlocks
end

--[[
    Generate default timeline periods when no events are loaded
    @param stepValue [number] Current timeline step value
    @return [table] Array of default timeline periods
]]
function TimelineBusiness.generateDefaultPeriods(stepValue)
    local defaultMinYear = -10000
    local defaultMaxYear = private.constants.config.currentYear
    local timelineConfig = TimelineBusiness.calculateTimelineConfig(defaultMinYear, defaultMaxYear, stepValue)
    local timelineBlocks = {}

    -- Generate a reasonable number of default periods
    for blockIndex = 1, timelineConfig.numberOfTimelineBlock do
        local minValue = 0
        local maxValue = 0

        if (timelineConfig.isOverlapping) then
            if (blockIndex <= timelineConfig.before) then
                minValue = -((timelineConfig.before - blockIndex + 1) * stepValue)
                maxValue = -((timelineConfig.before - blockIndex) * stepValue) - 1
            else
                minValue = ((blockIndex - timelineConfig.before - 1) * stepValue)
                maxValue = ((blockIndex - timelineConfig.before) * stepValue) - 1
            end
        else
            if (timelineConfig.pastEvents == true and blockIndex == 1) then
                minValue = timelineConfig.minYear - 2
                maxValue = timelineConfig.minYear - 1
            elseif (timelineConfig.futurEvents == true and blockIndex == timelineConfig.numberOfTimelineBlock) then
                minValue = timelineConfig.maxYear + 1
                maxValue = timelineConfig.maxYear + 2
            else
                minValue = timelineConfig.minYear + ((blockIndex - 1) * stepValue) + 1
                maxValue = timelineConfig.minYear + (blockIndex * stepValue)
            end
        end
        local period = {
            lower = minValue,
            upper = maxValue,
            text = nil,
            hasEvents = false,
            nbEvents = 0
        }

        -- Handle special period types
        if (maxValue > private.constants.config.currentYear) then
            if (minValue > private.constants.config.currentYear) then
                period.lower = private.constants.config.currentYear + 1
                period.upper = private.constants.config.futur
                period.text = nil
            else
                period.upper = private.constants.config.currentYear
            end
        elseif (maxValue < private.constants.config.historyStartYear) then
            if (minValue < private.constants.config.historyStartYear) then
                period.lower = private.constants.config.mythos
                period.upper = private.constants.config.historyStartYear - 1
                period.text = nil
            else
                period.upper = private.constants.config.historyStartYear
            end
        end

        table.insert(timelineBlocks, period)
    end

    return timelineBlocks
end

--[[
    Consolidate timeline periods by merging adjacent empty periods
    @param timelineBlocks [table] Array of raw timeline periods
    @return [table] Array of consolidated timeline periods
]]
function TimelineBusiness.consolidateTimelinePeriods(timelineBlocks)
    local displayableTimeFrames = {}

    for j, value in ipairs(timelineBlocks) do
        local nextValue = timelineBlocks[j + 1]

        if (nextValue ~= nil) then
            if (value.hasEvents == true or (value.hasEvents == false and nextValue.hasEvents == true)) then
                table.insert(
                    displayableTimeFrames,
                    {
                        lower = value.lower,
                        upper = value.upper,
                        text = value.text,
                        hasEvents = value.hasEvents,
                        nbEvents = value.nbEvents
                    }
                )
            end

            if (value.hasEvents == false and nextValue.hasEvents == false) then
                nextValue.lower = value.lower
            end
        else
            table.insert(
                displayableTimeFrames,
                {
                    lower = value.lower,
                    upper = value.upper,
                    text = value.text,
                    hasEvents = value.hasEvents,
                    nbEvents = value.nbEvents
                }
            )
        end
    end

    return displayableTimeFrames
end

-- -------------------------
-- Timeline Pagination Logic
-- -------------------------

--[[
    Calculate pagination parameters for timeline display
    @param periods [table] Array of timeline periods
    @param currentPage [number] Current page number (optional)
    @return [table] Pagination data with bounds and navigation info
]]
function TimelineBusiness.calculateTimelinePagination(periods, currentPage)
    if periods == nil then
        return {
            currentPage = 1,
            maxPage = 1,
            firstIndex = 1,
            pageSize = private.constants.config.timeline.pageSize,
            totalPeriods = 0,
            showPrevious = false,
            showNext = false
        }
    end

    local pageSize = private.constants.config.timeline.pageSize
    local numberOfCells = #periods
    local maxPageValue = math.ceil(numberOfCells / pageSize)
    if (currentPage == nil) then
        currentPage = maxPageValue
        private.Core.StateManager.setState(
            private.Core.StateManager.buildTimelineKey("currentPage"),
            currentPage,
            "Timeline page initialized to last page"
        )
    end
    if (currentPage < 1) then
        currentPage = 1
        private.Core.StateManager.setState(
            private.Core.StateManager.buildTimelineKey("currentPage"),
            currentPage,
            "Timeline page clamped to minimum"
        )
    end

    if (currentPage > maxPageValue) then
        currentPage = maxPageValue
        private.Core.StateManager.setState(
            private.Core.StateManager.buildTimelineKey("currentPage"),
            currentPage,
            "Timeline page clamped to maximum"
        )
    end

    -- Calculate page bounds
    local firstIndex = 1 + ((currentPage - 1) * pageSize)

    if (firstIndex <= 1) then
        firstIndex = 1
        currentPage = 1
    end

    if ((firstIndex + pageSize - 1) >= numberOfCells) then
        -- Fewer periods than a full page would otherwise yield a negative index,
        -- which the period and label distribution then reads past the array.
        firstIndex = math.max(1, numberOfCells - (pageSize - 1))
        currentPage = maxPageValue
    end

    -- Calculate navigation button visibility
    local showPrevious = (currentPage > 1)
    local showNext = (currentPage < maxPageValue)

    return {
        currentPage = currentPage,
        maxPage = maxPageValue,
        firstIndex = firstIndex,
        pageSize = pageSize,
        totalPeriods = numberOfCells,
        showPrevious = showPrevious,
        showNext = showNext
    }
end

--[[
    Calculate page index for a specific year (with periods parameter)
    @param year [number] The year to find page for
    @param periods [table] Array of timeline periods
    @return [number] Page index containing the specified year
]]
function TimelineBusiness.getYearPageIndexWithPeriods(year, periods)
    local selectedYear = year
    local pageSize = private.constants.config.timeline.pageSize
    local numberOfCells = #periods

    -- If no year specified, use current page's middle year
    if (selectedYear == nil) then
        local currentPage =
            private.Core.StateManager.getState(private.Core.StateManager.buildTimelineKey("currentPage")) or 1
        local firstIndex = 1 + ((currentPage - 1) * pageSize)
        local lastIndex = math.min(currentPage * pageSize, numberOfCells)

        if (firstIndex <= 1) then
            firstIndex = 1
        end
        if (lastIndex > numberOfCells) then
            firstIndex = math.max(1, numberOfCells - pageSize + 1)
            lastIndex = numberOfCells
        end

        local firstIndexBounds = periods[firstIndex]
        local lastIndexBounds = periods[lastIndex]

        if (firstIndexBounds ~= nil and lastIndexBounds ~= nil) then
            local lowerBoundYear = firstIndexBounds.lower
            local upperBoundYear = lastIndexBounds.upper
            selectedYear = math.floor((lowerBoundYear + upperBoundYear) / 2)
        else
            selectedYear = 0
        end
    end

    -- Find the period that contains the selected year
    local periodIndex = nil
    for i, period in ipairs(periods) do
        -- Check if year falls within this period's bounds
        if selectedYear >= period.lower and selectedYear <= period.upper then
            periodIndex = i
            break
        end
        -- Special handling for mythos period (negative values)
        if period.lower == private.constants.config.mythos and selectedYear < private.constants.config.historyStartYear then
            periodIndex = i
            break
        end
        -- Special handling for future period
        if period.upper == private.constants.config.futur and selectedYear > private.constants.config.currentYear then
            periodIndex = i
            break
        end
    end

    -- If no period found, find the closest one
    if periodIndex == nil then
        local closestDistance = math.huge
        for i, period in ipairs(periods) do
            local distance
            if selectedYear < period.lower then
                distance = period.lower - selectedYear
            elseif selectedYear > period.upper then
                distance = selectedYear - period.upper
            else
                distance = 0
            end

            if distance < closestDistance then
                closestDistance = distance
                periodIndex = i
            end
        end
    end

    -- If still no period found, default to first period
    if periodIndex == nil then
        periodIndex = 1
    end

    -- Calculate which page contains this period
    local pageIndex = math.ceil(periodIndex / pageSize)

    -- Ensure page index is within valid bounds
    local maxPage = math.ceil(numberOfCells / pageSize)
    pageIndex = math.max(1, math.min(pageIndex, maxPage))

    return pageIndex
end

--[[
    Get step value index from the configuration
    @param stepValue [number] The step value to find index for
    @return [number] Index of the step value in configuration
]]
function TimelineBusiness.getStepValueIndex(stepValue)
    local index = {}
    for k, v in pairs(private.constants.config.stepValues) do
        index[v] = k
    end
    return index[stepValue]
end

-- -------------------------
-- Event density
-- -------------------------

--[[
    Classify an event count against the density ladder.

    The one place the ladder is walked. Both consumers go through it: the period mixin, to pick which
    crystal to draw, and the legend, to say what each crystal means. A count below no tier's ceiling is
    dense; a period with no events at all is a fourth, separate case the caller handles, because "empty"
    is not a density.

    @param eventCount [number|nil] Events in the period
    @return [string] The texture name to draw, without the "-selected" suffix
    @return [number|nil] The winning tier's ceiling, nil for the dense case
]]
function TimelineBusiness.getEventDensityTexture(eventCount)
    local timelineConfig = private.constants.config.timeline
    local count = eventCount or 0

    for _, tier in ipairs(timelineConfig.densityTiers or {}) do
        if count < tier.below then
            return tier.texture, tier.below
        end
    end

    return timelineConfig.denseTexture, nil
end

-- -------------------------
-- Main Timeline Business Logic Interface
-- -------------------------

--[[
    Compute complete timeline periods for current state
    @return [table] Array of displayable timeline periods
]]
function TimelineBusiness.computeTimelinePeriods()
    local stepValue = private.Core.StateManager.getState(private.Core.StateManager.buildTimelineKey("currentStep"))

    -- A step saved before its value was retired from stepValues has no index,
    -- which would leave the zoom buttons doing arithmetic on nil.
    if (stepValue == nil or TimelineBusiness.getStepValueIndex(stepValue) == nil) then
        stepValue = private.constants.config.stepValues[1]
        private.Core.StateManager.setState(
            private.Core.StateManager.buildTimelineKey("currentStep"),
            stepValue,
            "Timeline step initialized"
        )
    end

    -- Generate raw timeline periods
    local rawPeriods = TimelineBusiness.generateTimelinePeriods(stepValue)

    -- Consolidate periods by merging adjacent empty ones
    local consolidatedPeriods = TimelineBusiness.consolidateTimelinePeriods(rawPeriods)

    return consolidatedPeriods
end

--[[
    Get page index for a specific year (simplified interface)
    @param year [number] Target year
    @return [number] Page index containing the year
]]
function TimelineBusiness.getYearPageIndex(year)
    if not year or type(year) ~= "number" then
        return 1
    end

    -- Get current timeline periods and delegate to the full implementation
    local periods = TimelineBusiness.computeTimelinePeriods()
    if not periods or #periods == 0 then
        return 1
    end

    return TimelineBusiness.getYearPageIndexWithPeriods(year, periods)
end

-- -------------------------
-- Navigation and Period Breakdown
-- -------------------------

local ERA_EVENT_TYPE = 2 -- constants.eventType[2] = "era"

--[[
    The entries of the Navigator's "jump to era" menu

    Era events are the landmarks a reader navigates by: the Expansions collection holds one per
    expansion, and story collections open their own chapters with one. Mythos and Futur sentinels are
    skipped, a menu item that jumps to "year -999999" helps nobody.

    @param events [table] Sequential array of event records (the SearchEngine projections)
    @return [table] Sequential array of {year, label, source}, sorted by year, then order, then label
]]
function TimelineBusiness.buildEraEntries(events)
    local config = private.constants and private.constants.config or {}
    local entries = {}

    for _, event in ipairs(events or {}) do
        local year = event.yearStart
        local isSentinel = year == config.mythos or year == config.futur

        if event.eventType == ERA_EVENT_TYPE and type(year) == "number" and not isSentinel and event.label then
            table.insert(entries, {year = year, label = event.label, source = event.source, order = event.order or 0})
        end
    end

    table.sort(
        entries,
        function(a, b)
            if a.year ~= b.year then
                return a.year < b.year
            end
            if a.order ~= b.order then
                return a.order < b.order
            end
            return a.label < b.label
        end
    )

    return entries
end

--[[
    Split a period into equal year buckets and count the events that start in each

    Drives the bars above the event rail. An event is counted once, in the bucket holding its
    yearStart clamped into the period: a period lists every event that overlaps it, so an event that
    began earlier counts in the first bucket and the bars add up to the rail's count. A period whose
    span does not divide evenly gives its last bucket the remainder.

    @param events [table] Sequential array of event records
    @param lower [number] First year of the period, inclusive
    @param upper [number] Last year of the period, inclusive
    @param bucketCount [number] How many buckets to produce (clamped to the number of years)
    @return [table] Sequential array of {lower, upper, count}; empty when the period is unbounded
]]
function TimelineBusiness.buildYearBuckets(events, lower, upper, bucketCount)
    local config = private.constants and private.constants.config or {}
    if type(lower) ~= "number" or type(upper) ~= "number" or upper < lower then
        return {}
    end
    if lower == config.mythos or upper == config.futur then
        return {}
    end

    local span = upper - lower + 1
    local count = math.max(1, math.min(bucketCount or 10, span))
    local size = math.floor(span / count)

    local buckets = {}
    for index = 1, count do
        local bucketLower = lower + (index - 1) * size
        local bucketUpper = index == count and upper or (bucketLower + size - 1)
        buckets[index] = {lower = bucketLower, upper = bucketUpper, count = 0}
    end

    for _, event in ipairs(events or {}) do
        local year = event.yearStart
        if type(year) == "number" then
            local clamped = math.max(lower, math.min(upper, year))
            local index = math.min(count, math.floor((clamped - lower) / size) + 1)
            buckets[index].count = buckets[index].count + 1
        end
    end

    return buckets
end

--[[
    Whether an event falls in a bucket, by the same clamping rule buildYearBuckets counts with

    @param event [table] Event record
    @param bucket [table] {lower, upper} from buildYearBuckets
    @param periodLower [number] First year of the period the bucket belongs to
    @param periodUpper [number] Last year of that period
    @return [boolean]
]]
function TimelineBusiness.isEventInBucket(event, bucket, periodLower, periodUpper)
    local year = event and event.yearStart
    if type(year) ~= "number" or not bucket then
        return false
    end

    local clamped = math.max(periodLower, math.min(periodUpper, year))
    return clamped >= bucket.lower and clamped <= bucket.upper
end

--[[
    Whether a period on the grid is the selected one

    A year search selects a single year (isYearSpecific), which never equals a period's bounds: the
    period that contains the year is the one to highlight.

    @param period [table|nil] Period drawn in a cell
    @param selection [table|nil] The ui.selectedPeriod state
    @return [boolean]
]]
function TimelineBusiness.isPeriodSelected(period, selection)
    if not period or not selection or not selection.lower or not selection.upper then
        return false
    end

    if selection.isYearSpecific then
        return selection.lower >= period.lower and selection.upper <= period.upper
    end

    return selection.lower == period.lower and selection.upper == period.upper
end

--[[
    Count events per event type

    @param events [table] Sequential array of event records
    @return [table] Map of eventType id to count, and the total as a second value
]]
function TimelineBusiness.countEventsByType(events)
    local counts = {}
    local total = 0

    for _, event in ipairs(events or {}) do
        local eventType = event.eventType or 0
        counts[eventType] = (counts[eventType] or 0) + 1
        total = total + 1
    end

    return counts, total
end

return TimelineBusiness
