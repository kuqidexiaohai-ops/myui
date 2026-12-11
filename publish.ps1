# 一键发布：构建 → 提交 → 推送 → 打印固定版本链接
# 用法：powershell -ExecutionPolicy Bypass -File publish.ps1 "改了开关颜色"

param(
    [string]$Message = "update",
    [string]$User = "kuqidexiaohai-ops",
    [string]$Repo = "myui",
    [string]$Branch = "main"
)

$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

Write-Host "==> 1/3 构建" -ForegroundColor Cyan
python build\bundle.py

$version = (Select-String -Path "src\Version.luau" -Pattern '"([^"]+)"').Matches.Groups[1].Value

$status = git status --porcelain
if ($status) {
    Write-Host "==> 2/3 提交" -ForegroundColor Cyan
    git add -A
    git commit -m $Message | Out-Null

    Write-Host "==> 3/3 推送" -ForegroundColor Cyan
    # git 把进度写到 stderr，PS 5.1 在 Stop 模式下会当成错误中断，这里临时放宽
    $ErrorActionPreference = "Continue"
    $pushed = $false
    for ($attempt = 1; $attempt -le 3; $attempt++) {
        git push 2>&1 | Out-String | Write-Host
        if ($LASTEXITCODE -eq 0) {
            $pushed = $true
            break
        }
        Write-Host "    第 $attempt 次推送失败，3 秒后重试…" -ForegroundColor Yellow
        Start-Sleep -Seconds 3
    }
    $ErrorActionPreference = "Stop"
    if (-not $pushed) {
        throw "git push 失败了 3 次（检查网络/凭据），comit 已经在本地"
    }
} else {
    Write-Host "==> 2/3 没有代码改动，跳过提交" -ForegroundColor Yellow
}

$sha = (git rev-parse HEAD).Trim()
$short = $sha.Substring(0, 7)

Write-Host ""
Write-Host "================ 链接 ================" -ForegroundColor Green
Write-Host "版本: v$version   提交: $short"
Write-Host ""
Write-Host "【推荐】用 loader（自动取最新提交，永远最新）"
Write-Host "loadstring(game:HttpGet(`"https://raw.githubusercontent.com/$User/$Repo/$Branch/loader.luau`"))()" -ForegroundColor White
Write-Host ""
Write-Host "【固定到本次提交】不可变，永远正确（排查没变化时用这个）"
Write-Host "https://cdn.jsdelivr.net/gh/$User/$Repo@$sha/dist/MyUI.luau" -ForegroundColor White
Write-Host "https://raw.githubusercontent.com/$User/$Repo/$sha/dist/MyUI.luau" -ForegroundColor DarkGray
Write-Host ""
Write-Host "注意：不要用 cdn.jsdelivr.net/...@main/... ，分支地址会被 CDN 缓存，可能落后好几个版本。" -ForegroundColor Yellow
Write-Host "======================================" -ForegroundColor Green
