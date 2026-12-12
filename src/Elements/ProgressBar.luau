--!nocheck
--[[
    ProgressBar · 进度条（只读展示，不参与存档）

    Section:ProgressBar { Text = "下载中", Value = 0.4, Height = 22 }
      bar:SetProgress(0.8)   -- 0..1
      bar:SetText("解压中")

    想让它受存档管理就传 Name：值和存档绑定，再用 bar:SetValue 驱动。
]]

local Creator = require("../Core/Creator")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

return function(parent, config, registry, window)
	config = config or {}
	local state = window and window.Library and window.Library.State
	local key = config.Name or (state and state:NextKey())
	local useState = config.Name ~= nil and state ~= nil

	local height = tonumber(config.Height) or 22

	local root = Creator.New("Frame", {
		Name = "ProgressBar",
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = parent,
	})
	Creator.Corner(root, Tokens.Radius)
	local stroke = Creator.Stroke(root, Theme.Border, Theme.BorderTransparency)

	local fill = Creator.New("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Theme.Accent,
		BackgroundTransparency = Theme.AccentTransparency,
		BorderSizePixel = 0,
		Parent = root,
	})

	local label = Creator.New("TextLabel", {
		Name = "Text",
		Text = config.Text or "",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.Text,
		TextTransparency = 0,
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(8, 0),
		Size = UDim2.new(1, -70, 1, 0),
		Parent = root,
	})

	local valueLabel = Creator.New("TextLabel", {
		Name = "Value",
		Text = "0%",
		FontFace = Creator.Font(),
		TextSize = Tokens.FontSizeSmall,
		TextColor3 = Theme.Text,
		TextTransparency = 0.2,
		TextXAlignment = Enum.TextXAlignment.Right,
		BackgroundTransparency = 1,
		Position = UDim2.new(1, -64, 0, 0),
		Size = UDim2.fromOffset(56, height),
		Parent = root,
	})

	local element = { Type = "ProgressBar", Value = 0, Frame = root }

	local function render(value)
		local ratio = math.clamp(tonumber(value) or 0, 0, 1)
		element.Value = ratio
		fill.Size = UDim2.fromScale(ratio, 1)
		valueLabel.Text = tostring(math.floor(ratio * 100 + 0.5)) .. "%"
	end

	if useState then
		state:Define(key, {
			Default = tonumber(config.Default) or tonumber(config.Value) or 0,
			Save = true,
			Normalize = function(value)
				return math.clamp(tonumber(value) or 0, 0, 1)
			end,
			Setter = render,
		})
	else
		render(tonumber(config.Value) or 0)
	end

	function element:SetProgress(value)
		if useState then
			state:Set(key, value, true)
		else
			render(value)
		end
	end

	function element:GetProgress()
		return element.Value
	end

	function element:SetValue(value)
		element:SetProgress(value)
	end

	function element:GetValue()
		return element.Value
	end

	function element:SetText(text)
		label.Text = tostring(text or "")
	end

	function element:Destroy()
		root:Destroy()
	end

	if registry and window then
		registry:Add(window:OnTheme(function()
			root.BackgroundColor3 = Theme.AccentDim
			fill.BackgroundColor3 = Theme.Accent
			stroke.Color = Theme.Border
			label.TextColor3 = Theme.Text
			valueLabel.TextColor3 = Theme.Text
		end))
	end

	return element
end
