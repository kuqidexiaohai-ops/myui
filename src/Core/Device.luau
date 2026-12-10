--!nocheck
--[[
    Device · 设备与尺寸适配
    手机上没有键盘：行更高、内边距更大、Tab 栏可横向滚动，
    并且提供一个悬浮按钮用于最小化/恢复。
]]

local UserInputService = game:GetService("UserInputService")
local Tokens = require("../Tokens")

local Device = {}

function Device.IsMobile()
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

function Device.IsTouch()
	return UserInputService.TouchEnabled
end

function Device.Viewport()
	local camera = workspace.CurrentCamera
	if camera then
		return camera.ViewportSize
	end
	return Vector2.new(1280, 720)
end

-- 行高：手机上加到 38，保证手指点得到（>= 44 的触控惯例，整行更宽容）
function Device.RowHeight()
	if Device.IsMobile() then
		return Tokens.RowHeightMobile
	end
	return Tokens.RowHeight
end

function Device.Padding()
	if Device.IsMobile() then
		return Tokens.PaddingMobile
	end
	return Tokens.Padding
end

-- 默认窗口尺寸：桌面上用固定值，手机上按屏幕比例收缩
function Device.DefaultWindowSize(baseSize)
	local viewport = Device.Viewport()
	if not Device.IsMobile() then
		return baseSize or UDim2.fromOffset(640, 460)
	end
	local width = math.clamp(math.floor(viewport.X * 0.86), 280, 900)
	local height = math.clamp(math.floor(viewport.Y * 0.7), 260, 900)
	return UDim2.fromOffset(width, height)
end

return Device
