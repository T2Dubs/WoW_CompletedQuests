local ADDON, ns = ...

local maxQueries = 25
local queue = {}
local inFlight = 0
local head = 1

local function Pump()
    while inFlight < maxQueries and head <= #queue do
        local id = queue[head]; head = head + 1
        if ns.titles[id] == nil and not ns.pendingTitles[id] then
            ns.pendingTitles[id] = true
            inFlight = inFlight + 1
            C_QuestLog.RequestLoadQuestByID(id)
        end
    end
end

function ns.StartLoading()
    queue = {}
    head = 1
    for _, questID in ipairs(C_QuestLog.GetAllCompletedQuestIDs() or {}) do
        ns.GetTitle(questID)
        if ns.titles[questID] == nil then queue[#queue + 1] = questID end
    end
    Pump()
end

function ns.ResetLoader()
    inFlight = 0
    queue = {}
    head = 1
end

function ns.OnTitleLoaded()
    inFlight = inFlight - 1
    Pump()
end

function ns.GetLoadProgress()
    return (#queue - head + 1) + inFlight
end

function ns.IsLoading()
    return ns.GetLoadProgress() > 0
end