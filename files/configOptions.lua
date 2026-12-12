return {
	tooltips = {
		type = "combo",
		name = "Tooltips",
		tooltips = { short = "Tooltip length when hovering" },
		values = { "long", "short", "none" },
		valueTooltips = {
			{ long = "When hovering over menu options, display a detailed tooltip", short = "Display detailed tooltip" },
			{ short = "Shorten tooltip" }
		},
		default = "long"
	},

	levelStats = {
		type = "bool",
		name = "Level Stats",
		tooltips = { short = "Level Stats" },
		default = true,
		off = false
	},
	gameFeedback = {
		type = "bool",
		name = "Game Feedback",
		tooltips = { short = "Game Feedback" },
		default = false,
		off = false
	},
	gameFeedbackMisses = {
		type = "bool",
		name = "Game Miss Feedback",
		tooltips = { short = "Game Miss Feedback" },
		default = true,
	},
	gameFeedbackBarelies = {
		type = "bool",
		name = "Game Barely Feedback",
		tooltips = { short = "Game Barely Feedback" },
		default = true,
	},
	gameFeedbackPerfects = {
		type = "bool",
		name = "Game Perfect Feedback",
		tooltips = { short = "Game Perfect Feedback" },
		default = false,
	},
	tapFeedback = {
		type = "bool",
		name = "Tap Feedback",
		tooltips = { short = "Tap Feedback" },
		default = false,
		off = false
	},
	tapFeedbackEarlies = {
		type = "bool",
		name = "Tap Early Feedback",
		tooltips = { short = "Tap Early Feedback" },
		default = true,
	},
	tapFeedbackLates = {
		type = "bool",
		name = "Tap Late Feedback",
		tooltips = { short = "Tap Late Feedback" },
		default = true,
	}
}
