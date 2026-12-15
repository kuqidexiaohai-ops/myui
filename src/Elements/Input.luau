--!nocheck
--[[
    Input · 文本输入
    可选：Numeric（只允许数字和 . -）、MaxLength、Finished（只在回车/失焦时触发回调）
]]

local Creator = require("../Core/Creator")
local Safe = require("../Core/Safe")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

return function(card, config)
	local state = card.Library.State
	local key = config.Name or state:NextKey()

	local box = Creator.New("TextBox", {
		Name = "Input",
		Size = UDim2.new(0.48, 0, 0, 22),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ClearTextOnFocus = false,
		PlaceholderText = config.Placeholder or "…",
		PlaceholderColor3 = Theme.TextMuted,
		Text = "",
		LayoutOrder = 1,
		Parent = card.Slot,
	}, {
		Creator.New("UIPadding", {
			PaddingLeft = UDim.new(0, 6),
			PaddingRight = UDim.new(0, 6),
		}),
	})
	Creator.Stroke(box, Theme.Border, Theme.BorderTransparency)

	-- 右键菜单：复制 / 粘贴 / 清空
	if card.Window and card.Window.ContextMenu then
		card.Window.ContextMenu:AttachToTextBox(box)
	end

	local input = { Type = "Input", Value = "" }

	card.Registry:Add(card.Window:OnTheme(function()
		box.BackgroundColor3 = Theme.AccentDim
		box.BackgroundTransparency = Theme.AccentDimTransparency
		box.TextColor3 = Theme.Text
		box.PlaceholderColor3 = Theme.TextMuted
	end))

	local function sanitize(value)
		local text = tostring(value or "")
		if config.Numeric then
			text = string.gsub(text, "[^%d%.%-]", "")
		end
		if tonumber(config.MaxLength) then
			text = string.sub(text, 1, config.MaxLength)
		end
		return text
	end

	state:Define(key, {
		Default = tostring(config.Default or ""),
		Save = config.Name ~= nil,
		Normalize = sanitize,
		Setter = function(value)
			input.Value = value
			if box.Text ~= value then
				box.Text = value
			end
		end,
		Action = function(value)
			if type(config.Callback) == "function" then
				Safe.Call(config.Callback, value)
			end
		end,
	})

	-- 输入中：Finished 时只静默暂存，否则实时触发
	card.Registry:Connect(box:GetPropertyChangedSignal("Text"), function()
		if config.Finished then
			state:Set(key, box.Text, true)
		else
			state:Set(key, box.Text)
		end
	end)

	-- 回车 / 失焦：Finished 在这里才真正触发回调
	card.Registry:Connect(box.FocusLost, function()
		if config.Finished then
			state:Set(key, box.Text)
		end
	end)

	function input:SetValue(value)
		state:Set(key, value, true)
	end

	function input:GetValue()
		return state:Get(key)
	end

	function input:OnChanged(callback)
		return state:On(key, callback)
	end

	function input:GetKey()
		return key
	end

	function input:Destroy()
		card.Frame:Destroy()
	end

	return input
end
