local ADDON, ns = ...

function ns.CreateMinimapButton()
    local LDB = LibStub("LibDataBroker-1.1")
    local DBI = LibStub("LibDBIcon-1.0")

    local obj = LDB:NewDataObject(ADDON, {
        type = "launcher",
        icon = "Interface\\Icons\\achievement_quests_completed_08",
        OnClick = function(clickedFrame, mouseButton)
            ns.Toggle()
        end,
        OnTooltipShow = function(tooltip)
            tooltip:AddLine("Completed Quests")
        end,
    })

    DBI:Register(ADDON, obj, CompletedQuestsDB.minimap)
end