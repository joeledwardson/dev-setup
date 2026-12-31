local groupMode = false
local function refresh()
    noctalia.runAsync({"hyprctl", "-j", "monitors"}, function(result)
        local monitors = noctalia.json.decode(result.stdout)
        if not monitors then return end
        for _, monitor in ipairs(monitors) do
            if monitor.name == barWidget.outputName() then
                local magic = monitor.specialWorkspace.name == "special:magic"
                local color = "#ff994c"
                local label = "magic"
                if not magic then
                    label = "●"
                    color = "#ffce57"
                end
                if groupMode then
                    label = "GROUP"
                    color = "#d49bff"
                end
                barWidget.setText(label)
                barWidget.setColor(color)
                barWidget.setTooltip(monitor.name .. "  ·  Toggle magic workspace")
                barWidget.setVisible(groupMode or magic or (#monitors > 1 and monitor.focused))
            end
        end
    end)
end

noctalia.compositor.subscribe({}, function(event, data)
    if event == "submap" then
        groupMode = data == "interactive_group"
        refresh()
    elseif event == "focusedmon" or event == "activespecial" or event == "monitoradded" or event == "monitorremoved" or event == "reset" then
        refresh()
    end
end)

function onClick()
    noctalia.runAsync({"hyprctl", "dispatch", "hl.dsp.workspace.toggle_special('magic')"})
end
refresh()
