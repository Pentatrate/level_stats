if not utilitools then imgui.Text("Utilitools is disabled") return end
local configHelpers = utilitools.configHelpers
if configHelpers.setMod(mod) then return end

configHelpers.input("tooltips")
configHelpers.presets.menuButtons()
configHelpers.presets.updateOptions()
imgui.Separator()
configHelpers.input("levelStats")
imgui.Separator()
configHelpers.input("gameFeedback")
configHelpers.condTreeNode("Game Feedback", "gameFeedback", true, true, function()
	configHelpers.input("gameFeedbackMisses")
	configHelpers.input("gameFeedbackBarelies")
	configHelpers.input("gameFeedbackPerfects")
end)
imgui.Separator()
configHelpers.input("tapFeedback")
configHelpers.condTreeNode("Tap Feedback", "tapFeedback", true, true, function()
	configHelpers.input("tapFeedbackEarlies")
	configHelpers.input("tapFeedbackLates")
end)
