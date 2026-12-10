# 一键发布：构建 → 提交 → 推送 → 刷新 CDN → 打印可执行链接
# 用法：powershell -ExecutionPolicy Bypass -File publish.ps1 "改了开关颜色"

param(
    [string]$Message = "update",
    [string]$User = "kuqidexiaohai-ops",
    [string]$Repo = "myui",
    [string]$Branch = "main"
)

$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

Write-Host "==> 1/4 构建" -ForegroundColor Cyan
python build\bundle.py

$version = (Select-String -Path "src\Version.luau" -Pattern '"([^"]+)"').Matches.Groups[1].Value

$status = git status --porcelain
if ($status) {
    Write-Host "==> 2/4 提交" -ForegroundColor Cyan
    git add -A
    git commit -m $Message | Out-Null
    Write-Host "==> 3/4 推送" -ForegroundColor Cyan
    # git 把进度写到 stderr，PS 5.1 在 Stop 模式下会当成错误中断，这里临时放宽
    $ErrorActionPreference = "Continue"
    git push 2>&1 | Out-String | Write-Host
    $ErrorActionPreference = "Stop"
    if ($LASTEXITCODE -ne 0) {
        throw "git push 失败（检查网络/凭据）"
    }
} else {
    Write-Host "==> 2/4 没有代码改动，跳过提交" -ForegroundColor Yellow
}

$sha = (git rev-parse HEAD).Trim()

Write-Host "==> 4/4 刷新 jsDelivr 缓存" -ForegroundColor Cyan
try {
    $purge = "https://purge.jsdelivr.net/gh/$User/$Repo@$Branch/dist/MyUI.luau"
    Invoke-RestMethod -Uri $purge -Method GET -TimeoutSec 30 | Out-Null
    Write-Host "    已刷新" -ForegroundColor DarkGray
} catch {
    Write-Host "    刷新失败（不影响使用，只是可能要等几分钟）" -ForegroundColor Yellow
}

Write-Host ""
Write-Host "================ 可执行链接 ================" -ForegroundColor Green
Write-Host "版本: v$version   提交: $($sha.Substring(0,7))"
Write-Host ""
Write-Host "【日常用】jsDelivr（快，国内可通，已刷新）"
Write-Host "https://cdn.jsdelivr.net/gh/$User/$Repo@$Branch/dist/MyUI.luau" -ForegroundColor White
Write-Host ""
Write-Host "【立刻生效】固定到本次提交（GitHub 分支缓存约 5 分钟）"
Write-Host "https://raw.githubusercontent.com/$User/$Repo/$sha/dist/MyUI.luau" -ForegroundColor White
Write-Host ""
Write-Host "执行器里：loadstring(game:HttpGet('上面任意一条'))()" -ForegroundColor DarkGray
Write-Host "============================================" -ForegroundColor Green
