param([switch]$LockScreen)

Add-Type @"
using System;
using System.Runtime.InteropServices;
public class Win32 {
    [DllImport("user32.dll")]
    public static extern int SystemParametersInfo(int uAction, int uParam, string lpvParam, int fuWinIni);
}
"@

# 获取壁纸列表
$bing = Invoke-RestMethod 'https://www.bing.com/HPImageArchive.aspx?format=js&idx=0&n=8&mkt=zh-CN'
$img = $bing.images | Get-Random
$urlBase = "https://www.bing.com$($img.urlbase)"
$uhdUrl = "${urlBase}_UHD.jpg"

$tmp = Join-Path $env:TEMP "bing_wallpaper.jpg"

# 下载，出错直接停止
try {
    Invoke-WebRequest -Uri $uhdUrl -OutFile $tmp -TimeoutSec 60 -ErrorAction Stop
}
catch {
    Write-Warning "UHD下载失败，尝试1080P"
    $hdUrl = "${urlBase}_1920x1080.jpg"
    try {
        Invoke-WebRequest -Uri $hdUrl -OutFile $tmp -TimeoutSec 60 -ErrorAction Stop
    }
    catch {
        Write-Error "图片下载完全失败：$_"
        if(Test-Path $tmp){ Remove-Item $tmp -ErrorAction SilentlyContinue }
        exit 1
    }
}

# 简单校验，过小直接退出
if(-not (Test-Path $tmp) -or (Get-Item $tmp).Length -lt 1024) {
    Write-Error "下载得到无效图片文件"
    if(Test-Path $tmp){ Remove-Item $tmp -ErrorAction SilentlyContinue }
    exit 1
}

if ($LockScreen) {
    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if(-not $isAdmin) {
        Write-Error "-LockScreen 需要管理员权限运行"
        Remove-Item $tmp -ErrorAction SilentlyContinue
        exit 1
    }
    $dest = Join-Path $env:ProgramData "Microsoft\Windows\Lockscreen.jpg"
    Copy-Item $tmp $dest -Force
    Set-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP" -Name LockScreenImagePath -Value $dest
    Set-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP" -Name LockScreenImageStatus -Value 1
} else {
    # 丢弃返回值，避免输出数字
    $null = [Win32]::SystemParametersInfo(20, 0, $tmp, 0x0001 -bor 0x0002)
}

Remove-Item $tmp -ErrorAction SilentlyContinue
Write-Host "`n✅ 壁纸设置完成`n" -ForegroundColor Green
