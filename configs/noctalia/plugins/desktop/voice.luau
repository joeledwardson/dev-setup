barWidget.setVisible(false)
barWidget.setGlyph("microphone")
barWidget.setTooltip("Toggle dictation  ·  Super + U")
local pulse = false
noctalia.runStream([[while :; do ~/.config/hypr/scripts/dictation.sh status; sleep 0.6; done]], function(line)
    local state = noctalia.json.decode(line)
    if not state then return end
    barWidget.setVisible(state.class ~= "unavailable")
    if state.class == "active" then
        pulse = not pulse
        barWidget.setGlyphColor("#70adff")
        barWidget.setText("LISTENING")
        barWidget.setColor(if pulse then "#70adff" else "#bedaff")
    else
        barWidget.setText("")
        barWidget.setGlyphColor("on_surface")
    end
end)

function onClick()
    noctalia.runAsync("~/.config/hypr/scripts/dictation.sh toggle")
end
