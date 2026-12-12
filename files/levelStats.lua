local levelStats = {
	bookmarks = {},
	bookmarksSorted = true,

	level = {},
	nextNote = nil,
	nextNoteExtra = nil,
	tempNoteStorage = nil,
	minAcc = nil,
	minTime = nil,
	maxTime = nil,
	tapOffset = 0,
	tapWindow = 0,
	tapSpam = 0,
	tapTotal = 0,
	tapAmount = 0,
	tapMedian = nil,
	pauses = {},

	frames = {},
	minMs = nil,
	maxMs = nil,
	medianMs = nil,
	medianFps = nil,
	totalMs = 0,
	totalFps = 0,

	canv = nil,
	canv2 = nil,
	canvSize = nil,

	canvDist = nil,
	canvDistSize = nil,

	selected = "acc",
	zoomY = true,
	rangeBeatMin = nil,
	rangeBeatMax = nil,
	rangeBeat = 100, -- gets automatically determined by maxCanvPixels
	moveX = nil,
	maxCanvPixels = love.graphics.getSystemLimits().texturesize, -- common issue in charts that some gpus or smth only allow images with up to 10k pixels in one dimension
	plusMinus = 120,
	showDemo = false,
	distSteps = 20,
	paused = false,
	particles = {},
	canvGameplay = {
	},
	canvGameplayTypes = {
		miss = true, barely = true, perfect = true, early = true, late = true
	},
	font = "main",
	particleLife = 1,
	particleSink = 20
}

if beattools and beattools.test and beattools.test.levelStats then
	modlog(mod, "levelStats: loading from cache")
	for k, v in pairs(beattools.test.levelStats) do levelStats[k] = helpers.copy(v) end
end

function levelStats.init()
	if levelStats.paused then return end
	levelStats.bookmarks = {}
	levelStats.bookmarksSorted = true

	levelStats.level = {}
	levelStats.nextNote = nil
	levelStats.nextNoteExtra = nil
	levelStats.tempNoteStorage = nil
	levelStats.minAcc = nil
	levelStats.minTime = nil
	levelStats.maxTime = nil
	levelStats.tapOffset = 0
	levelStats.tapWindow = 0
	levelStats.tapSpam = 0
	levelStats.tapTotal = 0
	levelStats.tapAmount = 0
	levelStats.tapMedian = nil
	levelStats.pauses = {}

	levelStats.frames = {}
	levelStats.minMs = nil
	levelStats.maxMs = nil
	levelStats.medianMs = nil
	levelStats.medianFps = nil
	levelStats.totalMs = 0
	levelStats.totalFps = 0

	levelStats.canv = nil
	levelStats.canv2 = nil
	levelStats.canvSize = nil

	levelStats.canvDist = nil
	levelStats.canvDistSize = nil
	levelStats.particles = {}
end

function levelStats.pausing() levelStats.paused = true table.insert(levelStats.pauses, cs.pauseBeat) levelStats.particles = {} end
function levelStats.unpausing() levelStats.paused = false end

function levelStats.loopEvent(event)
	if levelStats.paused then return end
	if event.type == "bookmark" then
		table.insert(levelStats.bookmarks, { time = event.time, order = event.order, name = event.name, desc = event.description, r = event.r, g = event.g, b = event.b, index = #levelStats.bookmarks + 1 })
		levelStats.bookmarksSorted = nil
	end
end

function levelStats.setNextNote(event)
	if cs.pauseBeat and cs.pauseBeat > cs.cBeat then return end
	levelStats.nextNote = { type = event.name, time = event.hb, x = event.x, y = event.y, obj = event }
end
function levelStats.setNextTap(tap)
	if cs.pauseBeat and cs.pauseBeat > cs.cBeat then return end
	tap = tap or {}
	levelStats.tapOffset = savedata.options.game.inputOffset
	levelStats.tapWindow = tap.timingWindow
	levelStats.tapSpam = tap.antiSpamWindow
	levelStats.nextNote = {
		type = "tap",
		time = tap.beat,
		beatsPerMs = cs.gm:msToBeat(1),
		window = tap.timingWindow, spam = tap.antiSpamWindow,
		offset = cs.gm:beatToMs(cs.cBeat - tap.beat - cs.gm:msToBeat(savedata.options.game.inputOffset))
	}
end
function levelStats.addNote(time, miss, mine, hits, barely, addMineToTotal)
	if cs.pauseBeat and cs.pauseBeat > cs.cBeat then return end
	if mine and not miss and not addMineToTotal then return end

	local prev = levelStats.level[#levelStats.level]
	if mine and prev and cs.currentMaxHits == prev.currentMaxHits and cs.misses == prev.misses and cs.barelies == prev.barelies then return end

	local acc = ((cs.currentMaxHits - cs.misses - (cs.barelies / 4)) / cs.currentMaxHits)

	levelStats.minAcc = levelStats.minAcc and levelStats.minAcc < acc and levelStats.minAcc or acc
	levelStats.minTime = levelStats.minTime and levelStats.minTime < math.min(cs.cBeat, time) and levelStats.minTime or math.min(cs.cBeat, time)
	levelStats.maxTime = levelStats.maxTime and levelStats.maxTime > math.max(cs.cBeat, time) and levelStats.maxTime or math.max(cs.cBeat, time)

	if not levelStats.nextNote then
		modwarn(mod, "nextNote is nil", levelStats.nextNote)
	end
	if levelStats.nextNote.type == "tap" then
		if levelStats.nextNoteExtra and levelStats.nextNoteExtra.reason == "late" and levelStats.nextNote.offset <= levelStats.nextNote.window / 2 then
			levelStats.nextNoteExtra = levelStats.nextNoteExtra or {}
			levelStats.nextNoteExtra.reason = "missed"
		end
		if not miss or (levelStats.nextNoteExtra and levelStats.nextNoteExtra.reason == "early") then
			levelStats.tapTotal = levelStats.tapTotal + levelStats.nextNote.offset
			levelStats.tapAmount = levelStats.tapAmount + 1
		end
	end

	table.insert(levelStats.level, {
		time = cs.cBeat,
		beat = time,
		miss = miss,
		mine = mine,
		hits = hits,
		barely = barely,
		acc = acc,
		note = levelStats.nextNote,
		noteExtra = levelStats.nextNoteExtra,
		currentMaxHits = cs.currentMaxHits,
		misses = cs.misses,
		barelies = cs.barelies
	})

	local function addParticle(text)
		local x, y = levelStats.nextNote.x or cs.p.x or project.res.cx, levelStats.nextNote.y or cs.p.y or project.res.cy
		table.insert(levelStats.particles, { text = text, time = love.timer.getTime(), x = x, y = y, rand = math.random() })
	end
	if levelStats.nextNote.type == "tap" then
		if mod.config.tapFeedback and levelStats.nextNoteExtra and levelStats.nextNoteExtra.reason ~= "missed" then
			if levelStats.nextNoteExtra.reason == "early" and mod.config.tapFeedbackEarlies then addParticle(levelStats.nextNoteExtra.reason) end
			if levelStats.nextNoteExtra.reason == "late" and mod.config.tapFeedbackLates then addParticle(levelStats.nextNoteExtra.reason) end
		end
	elseif mod.config.gameFeedback then
		if barely and mod.config.gameFeedbackBarelies then addParticle("barely") end
		if miss and mod.config.gameFeedbackMisses then addParticle("miss") end
		if not miss and not barely and (not mine or addMineToTotal) and mod.config.gameFeedbackPerfects then addParticle("perfect") end
	end

	levelStats.nextNote = nil
	levelStats.nextNoteExtra = nil
	levelStats.tempNoteStorage = nil

	levelStats.temp1, levelStats.temp2 = utilitools.timing.getActiveTiming()
end
function levelStats.addFrame(ms)
	if cs.pauseBeat and cs.pauseBeat > cs.cBeat then return end
	levelStats.minMs = levelStats.minMs and levelStats.minMs < ms and levelStats.minMs or ms
	levelStats.maxMs = levelStats.maxMs and levelStats.maxMs > ms and levelStats.maxMs or ms
	levelStats.totalMs = levelStats.totalMs + ms
	levelStats.totalFps = levelStats.totalFps + 60 / ms
	levelStats.medianMs = nil
	levelStats.medianFps = nil
	table.insert(levelStats.frames, {
		time = cs.cBeat,
		ms = ms
	})
end

function levelStats.imgui()
	utilitools.try(mod, levelStats.imgui2)
end
function levelStats.imgui2()
	if not mod.config.levelStats then return end
	if savedata.options.game.lockMouseToWindow then love.mouse.setGrabbed(false) end
	if savedata.options.game.cursorMode ~= "default" and savedata.options.game.customCursorInMenu then
		love.mouse.setVisible(imgui.love.GetWantCaptureMouse())
	end

	do -- level stats
		local prevSelected = levelStats.selected
		local prevZoom = levelStats.zoomY
		local prevPlusMinus = levelStats.plusMinus
		local prevDistSteps = levelStats.distSteps
		local hoverX, hoverBeat = nil, nil

		helpers.SetNextWindowPos(0, 0, "ImGuiCond_FirstUseEver")
		helpers.SetNextWindowSize(500, 500, "ImGuiCond_FirstUseEver")
		imgui.Begin("Level Stats")

		if imgui.Button("Cache") then
			beattools = beattools or {}
			beattools.test = beattools.test or {}
			beattools.test.levelStats = {
				bookmarks = levelStats.bookmarks,

				level = levelStats.level,
				minAcc = levelStats.minAcc,
				minTime = levelStats.minTime,
				maxTime = levelStats.maxTime,
				tapOffset = levelStats.tapOffset,
				tapWindow = levelStats.tapWindow,
				tapSpam = levelStats.tapSpam,
				tapTotal = levelStats.tapTotal,
				tapAmount = levelStats.tapAmount,
				tapMedian = levelStats.tapMedian,
				pauses = levelStats.pauses,

				frames = levelStats.frames,
				minMs = levelStats.minMs,
				maxMs = levelStats.maxMs,
				totalMs = levelStats.totalMs,
				totalFps = levelStats.totalFps,

				zoom = levelStats.zoomY,

				temp1 = levelStats.temp1,
				temp2 = levelStats.temp2
			}
		end
		if imgui.BeginTabBar("levelStats") then
			local names = { "Accuracy", "Tap Offset", "Tap Distribution", "MSPT", "FPS", "Settings" }
			for i, selected in ipairs({ "acc", "taps", "distribution", "frames", "fps", "settings" }) do
				if imgui.BeginTabItem(names[i] .. "##levelStats") then
					levelStats.selected = selected
					imgui.EndTabItem(names[i] .. "##levelStats")
				end
			end
			imgui.EndTabBar()
		end

		local hasGraph = { acc = true, frames = true, taps = true, fps = true }
		do -- imgui stuff
			if hasGraph[levelStats.selected] then imgui.Text("LMB to zoom, RMB + drag to move while zoomed") end
			local t
			local imguiStuff = {
				acc = function()
					t = utilitools.imguiHelpers.inputBool("Y Zoom", levelStats.zoomY, true, "Adjusts the y Axis of the graph to fit the data")
					if imgui.IsItemDeactivatedAfterEdit() then levelStats.zoomY = t end
				end,
				frames = function()
					t = utilitools.imguiHelpers.inputInt("Smooth", levelStats.plusMinus, 120, "Smoothens the curve by taking the average of the data around it")
					if imgui.IsItemDeactivatedAfterEdit() then levelStats.plusMinus = t end
				end,
				distribution = function()
					t = utilitools.imguiHelpers.inputInt("Steps", levelStats.distSteps, 20, "Technical thing")
					if imgui.IsItemDeactivatedAfterEdit() then
						levelStats.distSteps = t
						while levelStats.distSteps < 500 do
							local k = levelStats.tapWindow / (2 * levelStats.distSteps - 1)
							if (levelStats.tapSpam / k) % 1 == 0 then break end
							levelStats.distSteps = levelStats.distSteps + 1
						end
					end
				end,
				taps = function()
					imgui.Text("white = hit tap, red = missed note and tap, green = too early, blue = too late")
					t = utilitools.imguiHelpers.inputInt("Smooth", levelStats.plusMinus, 120, "Smoothens the curve by taking the average of the data around it")
					if imgui.IsItemDeactivatedAfterEdit() then levelStats.plusMinus = t end
				end,
				fps = function()
					t = utilitools.imguiHelpers.inputBool("Y Zoom", levelStats.zoomY, true, "Adjusts the y Axis of the graph to fit the data")
					if imgui.IsItemDeactivatedAfterEdit() then levelStats.zoomY = t end
					t = utilitools.imguiHelpers.inputInt("Smooth", levelStats.plusMinus, 120, "Smoothens the curve by taking the average of the data around it")
					if imgui.IsItemDeactivatedAfterEdit() then levelStats.plusMinus = t end
				end,
				settings = function() end
			}
			if imguiStuff[levelStats.selected] then imguiStuff[levelStats.selected]() end
		end

		local size = imgui.GetContentRegionAvail()

		local function realX() return 0, size.x, size.x end
		local function realY() return size.y, 0, -size.y end
		local function pct() return 0, 1, 1 end
		local function conv(v, inScale, toScale, fromMin, toMin) return (v - (fromMin or inScale[1])) / inScale[3] * toScale[3] + (toMin or toScale[1]) end
		local function isIn(v, min, max, range) return math.abs(v - (min + max) / 2) <= math.abs(range) / 2 end

		local function setColor(idx) local vec4 = imgui.GetStyleColorVec4(idx) love.graphics.setColor(vec4.x, vec4.y, vec4.z, vec4.w) end
		local function dataColor() love.graphics.setColor(1, 1, 1, 1) end

		local function round(v) return math.floor(v) + 0.5 end

		local function tryInsert(t, x, y)
			-- x, y = round(x), round(y)
			if #t > 1 and math.sqrt(math.pow(t[#t - 1] - x, 2) + math.pow(t[#t] - y, 2)) < math.sqrt(2) then return end
			table.insert(t, x)
			table.insert(t, y)
		end


		local function drawXLine(x)
			local yMin, yMax = realY()
			x, yMin, yMax = round(x), round(yMin), round(yMax)
			love.graphics.line(x, yMin, x, yMax)
		end
		local function drawYLine(y, xMin, xMax) -- xMin and xMax required for zoomed view
			y, xMin, xMax = round(y), round(xMin), round(xMax)
			love.graphics.line(xMin, y, xMax, y)
		end
		local function drawXLabel(label, x, y, up, right)
			love.graphics.printf(label, round(x + (right and 3 + 12 or 0)), round(({ realY() })[up and 2 or 1] + (up and 1 or -2 - 256) + y), 256, up and "left" or "right", math.pi / 2)
		end
		local function drawYLabel(label, x, y, left, up)
			love.graphics.printf(label, round(({ realX() })[left and 1 or 2] + (left and 1 or -2 - 256) + x), round(y + (up and -3 - 12 or 0)), 256, left and "left" or "right")
		end
		if hasGraph[levelStats.selected] then
			local function bigX() -- here
				local mins = {
					acc = levelStats.minTime,
					frames = (levelStats.frames[1] or {}).time,
					taps = levelStats.minTime,
					fps = (levelStats.frames[1] or {}).time
				}
				local maxes = {
					acc = levelStats.maxTime,
					frames = (levelStats.frames[#levelStats.frames] or {}).time,
					taps = levelStats.maxTime,
					fps = (levelStats.frames[#levelStats.frames] or {}).time
				}
				local min = mins[levelStats.selected] or 0
				local max = maxes[levelStats.selected] or 1
				return min, max, max - min
			end
			local function smallX()
				if not levelStats.rangeBeatMin or not levelStats.rangeBeatMax then return bigX() end
				local min, max = levelStats.rangeBeatMin, levelStats.rangeBeatMax
				return min, max, max - min
			end
			local function smallY() -- here
				local mins = {
					acc = levelStats.zoomY and levelStats.minAcc or 0,
					frames = 0,
					taps = -levelStats.tapWindow / 2 - levelStats.tapSpam,
					fps = levelStats.zoomY and 60 / (levelStats.maxMs or 1) or 0
				}
				local min = mins[levelStats.selected] or 0
				local maxes = {
					acc = 1,
					frames = levelStats.maxMs or 1,
					taps = levelStats.tapWindow / 2 + levelStats.tapSpam,
					fps = 60 / (levelStats.minMs or 1)
				}
				local max = maxes[levelStats.selected] or 1
				return min, max, max - min
			end
			levelStats.rangeBeat = math.ceil(({ realX() })[3] * ({ bigX() })[3] / levelStats.maxCanvPixels)

			local function convXBig(v) return conv(v, { smallX() }, { realX() }, bigX(), nil) end
			local function convXSmall(v) return conv(v, { smallX() }, { realX() }) end
			local function convYSmall(v) return conv(v, { smallY() }, { realY() }) end


			do -- hover
				local topLeft = imgui.GetCursorScreenPos()
				local mouse = imgui.GetMousePos()
				local x, y = mouse.x - topLeft.x, mouse.y - topLeft.y
				if isIn(x, realX()) and isIn(y, realY()) then
					hoverX = x
					hoverBeat = helpers.clamp(conv(x, { realX() }, { smallX() }), bigX() + levelStats.rangeBeat / 2, ({ bigX() })[2] - levelStats.rangeBeat / 2)
				else hoverX, hoverBeat = nil, nil end
			end

			local function drawBookmarks()
				if not levelStats.bookmarksSorted and #levelStats.bookmarks > 0 then
					table.sort(levelStats.bookmarks, function(a, b)
						if a.time ~= b.time then return a.time < b.time end
						if a.order ~= b.order then return a.order < b.order end
						return a.index < b.index
					end)
					levelStats.bookmarksSorted = true
				end
				for _, data in ipairs(levelStats.bookmarks) do drawXLine(convXBig(data.time)) end
				love.graphics.setColor(1, 0, 0, 0.5)
				for _, beat in ipairs(levelStats.pauses) do drawXLine(convXBig(beat)) end
				setColor(imgui.ImGuiCol_PlotLines)
			end
			local function drawBookmarkLabels(x, y)
				for _, data in ipairs(levelStats.bookmarks) do drawXLabel(data.name, convXSmall(data.time) + x, y, true, true) end
				for _, time in ipairs(levelStats.pauses) do drawXLabel("Paused", convXSmall(time) + x, y, false, true) end
			end
			local ranks = {
				{ rank = "?+",  acc = 1    },
				{ rank = "S+", acc = 0.98 },
				{ rank = "S",  acc = 0.95 },
				{ rank = "A+", acc = 0.93 },
				{ rank = "A",  acc = 0.9  },
				{ rank = "B+", acc = 0.87 },
				{ rank = "B",  acc = 0.83 },
				{ rank = "B-", acc = 0.8  },
				{ rank = "C+", acc = 0.77 },
				{ rank = "C",  acc = 0.73 },
				{ rank = "C-", acc = 0.7  },
				{ rank = "D+", acc = 0.64 },
				{ rank = "D",  acc = 0.56 },
				{ rank = "D-", acc = 0.5  },
				{ rank = "F",  acc = 0    }
			}

			local drawXScala = {
				acc = drawBookmarks,
				frames = drawBookmarks,
				taps = drawBookmarks,
				fps = drawBookmarks
			}
			local drawYScala = {
				acc = function()
					local minX, maxX = bigX()
					minX, maxX = convXBig(minX), convXBig(maxX)
					for _, data in ipairs(ranks) do drawYLine(convYSmall(data.acc), minX, maxX) end
				end,
				frames = function()
					if not levelStats.medianMs and #levelStats.frames > 0 then
						local temp = helpers.copy(levelStats.frames)
						table.sort(temp, function(a, b) return a.ms < b.ms end)
						if #temp % 2 == 1 then
							levelStats.medianMs = temp[(#temp - 1) / 2 + 1].ms
						else
							levelStats.medianMs = (temp[(#temp) / 2].ms + temp[(#temp) / 2 + 1].ms) / 2
						end
					end
					local avg = levelStats.totalMs / #levelStats.frames

					local minX, maxX = bigX() minX, maxX = convXBig(minX), convXBig(maxX)
					local function line(y) drawYLine(convYSmall(y), minX, maxX) end
					line(levelStats.minMs or 1)
					line(levelStats.maxMs or 1)
					line(avg)
					line(levelStats.medianMs)
				end,
				taps = function()
					if not levelStats.tapOffset then return end
					local borders = {
						{ label = "too late", ms = levelStats.tapWindow / 2  },
						{ label = "late",     ms = 0                         },
						{ label = "early",    ms = -levelStats.tapWindow / 2 }
					}
					local minX, maxX = bigX()
					minX, maxX = convXBig(minX), convXBig(maxX)
					for _, data in ipairs(borders) do drawYLine(convYSmall(data.ms), minX, maxX) end
				end,
				fps = function()
					if not levelStats.medianFps and #levelStats.frames > 0 then
						local temp = helpers.copy(levelStats.frames)
						table.sort(temp, function(a, b) return a.ms < b.ms end)
						if #temp % 2 == 1 then
							levelStats.medianFps = 60 / temp[(#temp - 1) / 2 + 1].ms
						else
							levelStats.medianFps = (60 / temp[(#temp) / 2].ms + 60 / temp[(#temp) / 2 + 1].ms) / 2
						end
					end
					local avg = levelStats.totalFps / #levelStats.frames

					local minX, maxX = bigX() minX, maxX = convXBig(minX), convXBig(maxX)
					local function line(y) drawYLine(convYSmall(y), minX, maxX) end
					line(60 / (levelStats.maxMs or 1))
					line(60 / (levelStats.minMs or 1))
					line(avg)
					line(levelStats.medianFps)
				end
			}
			local drawData = {
				acc = function()
					if #levelStats.level <= 0 then return end
					local points = { round(realX()), round(({ realY() })[2]) }
					local prevTime

					for _, data in ipairs(levelStats.level) do
						local time = data.time
						tryInsert(points, convXBig(time), convYSmall(data.acc))
						if prevTime and time < prevTime then modlog(mod, "went back in time") end
						prevTime = time
					end
					local style = love.graphics.getLineJoin()
					love.graphics.setLineJoin("bevel")
					love.graphics.line(points)
					love.graphics.setLineJoin(style)
				end,
				frames = function()
					if #levelStats.frames <= 1 then return end
					local points = {}
					local points2 = {}

					for i, data in ipairs(levelStats.frames) do
						tryInsert(points, convXBig(data.time), convYSmall(data.ms))
						local ms = 0
						for ii = math.max(1, i - levelStats.plusMinus), math.min(#levelStats.frames, i + levelStats.plusMinus) do
							ms = ms + levelStats.frames[ii].ms
						end
						tryInsert(points2, convXBig(data.time), convYSmall(ms / (1 + math.min(#levelStats.frames, i + levelStats.plusMinus) - math.max(1, i - levelStats.plusMinus))))
					end
					local style = love.graphics.getLineJoin()
					love.graphics.setLineJoin("bevel")
					love.graphics.line(points)
					love.graphics.setColor(1, 0, 0, 1)
					love.graphics.line(points2)
					dataColor()
					love.graphics.setLineJoin(style)
				end,
				taps = function()
					if not levelStats.tapOffset then return end
					if #levelStats.level <= 0 then return end
					local points = {}

					local crossSize = 4.5
					for i, data in ipairs(levelStats.level) do
						if data.note.type == "tap" and data.note.time then
							local t = data.note
							local time = data.time
							local x, y = round(convXBig(time)), round(convYSmall(t.offset))

							local beatOffset, window, spam = (t.offset + t.window / 2) * t.beatsPerMs, t.window * t.beatsPerMs, t.spam * t.beatsPerMs
							love.graphics.setColor(0, 0, 0, 1)
							love.graphics.line(convXBig(time - beatOffset), y, convXBig(time - beatOffset + window), y)
							love.graphics.setColor(0, 1, 0, 1)
							love.graphics.line(convXBig(time - beatOffset - spam), y, convXBig(time - beatOffset), y)
							if not data.miss then
								dataColor()
							elseif data.noteExtra.reason == "missed" then
								love.graphics.setColor(1, 0, 0, 1)
							elseif data.noteExtra.reason == "early" then
								love.graphics.setColor(0, 1, 0, 1)
							elseif data.noteExtra.reason == "late" then
								love.graphics.setColor(0, 0, 1, 1)
							else
								love.graphics.setColor(0, 0, 0, 1)
							end
							love.graphics.line(x - crossSize, y - crossSize, x + crossSize, y + crossSize)
							love.graphics.line(x + crossSize, y - crossSize, x - crossSize, y + crossSize)
							if data.miss then dataColor() end

							local offset = 0
							for ii = math.max(1, i - levelStats.plusMinus), math.min(#levelStats.level, i + levelStats.plusMinus) do
								local data2 = levelStats.level[ii]
								local t2 = data2.note
								if t2.type == "tap" and t2.time and (not data2.miss or (data2.noteExtra and data2.noteExtra.reason == "early")) then
									offset = offset + t2.offset
								end
							end
							tryInsert(points, convXBig(data.time), convYSmall(offset / (1 + math.min(#levelStats.level, i + levelStats.plusMinus) - math.max(1, i - levelStats.plusMinus))))

							if t.window ~= levelStats.tapWindow then modlog(mod, "window mismatch", t.window, levelStats.tapWindow) end
							if t.spam ~= levelStats.tapSpam then modlog(mod, "spam mismatch", t.spam, levelStats.tapSpam) end
						end
					end
					if #points >= 2 then
						local style = love.graphics.getLineJoin()
						love.graphics.setLineJoin("bevel")
						love.graphics.setColor(1, 0, 0, 1)
						love.graphics.line(points)
						dataColor()
						love.graphics.setLineJoin(style)
					end
				end,
				fps = function()
					if #levelStats.frames <= 1 then return end
					local points = {}
					local points2 = {}

					for i, data in ipairs(levelStats.frames) do
						tryInsert(points, convXBig(data.time), convYSmall(60 / data.ms))
						local fps = 0
						for ii = math.max(1, i - levelStats.plusMinus), math.min(#levelStats.frames, i + levelStats.plusMinus) do
							fps = fps + 60 / levelStats.frames[ii].ms
						end
						tryInsert(points2, convXBig(data.time), convYSmall(fps / (1 + math.min(#levelStats.frames, i + levelStats.plusMinus) - math.max(1, i - levelStats.plusMinus))))
					end
					local style = love.graphics.getLineJoin()
					love.graphics.setLineJoin("bevel")
					love.graphics.line(points)
					love.graphics.setColor(1, 0, 0, 1)
					love.graphics.line(points2)
					dataColor()
					love.graphics.setLineJoin(style)
				end
			}
			local drawXLabels = {
				acc = drawBookmarkLabels,
				frames = drawBookmarkLabels,
				taps = drawBookmarkLabels,
				fps = drawBookmarkLabels
			}
			local drawYLabels = {
				acc = function(x, y)
					for i, data in ipairs(ranks) do
						drawYLabel(data.rank, x, convYSmall(data.acc) + y, true, true)
						local next = ranks[i + 1]
						if not next or convYSmall(next.acc) - convYSmall(data.acc) > 32 then
							drawYLabel(next and next.rank or "?-", x, convYSmall(data.acc) + y, true, false)
						end
					end
				end,
				frames = function(x, y)
					local avg = levelStats.totalMs / #levelStats.frames
					local function line(y2, label, left, up)
						label = label .. ": " .. helpers.round(y2 / 60 * 10000) / 10 .. " (" .. helpers.round(60 / y2) .. " fps)"
						drawYLabel(label, x, convYSmall(y2) + y, left, up)
					end
					line(levelStats.minMs or 1, "Min", true, true)
					line(levelStats.maxMs or 1, "Max", true, false)
					line(avg, "Average", true, avg > levelStats.medianMs)
					line(levelStats.medianMs, "Median", false, levelStats.medianMs > avg)
				end,
				taps = function(x, y)
					if not levelStats.tapOffset then return end
					local borders = {
						{ label = "too late", ms = levelStats.tapWindow / 2  },
						{ label = "late",     ms = 0             },
						{ label = "early",    ms = -levelStats.tapWindow / 2 }
					}
					for i, data in ipairs(borders) do
						drawYLabel(data.label, x, convYSmall(data.ms) + y, true, true)
						local next = borders[i + 1]
						if not next or convYSmall(next.ms) - convYSmall(data.ms) > 32 then
							drawYLabel(next and next.label or "too early", x, convYSmall(data.ms) + y, true, false)
						end
					end
				end,
				fps = function(x, y)
					local avg = levelStats.totalFps / #levelStats.frames
					local function line(y2, label, left, up)
						label = label .. ": " .. helpers.round(y2) .. " (" .. helpers.round(10000 / y2) / 10 .. " mspt)"
						drawYLabel(label, x, convYSmall(y2) + y, left, up)
					end
					line(60 / (levelStats.maxMs or 1), "Min", true, true)
					line(60 / (levelStats.minMs or 1), "Max", true, false)
					line(avg, "Average", true, avg > levelStats.medianFps)
					line(levelStats.medianFps, "Median", false, levelStats.medianFps > avg)
				end
			}

			---@diagnostic disable-next-line: undefined-field
			local resize = not levelStats.canv or (levelStats.canvSize and (levelStats.canvSize.x ~= size.x or levelStats.canvSize.y ~= size.y))
			local redraw = resize or prevSelected ~= levelStats.selected or prevZoom ~= levelStats.zoomY or prevPlusMinus ~= levelStats.plusMinus

			if not hoverBeat then
				if levelStats.rangeBeatMin then
					redraw = true
					levelStats.rangeBeatMin = nil
					levelStats.rangeBeatMax = nil
					levelStats.moveX = nil
				end
			elseif imgui.IsMouseClicked(imgui.ImGuiMouseButton_Left) then
				if not levelStats.rangeBeatMin then redraw = true end
				levelStats.rangeBeatMin = hoverBeat - levelStats.rangeBeat / 2
				levelStats.rangeBeatMax = hoverBeat + levelStats.rangeBeat / 2
			elseif levelStats.rangeBeatMin then
				if imgui.IsMouseClicked(imgui.ImGuiMouseButton_Right) then
					levelStats.moveX = hoverX
				elseif levelStats.moveX then
					local newBeat, min, max = levelStats.rangeBeatMin + conv(levelStats.moveX - hoverX, { realX() }, { smallX() }, realX(), realX()), bigX()
					max  = max - levelStats.rangeBeat
					if newBeat < min then
						newBeat = min
						levelStats.moveX = levelStats.moveX + conv(levelStats.rangeBeatMin - newBeat, { smallX() }, { realX() }, realX(), realX())
					elseif max < newBeat then
						newBeat = max
						levelStats.moveX = levelStats.moveX + conv(levelStats.rangeBeatMin - newBeat, { smallX() }, { realX() }, realX(), realX())
					else
						levelStats.moveX = hoverX
					end
					levelStats.rangeBeatMin = newBeat
					levelStats.rangeBeatMax = newBeat + levelStats.rangeBeat
					if imgui.IsMouseReleased(imgui.ImGuiMouseButton_Right) then
						levelStats.moveX = nil
					end
				end
			end

			if resize then
				levelStats.canv2 = love.graphics.newCanvas(size.x, size.y)
				levelStats.canvSize = size
			end
			local canv = love.graphics.getCanvas()
			if redraw then
				levelStats.canv = love.graphics.newCanvas(conv(({ realX() })[3], { smallX() }, { bigX() }, realX(), realX()), size.y)
				love.graphics.setCanvas(levelStats.canv)
				love.graphics.clear()
				love.graphics.setLineWidth(1)

				setColor(imgui.ImGuiCol_PlotLines)
				if drawXScala[levelStats.selected] then drawXScala[levelStats.selected]() end
				if drawYScala[levelStats.selected] then drawYScala[levelStats.selected]() end

				dataColor()
				if drawData[levelStats.selected] then drawData[levelStats.selected]() end
			end
			love.graphics.setCanvas({ levelStats.canv2, stencil = true })
			love.graphics.clear()

			love.graphics.setLineWidth(0)
			do -- stencil
				love.graphics.stencil(function()
					local minX, maxX, rangeX = realX()
					local minY, maxY, rangeY = realY()
					love.graphics.rectangle("fill", minX, maxY, rangeX, -rangeY, imgui.ImGuiStyleVar_FrameRounding, imgui.ImGuiStyleVar_FrameRounding)
				end, "replace", 1)
				love.graphics.setStencilTest("equal", 1)
			end

			do -- draw bg
				setColor(imgui.ImGuiCol_FrameBg)
				local minX, maxX, rangeX = realX()
				local minY, maxY, rangeY = realY()
				love.graphics.rectangle("fill", minX, minY, rangeX, rangeY)
			end

			if hoverBeat and not levelStats.moveX then -- draw hover
				love.graphics.setColor(1, 0.5, 0, 0.2)
				local minY, maxY, rangeY = realY()
				love.graphics.rectangle("fill", convXSmall(hoverBeat - levelStats.rangeBeat / 2), minY, conv(levelStats.rangeBeat, { smallX() }, { realX() }, realX(), nil), rangeY)
			end

			do -- draw data
				love.graphics.setColor(1, 1, 1, 1)
				love.graphics.draw(levelStats.canv, -convXBig(levelStats.rangeBeatMin or bigX()), 0)
			end

			love.graphics.setLineWidth(1)
			do -- draw labels
				local function drawLabels(x, y)
					x, y = x or 0, y or 0
					if drawXLabels[levelStats.selected] then drawXLabels[levelStats.selected](x, y) end
					if drawYLabels[levelStats.selected] then drawYLabels[levelStats.selected](x, y) end
				end
				love.graphics.setColor(0, 0, 0, 1)
				drawLabels( 1,  1)
				drawLabels( 1,  0)
				drawLabels( 1, -1)
				drawLabels( 0, -1)
				drawLabels(-1, -1)
				drawLabels(-1,  0)
				drawLabels(-1,  1)
				drawLabels( 0,  1)
				love.graphics.setColor(1, 1, 1, 1)
				drawLabels()
			end

			love.graphics.setColor(1, 1, 1, 1)
			love.graphics.setStencilTest()
			love.graphics.setCanvas(canv)

			---@diagnostic disable-next-line: undefined-field
			if levelStats.canv2 then imgui.Image(levelStats.canv2, imgui.ImVec2_Float(levelStats.canv2:getDimensions())); end
		elseif levelStats.selected == "distribution" then
			size.y = math.min(size.y, 200)
			---@diagnostic disable-next-line: undefined-field
			local resize = not levelStats.canvDist or (levelStats.canvDistSize and (levelStats.canvDistSize.x ~= size.x or levelStats.canvDistSize.y ~= size.y))
			local redraw = resize or prevDistSteps ~= levelStats.distSteps

			if resize then
				levelStats.canvDist = love.graphics.newCanvas(size.x, size.y)
				levelStats.canvDistSize = size
			end
			if redraw then
				if levelStats.tapOffset and #levelStats.level > 0 then
					local function smallX() -- here
						local min = -levelStats.tapWindow / 2 - levelStats.tapSpam
						local max = levelStats.tapWindow / 2 + levelStats.tapSpam
						return min, max, max - min
					end
					local function convXSmall(v) return conv(v, { smallX() }, { realX() }) end

					if not levelStats.tapMedian then
						local temp = {}
						for _, data in ipairs(levelStats.level) do
							if data.note.type == "tap" and data.note.offset and (not data.noteExtra or (data.noteExtra.reason ~= "missed" and data.noteExtra.reason ~= "late")) then
								table.insert(temp, data.note.offset)
							end
						end
						if #temp == 0 then
							levelStats.tapMedian = 0
						else
							table.sort(temp, function(a, b) return a < b end)
							if #temp % 2 == 1 then
								levelStats.tapMedian = temp[(#temp - 1) / 2 + 1]
							else
								levelStats.tapMedian = (temp[(#temp) / 2] + temp[(#temp) / 2 + 1]) / 2
							end
						end
					end
					local borders = {
						{ label = "too late", ms = levelStats.tapWindow / 2  },
						{ label = "late",     ms = 0             },
						{ label = "early",    ms = -levelStats.tapWindow / 2 },
					}
					--tapMedian
					local bordersMisc = {
						avg = { label = "Average (" .. helpers.round(levelStats.tapTotal / levelStats.tapAmount * 10) / 10 .. "ms)", ms = levelStats.tapTotal / levelStats.tapAmount },
						med = { label = "Median (" .. helpers.round(levelStats.tapMedian * 10) / 10 .. "ms)", ms = levelStats.tapMedian }
					}

					local canv = love.graphics.getCanvas()
					love.graphics.setCanvas({ levelStats.canvDist, stencil = true })
					love.graphics.clear()

					love.graphics.setLineWidth(0)
					do -- stencil
						love.graphics.stencil(function()
							local minX, maxX, rangeX = realX()
							local minY, maxY, rangeY = realY()
							love.graphics.rectangle("fill", minX, maxY, rangeX, -rangeY, imgui.ImGuiStyleVar_FrameRounding, imgui.ImGuiStyleVar_FrameRounding)
						end, "replace", 2)
						love.graphics.setStencilTest("equal", 2)
					end

					do -- draw bg
						setColor(imgui.ImGuiCol_FrameBg)
						local minX, maxX, rangeX = realX()
						local minY, maxY, rangeY = realY()
						love.graphics.rectangle("fill", minX, minY, rangeX, rangeY)
					end

					love.graphics.setLineWidth(1)
					do -- draw scala
						setColor(imgui.ImGuiCol_PlotLines)
						local function line(x) drawXLine(convXSmall(x)) end
						for _, data in ipairs(borders) do line(data.ms) end
						for _, data in pairs(bordersMisc) do line(data.ms) end
					end

					do  -- draw data
						dataColor()
						local k = levelStats.tapWindow / (2 * levelStats.distSteps - 1)
						local buckets = {}
						for i = 1, (2 * levelStats.tapSpam + levelStats.tapWindow) / k do
							local color, reason = { 0, 0, 1, 1 }, "late"
							if i * k <= levelStats.tapSpam then color, reason = { 0, 1, 0, 1 }, "early"
							---@diagnostic disable-next-line: cast-local-type
							elseif i * k <= levelStats.tapSpam + levelStats.tapWindow then color, reason = { 1, 1, 1, 1 }, nil end
							buckets[i] = { amt = 0, color = color, reason = reason }
						end

						local maxAmt = 0
						for _, data in ipairs(levelStats.level) do
							if data.note.type == "tap" and data.note.offset and (not data.noteExtra or data.noteExtra.reason ~= "missed") then
								local i = math.ceil((data.note.offset + levelStats.tapSpam + levelStats.tapWindow / 2) / k)
								local prevI = i
								if buckets[i] then
									buckets[i].amt = buckets[i].amt + 1
									maxAmt = math.max(maxAmt, buckets[i].amt)
									if buckets[i].reason ~= (data.noteExtra and data.noteExtra.reason or nil) then
										modlog(mod, "mismatched tap bucket", buckets[i].reason, data.noteExtra and data.noteExtra.reason or nil, i, prevI)
									end
								end
							end
						end
						local crossSize = 4.5
						for i, data in ipairs(buckets) do
							local x, y = convXSmall(i * k - levelStats.tapSpam - levelStats.tapWindow / 2 - k / 2), round(conv(0.5, { pct() }, { realY() }))
							love.graphics.setColor(unpack(data.color))
							if data.amt > 0 then
								love.graphics.setLineWidth(0)
								love.graphics.circle("fill", x, y, conv(data.amt / maxAmt * k / 1.5, { smallX() }, { realX() }, realX(), nil))
							else
								love.graphics.setLineWidth(1)
								x, y = round(x), round(y)
								love.graphics.line(x - crossSize, y - crossSize, x + crossSize, y + crossSize)
								love.graphics.line(x + crossSize, y - crossSize, x - crossSize, y + crossSize)
							end
						end
					end

					love.graphics.setLineWidth(1)
					do  -- draw labels
						local function drawLabels(x, y)
							x, y = x or 0, y or 0
							for i, data in ipairs(borders) do
								drawXLabel(data.label, convXSmall(data.ms) + x, y, true, true)
								local next = borders[i + 1]
								if not next or convXSmall(data.ms) - convXSmall(next.ms) > 32 then
									drawXLabel(next and next.label or "too early", convXSmall(data.ms) + x, y, true, false)
								end
							end
							local function draw(type, up, compare)
								local data, data2 = bordersMisc[type], bordersMisc[compare]
								if not data or not data2 then return end
								local right = data.ms > data2.ms
								drawXLabel(data.label, convXSmall(data.ms) + x, y, up, right)
							end
							draw("avg", false, "med")
							draw("med", false, "avg")
						end

						love.graphics.setColor(0, 0, 0, 1)
						drawLabels( 1,  1)
						drawLabels( 1,  0)
						drawLabels( 1, -1)
						drawLabels( 0, -1)
						drawLabels(-1, -1)
						drawLabels(-1,  0)
						drawLabels(-1,  1)
						drawLabels( 0,  1)
						love.graphics.setColor(1, 1, 1, 1)
						drawLabels()
					end

					love.graphics.setColor(1, 1, 1, 1)
					love.graphics.setStencilTest()
					love.graphics.setCanvas(canv)
				end
			end
			---@diagnostic disable-next-line: undefined-field
			if levelStats.canvDist then imgui.Image(levelStats.canvDist, imgui.ImVec2_Float(levelStats.canvDist:getDimensions())); end
		end

		imgui.End()
	end
end

function levelStats.drawParticles()
	local font = fonts[levelStats.font]
	local canv = love.graphics.getCanvas()
	local prevFont = love.graphics.getFont()
	local added
	for k, _ in pairs(levelStats.canvGameplayTypes) do
		if not levelStats.canvGameplay[k] then
			added = true
			local K = k:upper()
			levelStats.canvGameplay[k] = love.graphics.newCanvas(font:getWidth(K) + 2, font:getHeight(K) + 2)
			love.graphics.setCanvas(levelStats.canvGameplay[k])
			love.graphics.clear()

			love.graphics.setFont(font)

			love.graphics.setColor(0, 0, 0, 1)
			love.graphics.print(K, 0, 1, 0)
			love.graphics.print(K, 2, 1, 0)
			love.graphics.print(K, 1, 0, 0)
			love.graphics.print(K, 1, 2, 0)

			love.graphics.setColor(1, 1, 1, 1)
			love.graphics.print(K, 1, 1, 0)
		end
	end
	if added then
		love.graphics.setCanvas(canv)
		love.graphics.setFont(prevFont)
	end
	love.graphics.setColor(1, 1, 1, 1)

	local time = love.timer.getTime()
	while levelStats.particles[1] and time > levelStats.particles[1].time + levelStats.particleLife do table.remove(levelStats.particles, 1) end
	for _, p in ipairs(levelStats.particles) do
		local pCanv = levelStats.canvGameplay[p.text]
		if pCanv then
			local w, h = pCanv:getDimensions()
			local dur = (time - p.time) / levelStats.particleLife
			love.graphics.draw(pCanv, p.x, p.y + levelStats.particleSink * levelStats.particleLife * dur, math.pi / 8 * dur * (p.rand < 0.5 and 1 or -1), 1, 1, w / 2, h / 2)
		end
	end
end

return levelStats
