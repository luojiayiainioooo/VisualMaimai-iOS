param(
    [Parameter(Mandatory = $true)]
    [string]$IpaPath,
    [Parameter(Mandatory = $true)]
    [string]$XcodeProject,
    [string]$DerivedData = (Join-Path $env:TEMP 'VisualMaimai-iOS-DerivedData'),
    [string]$KxBuildPath = 'kxbuild'
)

$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($IpaPath)) {
    throw '请使用 -IpaPath 指定一个新的 IPA 输出路径，避免覆盖已测试版本。'
}
if (Test-Path -LiteralPath $IpaPath) {
    throw "输出已经存在：$IpaPath"
}
if (!(Test-Path -LiteralPath $XcodeProject)) {
    throw "未找到 Xcode 导出工程：$XcodeProject"
}
& $KxBuildPath build $XcodeProject --scheme Unity-iPhone --config Release `
    --sdk iphoneos --arch arm64 --derivedDataDir $DerivedData --jobs 2 `
    -D CODE_SIGNING_ALLOWED=NO -D COPY_PHASE_STRIP=NO -D STRIP_INSTALLED_PRODUCT=NO `
    --ipa $IpaPath --timing
if ($LASTEXITCODE -ne 0) {
    throw "构建失败，退出码：$LASTEXITCODE"
}
if (!(Test-Path -LiteralPath $IpaPath)) {
    throw '构建未产生指定的 IPA。'
}
Write-Host "已生成未签名 IPA：$IpaPath；仍需归档校验和真机测试。"
