# Generate launcher assets from the same cubic curves as PickLogo.
Add-Type -AssemblyName System.Drawing
function Write-GuitarIcon([int]$Size,[string]$Path) {
  $icon = [System.Drawing.Bitmap]::new($Size,$Size,[System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
  $g = [Drawing.Graphics]::FromImage($icon)
  $g.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $dark = [Drawing.ColorTranslator]::FromHtml('#0B0D10')
  $g.Clear($dark)
  $g.ScaleTransform($Size/130,$Size/130)
  $g.TranslateTransform(15,15)
  $curve = [Drawing.Drawing2D.GraphicsPath]::new()
  $curve.AddBezier(50,96,32,96,2,47,5,26)
  $curve.AddBezier(5,26,8,-3,92,-3,95,26)
  $curve.AddBezier(95,26,98,47,68,96,50,96)
  $fill = [Drawing.SolidBrush]::new([Drawing.ColorTranslator]::FromHtml('#32E6A1'))
  $g.FillPath($fill,$curve)
  $pen = [Drawing.Pen]::new($dark,6.5)
  $pen.StartCap = $pen.EndCap = [Drawing.Drawing2D.LineCap]::Round
  $index=0
  foreach ($height in 6,15,23,12,5) {
    $x=26+12*$index
    $g.DrawLine($pen,$x,(41-$height),$x,(41+$height))
    $index++
  }
  $icon.Save([IO.Path]::GetFullPath($Path),[System.Drawing.Imaging.ImageFormat]::Png)
  $pen.Dispose()
  $fill.Dispose()
  $curve.Dispose()
  $g.Dispose()
  $icon.Dispose()
}
$scales=@{mdpi=48;hdpi=72;xhdpi=96;xxhdpi=144;xxxhdpi=192}
foreach($entry in $scales.GetEnumerator()){
  Write-GuitarIcon $entry.Value "android/app/src/main/res/mipmap-$($entry.Key)/ic_launcher.png"
}
$ios='ios/Runner/Assets.xcassets'
(Get-Content "$ios/AppIcon.appiconset/Contents.json" -Raw | ConvertFrom-Json).images | ForEach-Object {
  $pixels = [double]($_.size.Split('x')[0])*[int]($_.scale.Substring(0,1))
  Write-GuitarIcon $pixels "$ios/AppIcon.appiconset/$($_.filename)"
}
foreach($factor in 1,2,3) {
  $suffix=if($factor -gt 1){"@${factor}x"}else{''}
  Write-GuitarIcon (116*$factor) "$ios/LaunchImage.imageset/LaunchImage$suffix.png"
}
Write-GuitarIcon 512 'docs/icon.png'
