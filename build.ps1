# 记账本 Flutter 版 打包脚本
#   .\build.ps1                  -> arm64-v8a debug（真机调试）
#   .\build.ps1 -Emulator        -> x86_64 debug（MuMu 模拟器）
#   .\build.ps1 -Release         -> arm64-v8a release（真机安装包）
#   .\build.ps1 -Emulator -Install  -> 构建后自动 adb install 到模拟器
param(
    [switch]$Emulator,
    [switch]$Release,
    [switch]$Install
)

$ErrorActionPreference = 'Stop'

# ---- 工具链（本机固定路径，都不在 PATH 里）----
$flutter = 'E:\dev\flutter\bin\flutter.bat'
$adb     = 'E:\dev\android-sdk\platform-tools\adb.exe'
$device  = '127.0.0.1:7555'   # MuMu

# ---- 环境变量：国内镜像 + 缓存目录 ----
$env:FLUTTER_STORAGE_BASE_URL = 'https://storage.flutter-io.cn'
$env:PUB_HOSTED_URL           = 'https://pub.dev'   # 镜像缺 image_picker_ios，走官方源
$env:PUB_CACHE                = 'E:\dev\pub-cache'
$env:GRADLE_USER_HOME         = 'E:\agent\workforce\_tools\gradle-home'
$env:ANDROID_HOME             = 'E:\dev\android-sdk'
$env:ANDROID_SDK_ROOT         = 'E:\dev\android-sdk'
$env:JAVA_HOME                = 'C:\Program Files\Eclipse Adoptium\jdk-21.0.12.101-hotspot'
$env:TMP                      = 'E:\dev\tmp'
$env:TEMP                     = 'E:\dev\tmp'

# ---- 目标 ABI ----
if ($Emulator) {
    $env:LEDGER_ABI = 'x86_64'
    $target = 'android-x64'
} else {
    $env:LEDGER_ABI = 'arm64-v8a'
    $target = 'android-arm64'
}

$mode = if ($Release) { 'release' } else { 'debug' }

Set-Location $PSScriptRoot

Write-Host "==> flutter build apk --$mode --target-platform $target (ABI=$env:LEDGER_ABI)" -ForegroundColor Cyan
& $flutter build apk "--$mode" --target-platform $target
if ($LASTEXITCODE -ne 0) { throw "构建失败，退出码 $LASTEXITCODE" }

$apk = Join-Path $PSScriptRoot "build\app\outputs\flutter-apk\app-$mode.apk"
if (-not (Test-Path $apk)) { throw "没找到产物：$apk" }
$size = [math]::Round((Get-Item $apk).Length / 1MB, 1)
Write-Host "==> 产物：$apk ($size MB)" -ForegroundColor Green

if ($Install) {
    & $adb devices | Out-String | Write-Host
    # 模拟器端口可能不是默认的 7555，自动挑一台已连接的设备
    $online = @(& $adb devices | Select-String -Pattern '^(\S+)\s+device$' | ForEach-Object { $_.Matches[0].Groups[1].Value })
    if ($online -notcontains $device -and $online.Count -gt 0) { $device = $online[0] }
    Write-Host "==> adb install -r（$device）" -ForegroundColor Cyan
    & $adb -s $device install -r $apk
    if ($LASTEXITCODE -ne 0) { throw "安装失败" }
    & $adb -s $device shell am force-stop com.yg.ledger_app
    & $adb -s $device shell am start -n com.yg.ledger_app/.MainActivity
    Write-Host "==> 已启动 com.yg.ledger_app" -ForegroundColor Green
}
