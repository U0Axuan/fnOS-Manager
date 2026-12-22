$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$image = [Drawing.Image]::FromFile((Resolve-Path 'art/icon.png'))
$file = [IO.BinaryWriter]::new([IO.File]::Create((Resolve-Path 'windows/runner/resources/app_icon.ico')))
try {
  $sizes = @(16,24,32,48,64,128,256)
  $file.Write([uint16]0)
  $file.Write([uint16]1)
  $file.Write([uint16]$sizes.Count)
  $offset = 6 + 16*$sizes.Count
  $images = @()
  foreach($size in $sizes){
    $bitmap = [Drawing.Bitmap]::new($image,$size,$size)
    $ms = [IO.MemoryStream]::new()
    $bitmap.Save($ms,[Drawing.Imaging.ImageFormat]::Png)
    $file.Write([byte]($size%256))
    $file.Write([byte]($size%256))
    $file.Write([uint16]0)
    $file.Write([uint16]1)
    $file.Write([uint16]32)
    $file.Write([uint32]$ms.Length)
    $file.Write([uint32]$offset)
    $offset += $ms.Length
    $images += ,$ms.ToArray()
    $ms.Dispose()
    $bitmap.Dispose()
  }
  foreach($bytes in $images){$file.Write([byte[]]$bytes)}
} finally {
  $file.Dispose()
  $image.Dispose()
}
$path='windows/runner/main.cpp'
(Get-Content $path -Raw).Replace('L"fnos_manager"','L"fnOS Manager"') | Set-Content $path -Encoding utf8
