param([string]$name = "shot")
$dir = Join-Path $PSScriptRoot "_shots"
New-Item -ItemType Directory -Force -Path $dir | Out-Null
adb shell screencap -p /sdcard/__wtq_shot.png | Out-Null
adb pull /sdcard/__wtq_shot.png "$dir/$name.png" | Out-Null
adb shell rm /sdcard/__wtq_shot.png | Out-Null
Write-Output "$dir/$name.png"
