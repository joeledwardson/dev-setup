barWidget.setVisible(false)
local pulse = false
noctalia.runStream([[while :; do ~/.config/hypr/scripts/record-status.sh; sleep 0.5; done]], function(line)
    local state = noctalia.json.decode(line)
    if not state then return end
    local recording = state.class == "recording"
    barWidget.setVisible(recording)
    if recording then
        pulse = not pulse
        barWidget.setText("● REC")
        barWidget.setColor(if pulse then "#ff525e" else "#ffadb1")
        barWidget.setTooltip(state.tooltip)
    end
end)
