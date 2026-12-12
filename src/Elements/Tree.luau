--!nocheck
--[[
    Tree · 折叠树
    Section:Tree {
        Nodes = {
            { Text = "Aimbot", Children = { { Text = "FOV" }, { Text = "Smooth" } } },
            { Text = "ESP" },
        },
    }
    点父节点前面的三角展开/收起。
]]

local Creator = require("../Core/Creator")
local Motion = require("../Core/Motion")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

local ROW_HEIGHT = 24
local INDENT = 14

return function(parent, config, registry, window)
	local root = Creator.New("Frame", {
		Name = "Tree",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = parent,
	}, {
		Creator.New("UIListLayout", {
			Padding = UDim.new(0, 2),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	local element = { Type = "Tree", Frame = root }
	local order = 0

	local function buildNodes(nodes, container, depth)
		for _, node in ipairs(nodes or {}) do
			order = order + 1
			local nodeOrder = order
			local hasChildren = type(node.Children) == "table" and #node.Children > 0

			local row = Creator.New("TextButton", {
				Name = "Node",
				Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
				BackgroundColor3 = Theme.Accent,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Text = "",
				LayoutOrder = nodeOrder,
				Parent = container,
			})

			Creator.New("UIPadding", {
				PaddingLeft = UDim.new(0, depth * INDENT),
				Parent = row,
			})

			if hasChildren then
				Creator.New("TextLabel", {
					Name = "Arrow",
					Text = "▾",
					FontFace = Creator.Font(),
					TextSize = 10,
					TextColor3 = Theme.TextMuted,
					BackgroundTransparency = 1,
					Size = UDim2.fromOffset(12, ROW_HEIGHT),
					Parent = row,
				})
			end

			Creator.New("TextLabel", {
				Name = "Label",
				Text = tostring(node.Text or "节点"),
				FontFace = Creator.Font(),
				TextSize = Tokens.FontSizeSmall,
				TextColor3 = Theme.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(hasChildren and 14 or 0, 0),
				Size = UDim2.new(1, hasChildren and -14 or 0, 1, 0),
				Parent = row,
			})

			window._reg:Connect(row.MouseEnter, function()
				Motion.To(row, { BackgroundColor3 = Theme.RowHover, BackgroundTransparency = 0 }, Tokens.AnimFast)
			end)
			window._reg:Connect(row.MouseLeave, function()
				Motion.To(row, { BackgroundTransparency = 1 }, Tokens.AnimFast)
			end)

			if hasChildren then
				local childContainer = Creator.New("Frame", {
					Name = "Children",
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundTransparency = 1,
					LayoutOrder = nodeOrder,
					Parent = container,
				}, {
					Creator.New("UIListLayout", {
						Padding = UDim.new(0, 2),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
				})

				local expanded = node.Expanded ~= false
				childContainer.Visible = expanded

				local function setExpanded(value)
					expanded = value
					childContainer.Visible = value
					local arrow = row:FindFirstChild("Arrow")
					if arrow then
						arrow.Text = value and "▾" or "▸"
					end
				end

				window._reg:Connect(row.MouseButton1Click, function()
					setExpanded(not expanded)
				end)

				buildNodes(node.Children, childContainer, depth + 1)
			end

			if type(node.Callback) == "function" then
				window._reg:Connect(row.MouseButton1Click, function()
					require("../Core/Safe").Call(node.Callback)
				end)
			end
		end
	end

	local function clear()
		for _, child in ipairs(root:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		order = 0
	end

	buildNodes(config.Nodes, root, 0)

	function element:SetNodes(nodes)
		clear()
		buildNodes(nodes, root, 0)
	end

	function element:Destroy()
		root:Destroy()
	end

	if window and registry then
		registry:Add(window:OnTheme(function()
			for _, node in ipairs(root:GetDescendants()) do
				if node:IsA("TextLabel") then
					if node.Name == "Arrow" then
						node.TextColor3 = Theme.TextMuted
					else
						node.TextColor3 = Theme.Text
					end
				elseif node:IsA("TextButton") then
					node.BackgroundColor3 = Theme.Accent
				end
			end
		end))
	end

	return element
end
