# 把拆好的跳跃帧按头盔中心对齐，再贴到共用画布上。
#
# 为什么要这一步：拆帧脚本只保证"每一帧的轮廓在自己的画布里居中"。
# 斗篷一胀一缩，轮廓中心就跟着跑，头也随之左右上下漂，循环起来就是抽搐。
# 这里改成量头盔——头盔是唯一不随姿势变形的部件——把每一帧的头盔中心对到同一点。
#
# 用法：
#   .\scripts\align_player_jump_frames.ps1 -Dir "art\sprites_src\player\frames"
# 参数：
#   -Dir        成品帧目录，原地改写；只处理 jump_*.png
#   -AnchorX    头盔中心要落在画布的第几列，默认 202
#   -AirHeadRow 上升、最高点、下落三组头盔中心要落在第几行，默认 261
#   -CanvasW    画布宽，默认 404；高固定 482，脚底线 478
param(
    [Parameter(Mandatory = $true)][string]$Dir,
    [int]$AnchorX = 202,
    [int]$AirHeadRow = 261,
    [int]$CanvasW = 404,
    [int]$CanvasH = 482
)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$files = Get-ChildItem -LiteralPath $Dir -Filter 'jump_*.png' | Sort-Object Name
if (-not $files) { throw "目录里没有 jump_*.png：$Dir" }

foreach ($f in $files) {
    $src = [System.Drawing.Bitmap]::FromFile($f.FullName)
    $rect = [System.Drawing.Rectangle]::new(0, 0, $src.Width, $src.Height)
    $data = $src.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $bytes = New-Object byte[] ($data.Stride * $src.Height)
    [System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $bytes, 0, $bytes.Length)
    $src.UnlockBits($data)
    $sw = $src.Width
    $sh = $src.Height
    $stride = $data.Stride

    # 头盔判据：冷蓝灰，蓝高于红、不低于绿，亮度够
    $hx0 = $sw; $hx1 = -1; $hy0 = $sh; $hy1 = -1
    for ($y = 0; $y -lt $sh; $y++) {
        $row = $y * $stride
        for ($x = 0; $x -lt $sw; $x++) {
            $i = $row + $x * 4
            if ($bytes[$i + 3] -le 128) { continue }
            $b = $bytes[$i]; $g = $bytes[$i + 1]; $r = $bytes[$i + 2]
            if (($b - $r) -ge 5 -and $b -ge $g -and [Math]::Min($r, [Math]::Min($g, $b)) -ge 80) {
                if ($x -lt $hx0) { $hx0 = $x }
                if ($x -gt $hx1) { $hx1 = $x }
                if ($y -lt $hy0) { $hy0 = $y }
                if ($y -gt $hy1) { $hy1 = $y }
            }
        }
    }
    if ($hx1 -lt 0) { $src.Dispose(); throw "这一帧里没找到头盔：$($f.Name)" }

    $dx = [int][Math]::Round($AnchorX - ($hx0 + $hx1) / 2.0)
    # 起跳与落地是踩地起身的动作，保持脚底落在 478 行；空中三组按头盔行对齐
    $air = $f.Name -match 'jump_(rise|apex|fall)_'
    $dy = if ($air) { [int][Math]::Round($AirHeadRow - ($hy0 + $hy1) / 2.0) } else { 0 }

    $dst = New-Object System.Drawing.Bitmap($CanvasW, $CanvasH, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($dst)
    $g.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
    $g.DrawImageUnscaled($src, $dx, $dy)   # 只平移，不缩放，像素原样搬过去
    $g.Dispose()
    $src.Dispose()
    $dst.Save($f.FullName, [System.Drawing.Imaging.ImageFormat]::Png)
    $dst.Dispose()
    Write-Host ("{0,-16} 位移 ({1},{2})" -f $f.Name, $dx, $dy)
}
Write-Host "对齐完成：$($files.Count) 帧，画布 ${CanvasW}x${CanvasH}，锚点列 $AnchorX，空中头高 $AirHeadRow"
