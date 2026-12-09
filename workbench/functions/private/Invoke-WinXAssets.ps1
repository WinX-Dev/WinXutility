function Invoke-WinXAssets {
  param (
      $type,
      $Size,
      [switch]$render
  )

  if ($render -and $null -ne $sync) {
      if ($null -eq $sync.RenderedAssetCache) {
          $sync.RenderedAssetCache = [Hashtable]::Synchronized(@{})
      }

      $cacheKey = "$(([string]$type).ToLowerInvariant())|$Size"
      if ($sync.RenderedAssetCache.ContainsKey($cacheKey)) {
          return $sync.RenderedAssetCache[$cacheKey]
      }
  }

  # Create the Viewbox and set its size
  $LogoViewbox = New-Object Windows.Controls.Viewbox
  $LogoViewbox.Width = $Size
  $LogoViewbox.Height = $Size

  # Create a Canvas to hold the paths
  $canvas = New-Object Windows.Controls.Canvas
  $canvas.Width = 100
  $canvas.Height = 100

  # Define a scale factor for the content inside the Canvas
  $scaleFactor = $Size / 100

  # Apply a scale transform to the Canvas content
  $scaleTransform = New-Object Windows.Media.ScaleTransform($scaleFactor, $scaleFactor)
  $canvas.LayoutTransform = $scaleTransform

  switch ($type) {
      'logo' {
          $LogoViewbox.Width = $Size
          $LogoViewbox.Height = $Size
          $LogoViewbox.Stretch = [Windows.Media.Stretch]::Uniform
          $canvas.Width = 36
          $canvas.Height = 28
          $canvas.LayoutTransform = [Windows.Media.Transform]::Identity

          $addFacet = {
              param([string]$Data, [string]$Stop0, [string]$Stop1, [string]$Stop2, [double]$X1, [double]$Y1, [double]$X2, [double]$Y2)
              $p = New-Object Windows.Shapes.Path
              $p.Data = [Windows.Media.Geometry]::Parse($Data)
              $brush = New-Object Windows.Media.LinearGradientBrush
              $brush.MappingMode = [Windows.Media.BrushMappingMode]::Absolute
              $brush.StartPoint = [Windows.Point]::new($X1, $Y1)
              $brush.EndPoint = [Windows.Point]::new($X2, $Y2)
              $c0 = [Windows.Media.ColorConverter]::ConvertFromString($Stop0)
              $brush.GradientStops.Add((New-Object Windows.Media.GradientStop($c0, 0.0)))
              if (-not [string]::IsNullOrEmpty($Stop1)) {
                  $c1 = [Windows.Media.ColorConverter]::ConvertFromString($Stop1)
                  $brush.GradientStops.Add((New-Object Windows.Media.GradientStop($c1, 0.5)))
              }
              $c2 = [Windows.Media.ColorConverter]::ConvertFromString($Stop2)
              $brush.GradientStops.Add((New-Object Windows.Media.GradientStop($c2, 1.0)))
              $p.Fill = $brush
              [void]$canvas.Children.Add($p)
          }

          $addShadow = {
              param([string]$Data, [double]$Opacity)
              $p = New-Object Windows.Shapes.Path
              $p.Data = [Windows.Media.Geometry]::Parse($Data)
              $p.Fill = [Windows.Media.SolidColorBrush]::new([Windows.Media.ColorConverter]::ConvertFromString("#0F172A"))
              $p.Opacity = $Opacity
              [void]$canvas.Children.Add($p)
          }

          & $addFacet "M 1.5,3 L 4.0,3 L 11.2,21.2 L 11.2,25 Z" "#3B82F6" "#2563EB" "#1D4ED8" 2 3 11 25
          & $addFacet "M 4.0,3 L 6.3,3 L 13.6,19.6 L 11.2,21.8 Z" "#60A5FA" "" "#2563EB" 4 3 13 21
          & $addFacet "M 16.4,3 L 20.8,3 L 31.6,25 L 26.8,25 Z" "#38BDF8" "#0EA5E9" "#22D3EE" 17 3 31 25
          & $addFacet "M 25.2,16.4 L 27.8,15.4 L 31.6,25 L 29.0,25 Z" "#06B6D4" "" "#67E8F9" 25 15 31.6 25
          & $addShadow "M 8.6,19.6 L 11.2,25 L 11.8,23.9 L 9.4,18.9 Z" 0.34
          & $addFacet "M 9.2,19.8 L 16.4,3 L 18.7,3 L 11.2,21.6 Z" "#0EA5E9" "" "#38BDF8" 10 21 19 3
          & $addFacet "M 11.2,21.6 L 18.7,3 L 20.8,3 L 11.2,25 Z" "#22D3EE" "" "#38BDF8" 11 25 21 3
          & $addShadow "M 22.0,17.2 L 26.5,8.2 L 27.4,10.1 L 23.2,18.4 Z" 0.28
          & $addFacet "M 19.2,25 L 29.2,3 L 31.8,3 L 22.0,22.4 Z" "#0EA5E9" "#38BDF8" "#2563EB" 19 25 32 3
          & $addFacet "M 22.0,22.4 L 31.8,3 L 34.4,3 L 25.6,20.4 L 19.2,25 Z" "#22D3EE" "#38BDF8" "#60A5FA" 21 24 34 3
      }
      'checkmark' {
          $canvas.Width = 512
          $canvas.Height = 512

          $scaleFactor = $Size / 2.54
          $scaleTransform = New-Object Windows.Media.ScaleTransform($scaleFactor, $scaleFactor)
          $canvas.LayoutTransform = $scaleTransform

          # Define the circle path
          $circlePathData = "M 1.27,0 A 1.27,1.27 0 1,0 1.27,2.54 A 1.27,1.27 0 1,0 1.27,0"
          $circlePath = New-Object Windows.Shapes.Path
          $circlePath.Data = [Windows.Media.Geometry]::Parse($circlePathData)
          $circlePath.Fill = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#39ba00")

          # Define the checkmark path
          $checkmarkPathData = "M 0.873 1.89 L 0.41 1.391 A 0.17 0.17 0 0 1 0.418 1.151 A 0.17 0.17 0 0 1 0.658 1.16 L 1.016 1.543 L 1.583 1.013 A 0.17 0.17 0 0 1 1.599 1 L 1.865 0.751 A 0.17 0.17 0 0 1 2.105 0.759 A 0.17 0.17 0 0 1 2.097 0.999 L 1.282 1.759 L 0.999 2.022 L 0.874 1.888 Z"
          $checkmarkPath = New-Object Windows.Shapes.Path
          $checkmarkPath.Data = [Windows.Media.Geometry]::Parse($checkmarkPathData)
          $checkmarkPath.Fill = [Windows.Media.Brushes]::White

          # Add the paths to the Canvas
          $canvas.Children.Add($circlePath) | Out-Null
          $canvas.Children.Add($checkmarkPath) | Out-Null
      }
      'warning' {
          $canvas.Width = 512
          $canvas.Height = 512

          # Define a scale factor for the content inside the Canvas
          $scaleFactor = $Size / 512  # Adjust scaling based on the canvas size
          $scaleTransform = New-Object Windows.Media.ScaleTransform($scaleFactor, $scaleFactor)
          $canvas.LayoutTransform = $scaleTransform

          # Define the circle path
          $circlePathData = "M 256,0 A 256,256 0 1,0 256,512 A 256,256 0 1,0 256,0"
          $circlePath = New-Object Windows.Shapes.Path
          $circlePath.Data = [Windows.Media.Geometry]::Parse($circlePathData)
          $circlePath.Fill = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#f41b43")

          # Define the exclamation mark path
          $exclamationPathData = "M 256 307.2 A 35.89 35.89 0 0 1 220.14 272.74 L 215.41 153.3 A 35.89 35.89 0 0 1 251.27 116 H 260.73 A 35.89 35.89 0 0 1 296.59 153.3 L 291.86 272.74 A 35.89 35.89 0 0 1 256 307.2 Z"
          $exclamationPath = New-Object Windows.Shapes.Path
          $exclamationPath.Data = [Windows.Media.Geometry]::Parse($exclamationPathData)
          $exclamationPath.Fill = [Windows.Media.Brushes]::White

          # Get the bounds of the exclamation mark path
          $exclamationBounds = $exclamationPath.Data.Bounds

          # Calculate the center position for the exclamation mark path
          $exclamationCenterX = ($canvas.Width - $exclamationBounds.Width) / 2 - $exclamationBounds.X
          $exclamationPath.SetValue([Windows.Controls.Canvas]::LeftProperty, $exclamationCenterX)

          # Define the rounded rectangle at the bottom (dot of exclamation mark)
          $roundedRectangle = New-Object Windows.Shapes.Rectangle
          $roundedRectangle.Width = 80
          $roundedRectangle.Height = 80
          $roundedRectangle.RadiusX = 30
          $roundedRectangle.RadiusY = 30
          $roundedRectangle.Fill = [Windows.Media.Brushes]::White

          # Calculate the center position for the rounded rectangle
          $centerX = ($canvas.Width - $roundedRectangle.Width) / 2
          $roundedRectangle.SetValue([Windows.Controls.Canvas]::LeftProperty, $centerX)
          $roundedRectangle.SetValue([Windows.Controls.Canvas]::TopProperty, 324.34)

          # Add the paths to the Canvas
          $canvas.Children.Add($circlePath) | Out-Null
          $canvas.Children.Add($exclamationPath) | Out-Null
          $canvas.Children.Add($roundedRectangle) | Out-Null
      }
      default {
          Write-Host "Invalid type: $type"
      }
  }

  # Add the Canvas to the Viewbox
  $LogoViewbox.Child = $canvas

  if ($render) {
      $renderElement = if ($type -eq 'logo') { $LogoViewbox } else { $canvas }
      $renderWidth   = if ($type -eq 'logo') { [int]$Size } else { [int]$canvas.Width }
      $renderHeight  = if ($type -eq 'logo') { [int]$Size } else { [int]$canvas.Height }

      # Measure and arrange the visual element to ensure proper rendering
      $renderElement.Measure([Windows.Size]::new($renderWidth, $renderHeight))
      $renderElement.Arrange([Windows.Rect]::new(0, 0, $renderWidth, $renderHeight))
      $renderElement.UpdateLayout()

      # Initialize RenderTargetBitmap correctly with dimensions
      $renderTargetBitmap = New-Object Windows.Media.Imaging.RenderTargetBitmap($renderWidth, $renderHeight, 96, 96, [Windows.Media.PixelFormats]::Pbgra32)

      # Render the element to the bitmap
      $renderTargetBitmap.Render($renderElement)

      # Create a BitmapFrame from the RenderTargetBitmap
      $bitmapFrame = [Windows.Media.Imaging.BitmapFrame]::Create($renderTargetBitmap)

      # Create a PngBitmapEncoder and add the frame
      $bitmapEncoder = [Windows.Media.Imaging.PngBitmapEncoder]::new()
      $bitmapEncoder.Frames.Add($bitmapFrame)

      # Save to a memory stream
      $imageStream = New-Object System.IO.MemoryStream
      $bitmapEncoder.Save($imageStream)
      $imageStream.Position = 0

      # Load the stream into a BitmapImage
      $bitmapImage = [Windows.Media.Imaging.BitmapImage]::new()
      $bitmapImage.BeginInit()
      $bitmapImage.StreamSource = $imageStream
      $bitmapImage.CacheOption = [Windows.Media.Imaging.BitmapCacheOption]::OnLoad
      $bitmapImage.EndInit()
      if ($bitmapImage.CanFreeze) {
          $bitmapImage.Freeze()
      }

      if ($null -ne $sync -and $sync.ContainsKey("RenderedAssetCache")) {
          $sync.RenderedAssetCache[$cacheKey] = $bitmapImage
      }

      return $bitmapImage
  } else {
      return $LogoViewbox
  }
}
