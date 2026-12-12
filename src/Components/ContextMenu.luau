--!nocheck
--[[
    ContextMenu · 右键菜单（窗口内）
    目前用于输入框：复制 / 粘贴 / 清空
]]

local UserInputService = game:GetService("UserInputService")

local Creator = require("../Core/Creator")
local Env = require("../Core/Env")
local Motion = require("../Core/Motion")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

local ROW_HEIGHT = 24
local WIDTH = 110

return function(window)
	local menu = Creator.New("Frame", {
		Name = "ContextMenu",
		Size = UDim2.fromOffset(WIDTH, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = Theme.PanelTransparency,
		BorderSizePixel = 0,
		-- 挡住底下的 Card，避免右键菜单上点空处误触内容
		Active = true,
		Visible = false,
		ZIndex = 55,
		Parent = window.Root,
	}, {
		Creator.New("UICorner", { CornerRadius = UDim.new(0, Tokens.Radius) }),
		Creator.New("UIListLayout", {
			Padding = UDim.new(0, 0),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		Creator.New("UIPadding", {
			PaddingTop = UDim.new(0, 4),
			PaddingBottom = UDim.new(0, 4),
		}),
	})
	local stroke = Creator.New("UIStroke", {
		Thickness = Tokens.Border,
		Color = Theme.Border,
		Transparency = Theme.BorderTransparency,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = menu,
	})

	local context = { Menu = menu }

	local function close()
		menu.Visible = false
		for _, child in ipairs(menu:GetChildren()) do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end
	end

	function context:Close()
		close()
	end

	function context:Open(screenPosition, items)
		close()

		local rootPosition = window.Root.AbsolutePosition
		local rootSize = window.Root.AbsoluteSize

		local x = math.clamp(screenPosition.X - rootPosition.X, 4, math.max(rootSize.X - WIDTH - 4, 4))
		local height = (#items) * ROW_HEIGHT + 8
		local y = screenPosition.Y - rootPosition.Y
		if y + height > rootSize.Y then
			y = rootSize.Y - height - 4
		end

		for index, item in ipairs(items) do
			local row = Creator.New("TextButton", {
				Text = item.Text or "…",
				FontFace = Creator.Font(),
				TextSize = Tokens.FontSizeSmall,
				TextColor3 = Theme.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
				LayoutOrder = index,
				ZIndex = 56,
				Parent = menu,
			}, {
				Creator.New("UIPadding", { PaddingLeft = UDim.new(0, 8) }),
			})

			window._reg:Connect(row.MouseEnter, function()
				Motion.To(row, { BackgroundColor3 = Theme.RowHover, BackgroundTransparency = 0 }, Tokens.AnimFast)
			end)
			window._reg:Connect(row.MouseLeave, function()
				Motion.To(row, { BackgroundTransparency = 1 }, Tokens.AnimFast)
			end)
			window._reg:Connect(row.MouseButton1Click, function()
				close()
				if type(item.Callback) == "function" then
					require("../Core/Safe").Call(item.Callback)
				end
			end)
		end

		menu.Position = UDim2.fromOffset(math.floor(x), math.floor(math.max(4, y)))
		menu.Visible = true
	end

	menu.InputBegan:Connect(function()
		-- 点菜单本身不关闭（交给行的点击）
	end)

	window._reg:Connect(UserInputService.InputBegan, function(input)
		if not menu.Visible then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end

		local position = input.Position
		local absolute = menu.AbsolutePosition
		local size = menu.AbsoluteSize
		local inside = position.X >= absolute.X
			and position.X <= absolute.X + size.X
			and position.Y >= absolute.Y
			and position.Y <= absolute.Y + size.Y
		if not inside then
			close()
		end
	end)

	window._reg:Add(window:OnTheme(function()
		menu.BackgroundColor3 = Theme.Panel
		stroke.Color = Theme.Border
		for _, child in ipairs(menu:GetChildren()) do
			if child:IsA("TextButton") then
				child.TextColor3 = Theme.Text
			end
		end
	end))

	-- 给输入框挂上右键菜单
	function context:AttachToTextBox(textBox)
		local internalClipboard = ""

		window._reg:Connect(textBox.InputBegan, function(input)
			if input.UserInputType ~= Enum.UserInputType.MouseButton2 then
				return
			end

			context:Open(input.Position, {
				{
					Text = "复制",
					Callback = function()
						local setclipboard = Env.Global("setclipboard") or Env.Global("toclipboard")
						internalClipboard = textBox.Text or ""
						if type(setclipboard) == "function" then
							pcall(setclipboard, internalClipboard)
						end
					end,
				},
				{
					Text = "粘贴",
					Callback = function()
						local getclipboard = Env.Global("getclipboard")
						local text = internalClipboard
						if type(getclipboard) == "function" then
							local ok, value = pcall(getclipboard)
							if ok and type(value) == "string" and value ~= "" then
								text = value
							end
						end
						if text ~= "" then
							textBox.Text = text
						end
					end,
				},
				{
					Text = "清空",
					Callback = function()
						textBox.Text = ""
					end,
				},
			})
		end)
	end

	window.ContextMenu = context
	return context
end
