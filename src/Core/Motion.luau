--!nocheck
--[[
    Motion · 动效（v0.1 先用 TweenService，够用且零依赖）
    所有时长都来自 Tokens，保证全库手感一致。
    以后要换 ripple/spr，只改这一个文件。
]]

local TweenService = game:GetService("TweenService")
local Tokens = require("../Tokens")

local Motion = {}

local function info(time)
	return TweenInfo.new(time or Tokens.Anim, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
end

function Motion.To(object, properties, time)
	local tween = TweenService:Create(object, info(time), properties)
	tween:Play()
	return tween
end

function Motion.Set(object, properties)
	for key, value in pairs(properties) do
		pcall(function()
			object[key] = value
		end)
	end
end

return Motion
