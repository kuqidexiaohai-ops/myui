--!nocheck
--[[
    Dialog · 确认弹窗
    用法：
        Window:Dialog {
            Title = "卸载界面",
            Content = "确定要关闭吗？",
            Buttons = {
                { Title = "确定", Callback = fn },
                { Title = "取消" },
            },
        }
    带半透明遮罩（挡住后面的点击），Esc 关闭。
]]

local UserInputService = game:GetService("UserInputService")

local Creator = require("../Core/Creator")
local Motion = require("../Core/Motion")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

local Dialog = {}
Dialog.__index = Dialog

return function(window)
	local DialogHost = setmetatable({}, Dialog)

	local layer = Creator.New("Frame", {
		Name = "DialogLayer",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		Visible = false,
		Active = true,
		ZIndex = 60,
		-- 挂在 ScreenGui 上而不是窗口 Root：
		-- 窗口收起时 Root 只剩标题栏高度，弹窗会被挤到标题栏那一小块区域里
		Parent = window.Gui,
	})

	local active = nil

	DialogHost.Layer = layer

	local function closeCurrent()
		if active then
			active:Close()
		end
	end

	function DialogHost:New(config)
		config = config or {}

		local dialog = {
			Closed = false,
			OnClosed = {},
		}

		local panel = Creator.New("Frame", {
			Name = "Dialog",
			Size = UDim2.fromOffset(320, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundColor3 = Theme.Panel,
			BackgroundTransparency = Theme.PanelTransparency,
			BorderSizePixel = 0,
			ZIndex = 61,
			Parent = layer,
		}, {
			Creator.New("UICorner", { CornerRadius = UDim.new(0, Tokens.Radius) }),
			Creator.New("UIPadding", {
				PaddingTop = UDim.new(0, 12),
				PaddingBottom = UDim.new(0, 12),
				PaddingLeft = UDim.new(0, 14),
				PaddingRight = UDim.new(0, 14),
			}),
			Creator.New("UIListLayout", {
				Padding = UDim.new(0, 8),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			Creator.New("UISizeConstraint", {
				MaxSize = Vector2.new(360, 600),
			}),
		})
		local stroke = Creator.New("UIStroke", {
			Thickness = Tokens.Border,
			Color = Theme.Border,
			Transparency = Theme.BorderTransparency,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Parent = panel,
		})

		Creator.New("TextLabel", {
			Text = config.Title or "提示",
			FontFace = Creator.Font(),
			TextSize = Tokens.FontSize,
			TextColor3 = Theme.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 18),
			LayoutOrder = 1,
			Parent = panel,
		})

		Creator.New("TextLabel", {
			Text = config.Content or "",
			FontFace = Creator.Font(),
			TextSize = Tokens.FontSizeSmall,
			TextColor3 = Theme.TextMuted,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextWrapped = true,
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			LayoutOrder = 2,
			Parent = panel,
		})

		local buttonRow = Creator.New("Frame", {
			Size = UDim2.new(1, 0, 0, 30),
			BackgroundTransparency = 1,
			LayoutOrder = 3,
			Parent = panel,
		}, {
			Creator.New("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Right,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 8),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		})

		function dialog:Open()
			layer.Visible = true
			active = dialog
			Motion.To(panel, { BackgroundTransparency = Theme.PanelTransparency }, 0.12)
		end

		function dialog:Close()
			if dialog.Closed then
				return
			end
			dialog.Closed = true
			layer.Visible = false
			if active == dialog then
				active = nil
			end
			panel:Destroy()
			for _, callback in ipairs(dialog.OnClosed) do
				pcall(callback)
			end
		end

		local buttons = config.Buttons or {
			{ Title = "确定" },
		}

		for index, buttonConfig in ipairs(buttons) do
			local button = Creator.New("TextButton", {
				Text = buttonConfig.Title or "按钮",
				FontFace = Creator.Font(),
				TextSize = Tokens.FontSizeSmall,
				TextColor3 = Theme.Text,
				BackgroundColor3 = Theme.AccentDim,
				BackgroundTransparency = Theme.AccentDimTransparency,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Size = UDim2.fromOffset(96, 28),
				LayoutOrder = index,
				Parent = buttonRow,
			})
			Creator.Corner(button, Tokens.Radius)
			local buttonStroke = Creator.Stroke(button, Theme.Border, Theme.BorderTransparency)

			window._reg:Connect(button.MouseEnter, function()
				Motion.To(button, { BackgroundColor3 = Theme.ButtonHover, BackgroundTransparency = 0 }, Tokens.AnimFast)
			end)
			window._reg:Connect(button.MouseLeave, function()
				Motion.To(button, {
					BackgroundColor3 = Theme.AccentDim,
					BackgroundTransparency = Theme.AccentDimTransparency,
				}, Tokens.AnimFast)
			end)
			window._reg:Connect(button.MouseButton1Click, function()
				local callback = buttonConfig.Callback
				dialog:Close()
				if type(callback) == "function" then
					require("../Core/Safe").Call(callback)
				end
			end)

			window._reg:Add(window:OnTheme(function()
				button.TextColor3 = Theme.Text
				button.BackgroundColor3 = Theme.AccentDim
				button.BackgroundTransparency = Theme.AccentDimTransparency
				buttonStroke.Color = Theme.Border
			end))
		end

		window._reg:Add(window:OnTheme(function()
			panel.BackgroundColor3 = Theme.Panel
			panel.BackgroundTransparency = Theme.PanelTransparency
			stroke.Color = Theme.Border
		end))

		dialog:Open()

		if config.Yield then
			while not dialog.Closed do
				task.wait()
			end
		end

		return dialog
	end

	window._reg:Connect(UserInputService.InputBegan, function(input)
		if input.KeyCode == Enum.KeyCode.Escape and active then
			closeCurrent()
		end
	end)

	return DialogHost
end
