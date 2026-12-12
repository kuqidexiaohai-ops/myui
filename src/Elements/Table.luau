--!nocheck
--[[
    Table · 表格
    Section:Table {
        Columns = { "名称", "数值" },
        Rows = { { "A", "1" }, { "B", "2" } },
        Height = 160,
    }
]]

local Creator = require("../Core/Creator")
local Theme = require("../Theme")
local Tokens = require("../Tokens")

local ROW_HEIGHT = 24
local HEADER_HEIGHT = 24

return function(parent, config, registry, window)
	local root = Creator.New("Frame", {
		Name = "Table",
		Size = UDim2.new(1, 0, 0, tonumber(config.Height) or 160),
		BackgroundColor3 = Theme.Bg,
		BackgroundTransparency = Theme.BgTransparency,
		BorderSizePixel = 0,
		Parent = parent,
	})
	local stroke = Creator.New("UIStroke", {
		Thickness = Tokens.Border,
		Color = Theme.Border,
		Transparency = Theme.BorderTransparency,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = root,
	})

	local header = Creator.New("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, HEADER_HEIGHT),
		BackgroundColor3 = Theme.AccentDim,
		BackgroundTransparency = Theme.AccentDimTransparency,
		BorderSizePixel = 0,
		Parent = root,
	})

	local body = Creator.New("ScrollingFrame", {
		Name = "Body",
		Size = UDim2.new(1, 0, 1, -HEADER_HEIGHT),
		Position = UDim2.fromOffset(0, HEADER_HEIGHT),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = Tokens.Scrollbar,
		ScrollBarImageColor3 = Theme.Scrollbar,
		ScrollBarImageTransparency = Theme.ScrollbarTransparency,
		Parent = root,
	}, {
		Creator.New("UIListLayout", {
			Padding = UDim.new(0, 0),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	local element = { Type = "Table", Frame = root, Body = body, Header = header }

	local function clearRows()
		for _, child in ipairs(body:GetChildren()) do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		for _, child in ipairs(header:GetChildren()) do
			if child:IsA("TextLabel") then
				child:Destroy()
			end
		end
	end

	local function buildHeader(columns)
		local count = math.max(#columns, 1)
		for index, text in ipairs(columns) do
			Creator.New("TextLabel", {
				Text = tostring(text),
				FontFace = Creator.Font(),
				TextSize = Tokens.FontSizeSmall,
				TextColor3 = Theme.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				BackgroundTransparency = 1,
				Position = UDim2.fromScale((index - 1) / count, 0),
				Size = UDim2.fromScale(1 / count, 1),
				Parent = header,
			}, {
				Creator.New("UIPadding", { PaddingLeft = UDim.new(0, 8) }),
			})
		end
	end

	local function buildRows(columns, rows)
		local count = math.max(#columns, 1)
		for rowIndex, row in ipairs(rows or {}) do
			local rowFrame = Creator.New("Frame", {
				Name = "Row" .. rowIndex,
				Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
				BackgroundColor3 = Theme.Accent,
				BackgroundTransparency = (rowIndex % 2 == 0) and 0.95 or 1,
				BorderSizePixel = 0,
				LayoutOrder = rowIndex,
				Parent = body,
			})

			for columnIndex = 1, count do
				Creator.New("TextLabel", {
					Text = tostring(row[columnIndex] or ""),
					FontFace = Creator.Font(),
					TextSize = Tokens.FontSizeSmall,
					TextColor3 = Theme.Text,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					BackgroundTransparency = 1,
					Position = UDim2.fromScale((columnIndex - 1) / count, 0),
					Size = UDim2.fromScale(1 / count, 1),
					Parent = rowFrame,
				}, {
					Creator.New("UIPadding", { PaddingLeft = UDim.new(0, 8) }),
				})
			end
		end
	end

	local columns = config.Columns or { "列" }
	local rows = config.Rows or {}

	buildHeader(columns)
	buildRows(columns, rows)

	function element:SetRows(nextRows)
		rows = nextRows or {}
		for _, child in ipairs(body:GetChildren()) do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		buildRows(columns, rows)
	end

	function element:SetColumns(nextColumns, nextRows)
		columns = nextColumns or columns
		for _, child in ipairs(header:GetChildren()) do
			if child:IsA("TextLabel") then
				child:Destroy()
			end
		end
		buildHeader(columns)
		element:SetRows(nextRows or rows)
	end

	function element:Destroy()
		root:Destroy()
	end

	if window and registry then
		registry:Add(window:OnTheme(function()
			root.BackgroundColor3 = Theme.Bg
			stroke.Color = Theme.Border
			header.BackgroundColor3 = Theme.AccentDim
			for _, child in ipairs(header:GetChildren()) do
				if child:IsA("TextLabel") then
					child.TextColor3 = Theme.Text
				end
			end
			for _, rowFrame in ipairs(body:GetChildren()) do
				if rowFrame:IsA("Frame") then
					rowFrame.BackgroundColor3 = Theme.Accent
					for _, label in ipairs(rowFrame:GetChildren()) do
						if label:IsA("TextLabel") then
							label.TextColor3 = Theme.Text
						end
					end
				end
			end
		end))
	end

	return element
end
