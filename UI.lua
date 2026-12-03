local ADDON, ns = ...

local frame, scrollBox
local searchText = ""
local showHidden = false

local function SortById(a, b)
    return a.questID < b.questID
end

function ns.CompareEntries(a, b)
    if a.title ~= nil and b.title == nil then return true end
    if a.title == nil and b.title ~= nil then return false end
    if a.title ~= nil and b.title ~= nil and a.title ~= b.title then return a.title < b.title end

    return SortById(a, b)
end

local function BuildEntries()
    local groups, entries, seen = {}, {}, {}
    local filter = searchText:lower()
    local loading = ns.IsLoading()

    local function add(questID)
        if seen[questID] then return end
        seen[questID] = true
        if ns.titles[questID] == false and not showHidden and not loading then return end

        local title = ns.GetTitle(questID)
        if filter ~= "" then
            local hit = (title and title:lower():find(filter, 1, true))
                or tostring(questID):find(filter, 1, true)
            if not hit then return end
        end

        local rec = CompletedQuestsDB.history[questID]

        if title ~= nil then 
            if not groups[title] then
                groups[title] = { ids = {} }
            end
            local groupIDs = groups[title].ids
            groupIDs[#groupIDs + 1] = questID
        else 
            entries[#entries + 1] = {
                questID = questID,
                title = title,
                completedAt = rec and rec.time,
                zone = rec and rec.zone,
            }
        end
    end

    for _, questID in ipairs(C_QuestLog.GetAllCompletedQuestIDs() or {}) do
        add(questID)
    end
    for questID in pairs(CompletedQuestsDB.history) do
        add(questID)
    end

    for title, group in pairs(groups) do
        local latest = nil
        for _, id in ipairs(group.ids or {}) do
            local rec = CompletedQuestsDB.history[id]
            if rec and (latest == nil or rec.time > latest.time) then
                latest = rec
            end
        end

        table.sort(group.ids)
        local entry = { questID = group.ids[1], title = title, ids = group.ids }
        entry.completedAt = latest and latest.time
        entry.zone = latest and latest.zone 
        entries[#entries + 1] = entry
    end

    if loading then 
        table.sort(entries, SortById)
    else
        table.sort(entries, ns.CompareEntries)
    end
    return entries
end

function ns.Refresh()
    if not (frame and frame:IsShown()) then return end
    local entries = BuildEntries()
    scrollBox:SetDataProvider(CreateDataProvider(entries), ScrollBoxConstants.RetainScrollPosition)
    
    if ns.IsLoading() then
        frame.countText:SetFormattedText("%s quests - loading titles (%s left)", BreakUpLargeNumbers(#entries), BreakUpLargeNumbers(ns.GetLoadProgress()))
    else
        frame.countText:SetFormattedText("%s quests", BreakUpLargeNumbers(#entries))
    end
end

local refreshQueued = false
function ns.ScheduleRefresh()
    if refreshQueued then return end
    refreshQueued = true
    C_Timer.After(0.3, function()
        refreshQueued = false
        ns.Refresh()
    end)
end

local function Row_OnEnter(row)
    local e = row.entry
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:AddLine(e.title or ("Quest #" .. e.questID), 1, 1, 1)
    if e.ids ~= nil and #e.ids > 1 then 
        GameTooltip:AddLine("Quest IDs: " .. table.concat(e.ids, ", "), nil, nil, nil, true) 
    else
        GameTooltip:AddLine("Quest ID: " .. e.questID)
    end
    if e.completedAt then
        GameTooltip:AddLine("Completed: " .. date("%Y-%m-%d %H:%M", e.completedAt))
    end
    if e.zone and e.zone ~= "" then
        GameTooltip:AddLine("Zone: " .. e.zone)
    end
    GameTooltip:Show()
end

local function InitRow(row, entry)
    if not row.label then
        row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.label:SetPoint("LEFT", 4, 0)
        row.label:SetPoint("RIGHT", -80, 0)
        row.label:SetJustifyH("LEFT")
        row.label:SetWordWrap(false)

        row.dateText = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        row.dateText:SetPoint("RIGHT", -4, 0)

        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        row:SetScript("OnEnter", Row_OnEnter)
        row:SetScript("OnLeave", GameTooltip_Hide)
    end

    row.entry = entry
    local title = entry.title or ns.GetTitle(entry.questID)
    if title then
        if entry.ids ~= nil and #entry.ids > 1 then 
            row.label:SetText(title .. " (" .. #entry.ids .. ")")
        else row.label:SetText(title)
        end
    elseif ns.titles[entry.questID] == false then
        row.label:SetText("|cff808080Hidden flag #" .. entry.questID .. "|r")
    else
        row.label:SetText("|cff808080Loading #" .. entry.questID .. "...|r")
    end
    row.dateText:SetText(entry.completedAt and date("%Y-%m-%d", entry.completedAt) or "")
end

local function CreateMainFrame()
    frame = CreateFrame("Frame", "CompletedQuestsFrame", UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(440, 520)
    frame:SetPoint("CENTER")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:SetScript("OnShow", ns.Refresh)
    frame:Hide()
    tinsert(UISpecialFrames, "CompletedQuestsFrame") -- Escape closes it

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("TOP", 0, -5)
    title:SetText("Completed Quests")

    local search = CreateFrame("EditBox", nil, frame, "SearchBoxTemplate")
    search:SetSize(220, 20)
    search:SetPoint("TOPLEFT", 18, -32)
    search:HookScript("OnTextChanged", function(self)
        searchText = self:GetText() or ""
        ns.Refresh()
    end)

    local hidden = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    hidden:SetSize(24, 24)
    hidden:SetPoint("LEFT", search, "RIGHT", 12, 0)
    hidden.text:SetText("Show hidden flags")
    hidden:SetScript("OnClick", function(self)
        showHidden = self:GetChecked()
        ns.Refresh()
    end)

    frame.countText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.countText:SetPoint("BOTTOMLEFT", 16, 10)

    scrollBox = CreateFrame("Frame", nil, frame, "WowScrollBoxList")
    scrollBox:SetPoint("TOPLEFT", 12, -60)
    scrollBox:SetPoint("BOTTOMRIGHT", -30, 28)

    local scrollBar = CreateFrame("EventFrame", nil, frame, "MinimalScrollBar")
    scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 6, 0)
    scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 6, 0)

    local view = CreateScrollBoxListLinearView()
    view:SetElementExtent(20)
    view:SetElementInitializer("Button", InitRow)
    ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, view)
end

function ns.Toggle()
    if not frame then CreateMainFrame() end
    frame:SetShown(not frame:IsShown())
    if frame:IsShown() then ns.StartLoading() end
end

SLASH_COMPLETEDQUESTS1 = "/cq"
SLASH_COMPLETEDQUESTS2 = "/completedquests"
SlashCmdList.COMPLETEDQUESTS = function(msg)
    msg = strtrim(msg or ""):lower()
    if msg == "resetcache" then
        wipe(ns.titles)
        wipe(ns.pendingTitles)
        ns.ResetLoader()
        if frame and frame:IsShown() then ns.StartLoading() end
        ns.Refresh()
        print("CompletedQuests: title cache cleared")
    else
        ns.Toggle()
    end
end
