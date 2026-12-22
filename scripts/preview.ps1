$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
foreach ($name in '640-light-login','640-light-dashboard','1024-dark-apps','640-dark-files','640-dark-detail','640-dark-folder','640-dark-trends','640-light-diagnostics','640-dark-games','640-light-saves'){
  $image = [Drawing.Image]::FromFile((Resolve-Path "build/ui/$name.png"))
  $thumb = [Drawing.Bitmap]::new($image,512,384)
  $stream = [IO.MemoryStream]::new()
  $thumb.Save($stream,[Drawing.Imaging.ImageFormat]::Jpeg)
  $data = [Convert]::ToBase64String($stream.ToArray())
  for($i=0;$i -lt $data.Length;$i+=4000){
    Write-Output "Preview-$name $($data.Substring($i,[Math]::Min(4000,$data.Length-$i)))"
  }
  $stream.Dispose()
  $thumb.Dispose()
  $image.Dispose()
}
