# 작업 이미지 만들기: works/_original/<id>/ 의 원본(PNG·JPG)을 번호 순서대로
#   works/<id>/01.jpg        넘겨 보기용 (가로 2560px)
#   works/<id>/full/01.jpg   확대 보기용 (원본 크기, 가로 최대 4000px)
#   works/<id>/thumb/01.jpg  썸네일 (가로 360px)
# 로 저장하고, works.json에 붙여 넣을 pages·full·thumbs 목록을 출력한다.
# 사용: powershell -NoProfile -ExecutionPolicy Bypass -File tools/make-pages.ps1 udmc
param([Parameter(Mandatory = $true)][string]$Id)
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent $PSScriptRoot
$src = Join-Path $root "works/_original/$Id"
$out = Join-Path $root "works/$Id"
if (-not (Test-Path -LiteralPath $src)) { throw "원본 폴더가 없습니다: $src" }
foreach ($d in @($out, "$out/full", "$out/thumb")) { New-Item -ItemType Directory -Force $d | Out-Null }

$jpg = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
function Save-Jpg($img, [int]$maxW, [int]$q, [string]$path) {
  $w = [Math]::Min($maxW, $img.Width); $h = [int][Math]::Round($img.Height * $w / $img.Width)
  $bmp = New-Object System.Drawing.Bitmap $w, $h
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.InterpolationMode = 'HighQualityBicubic'; $g.SmoothingMode = 'HighQuality'; $g.PixelOffsetMode = 'HighQuality'; $g.CompositingQuality = 'HighQuality'
  $g.Clear([System.Drawing.Color]::White)                          # 투명한 부분은 흰 바탕
  $attr = New-Object System.Drawing.Imaging.ImageAttributes; $attr.SetWrapMode('TileFlipXY')   # 가장자리 번짐 방지
  $g.DrawImage($img, (New-Object System.Drawing.Rectangle 0, 0, $w, $h), 0, 0, $img.Width, $img.Height, 'Pixel', $attr)
  $ep = New-Object System.Drawing.Imaging.EncoderParameters 1
  $ep.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter ([System.Drawing.Imaging.Encoder]::Quality), ([long]$q)
  $bmp.Save($path, $jpg, $ep)
  $g.Dispose(); $bmp.Dispose(); $attr.Dispose()
}

# 파일 이름 속 마지막 숫자로 정렬 (1, 2, … 10, 11)
$files = Get-ChildItem -LiteralPath $src -File | Where-Object { $_.Extension -match '^\.(png|jpe?g)$' } |
  Sort-Object { if ($_.BaseName -match '(\d+)(?!.*\d)') { [int]$Matches[1] } else { 0 } }, Name
$pages = @(); $full = @(); $thumbs = @(); $n = 0
foreach ($f in $files) {
  $n++; $name = '{0:D2}.jpg' -f $n
  $img = [System.Drawing.Image]::FromFile($f.FullName)
  Save-Jpg $img 2560 84 "$out/$name"
  Save-Jpg $img 4000 86 "$out/full/$name"
  Save-Jpg $img 360 78 "$out/thumb/$name"
  $img.Dispose()
  $kb = [int]((Get-Item "$out/$name").Length / 1KB); $fkb = [int]((Get-Item "$out/full/$name").Length / 1KB)
  Write-Host ("{0} <- {1}   보기 {2}KB · 확대 {3}KB" -f $name, $f.Name, $kb, $fkb)
  $pages += "works/$Id/$name"; $full += "works/$Id/full/$name"; $thumbs += "works/$Id/thumb/$name"
}
$q = { param($a) '[' + (($a | ForEach-Object { '"' + $_ + '"' }) -join ', ') + ']' }
Write-Host ''
Write-Host ('"pages": ' + (& $q $pages) + ',')
Write-Host ('"full": ' + (& $q $full) + ',')
Write-Host ('"thumbs": ' + (& $q $thumbs))
