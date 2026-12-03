local ADDON, ns = ...

ns.pendingTitles = {}

function ns.GetTitle(questID)
    local glob = ns.titles[questID]
    if glob ~= nil then
        return glob or nil
    end

    local hist = CompletedQuestsDB.history[questID]
    if hist and hist.title then
        ns.titles[questID] = hist.title
        return hist.title
    end

    local title = C_QuestLog.GetTitleForQuestID(questID)
    if title and title ~= "" then
        ns.titles[questID] = title
        return title
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("QUEST_TURNED_IN")
events:RegisterEvent("QUEST_DATA_LOAD_RESULT")

events:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... ~= ADDON then return end
        CompletedQuestsDB = CompletedQuestsDB or {}
        CompletedQuestsDB.history = CompletedQuestsDB.history or {}
        CompletedQuestsDB.minimap = CompletedQuestsDB.minimap or {}

        CachedQuestTitlesDB = CachedQuestTitlesDB or {}
        if CachedQuestTitlesDB.locale ~= GetLocale() then
            CachedQuestTitlesDB.locale = GetLocale()
            CachedQuestTitlesDB.titles = {}
        end
        ns.titles = CachedQuestTitlesDB.titles
        ns.CreateMinimapButton()
        events:UnregisterEvent("ADDON_LOADED")

    elseif event == "QUEST_TURNED_IN" then
        local questID = ...
        local title = C_QuestLog.GetTitleForQuestID(questID)
        if title and title ~= "" then ns.titles[questID] = title end

        CompletedQuestsDB.history[questID] = {
            title = title,
            time = time(),
            zone = GetRealZoneText(),
        }
        ns.ScheduleRefresh()

    elseif event == "QUEST_DATA_LOAD_RESULT" then
        local questID, success = ...
        if not ns.pendingTitles[questID] then return end
        ns.pendingTitles[questID] = nil
        local title = success and C_QuestLog.GetTitleForQuestID(questID)

        if title and title ~= "" then
            ns.titles[questID] = title
        else
            ns.titles[questID] = false
        end

        ns.OnTitleLoaded()
        ns.ScheduleRefresh()
    end
end)
