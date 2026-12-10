# 一键发布：构建 → 提交 → 推送
# 用法：powershell -ExecutionPolicy Bypass -File publish.ps1 "改了开关颜色"

param(
    [string]$Message = "update"
)

$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

Write-Host "==> 构建" -ForegroundColor Cyan
python build\bundle.py

$status = git status --porcelain
if (-not $status) {
    Write-Host "没有改动，跳过提交" -ForegroundColor Yellow
    return
}

Write-Host "==> 提交" -ForegroundColor Cyan
git add -A
git commit -m $Message

Write-Host "==> 推送" -ForegroundColor Cyan
git push

Write-Host ""
Write-Host "完成。执行器里重跑 loader.luau 即可看到最新版。" -ForegroundColor Green
Write-Host "如果用的是 GitHub Raw，可能还有约 5 分钟缓存，加 ?t=时间戳 可绕过。" -ForegroundColor DarkGray
