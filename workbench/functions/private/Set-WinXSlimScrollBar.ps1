function Set-WinXSlimScrollBar {
    <#
    .SYNOPSIS
        Applies WinX Utility's 6px minimalist Slim ScrollBar style and theme brushes
        to standalone dialog ScrollViewers (such as About WinX Utility and Message boxes).
    #>
    param(
        [Parameter(Mandatory = $true)]
        $ScrollViewer,

        [Parameter(Mandatory = $false)]
        $Window = $null
    )

    if ($null -eq $ScrollViewer) { return }

    try {
        $syncVar = Get-Variable -Name sync -ErrorAction SilentlyContinue
        $formRes = if ($null -ne $syncVar -and $null -ne $syncVar.Value -and $syncVar.Value.Form -and $syncVar.Value.Form.Resources) {
            $syncVar.Value.Form.Resources
        } else {
            $null
        }
        $sbType = [System.Windows.Controls.Primitives.ScrollBar]

        if ($null -eq $ScrollViewer.Resources) {
            $ScrollViewer.Resources = New-Object System.Windows.ResourceDictionary
        }

        $targets = if ($null -ne $Window) {
            if ($null -eq $Window.Resources) {
                $Window.Resources = New-Object System.Windows.ResourceDictionary
            }
            @($ScrollViewer.Resources, $Window.Resources)
        } else {
            @($ScrollViewer.Resources)
        }

        $brushDefaults = @{
            'ScrollBarBackgroundColor' = '#27272A'
            'ScrollBarHoverColor'      = '#52525B'
            'ScrollBarDraggingColor'   = '#71717A'
        }

        foreach ($targetRes in $targets) {
            foreach ($key in $brushDefaults.Keys) {
                if ($formRes -and $formRes.Contains($key) -and $null -ne $formRes[$key]) {
                    $targetRes[$key] = $formRes[$key]
                } elseif (-not $targetRes.Contains($key)) {
                    $targetRes[$key] = [Windows.Media.SolidColorBrush]::new(
                        [Windows.Media.ColorConverter]::ConvertFromString($brushDefaults[$key])
                    )
                }
            }

            if ($formRes -and $formRes.Contains('ScrollThumbs') -and $null -ne $formRes['ScrollThumbs']) {
                $targetRes['ScrollThumbs'] = $formRes['ScrollThumbs']
            }

            if ($formRes -and $formRes.Contains($sbType) -and $null -ne $formRes[$sbType]) {
                $targetRes[$sbType] = $formRes[$sbType]
            }
        }

        $hasCopiedStyle = ($formRes -and $formRes.Contains($sbType) -and $null -ne $formRes[$sbType])
        if (-not $hasCopiedStyle) {
            $slimDictXaml = @'
<ResourceDictionary xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
                    xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml">
    <Style x:Key="ScrollThumbs" TargetType="{x:Type Thumb}">
        <Setter Property="Template">
            <Setter.Value>
                <ControlTemplate TargetType="{x:Type Thumb}">
                    <Grid Name="Grid">
                        <Rectangle HorizontalAlignment="Stretch" VerticalAlignment="Stretch" Width="Auto" Height="Auto" Fill="Transparent"/>
                        <Border Name="Rectangle1" CornerRadius="3" HorizontalAlignment="Stretch" VerticalAlignment="Stretch" Width="Auto" Height="Auto" Background="{TemplateBinding Background}"/>
                    </Grid>
                    <ControlTemplate.Triggers>
                        <Trigger Property="Tag" Value="Horizontal">
                            <Setter TargetName="Rectangle1" Property="Width" Value="Auto"/>
                            <Setter TargetName="Rectangle1" Property="Height" Value="5"/>
                        </Trigger>
                    </ControlTemplate.Triggers>
                </ControlTemplate>
            </Setter.Value>
        </Setter>
    </Style>
    <Style x:Key="{x:Type ScrollBar}" TargetType="{x:Type ScrollBar}">
        <Setter Property="Stylus.IsFlicksEnabled" Value="false"/>
        <Setter Property="Foreground" Value="{DynamicResource ScrollBarBackgroundColor}"/>
        <Setter Property="Background" Value="Transparent"/>
        <Setter Property="Width" Value="6"/>
        <Setter Property="MinWidth" Value="0"/>
        <Setter Property="MinHeight" Value="0"/>
        <Setter Property="Template">
            <Setter.Value>
                <ControlTemplate TargetType="{x:Type ScrollBar}">
                    <Grid Name="GridRoot" Width="5" Background="{TemplateBinding Background}">
                        <Grid.RowDefinitions>
                            <RowDefinition Height="0.00001*"/>
                        </Grid.RowDefinitions>
                        <Track Name="PART_Track" Grid.Row="0" IsDirectionReversed="true" Focusable="false">
                            <Track.Thumb>
                                <Thumb Name="Thumb" Background="{TemplateBinding Foreground}" Style="{StaticResource ScrollThumbs}"/>
                            </Track.Thumb>
                            <Track.IncreaseRepeatButton>
                                <RepeatButton Name="PageUp" Command="ScrollBar.PageDownCommand" Opacity="0" Focusable="false"/>
                            </Track.IncreaseRepeatButton>
                            <Track.DecreaseRepeatButton>
                                <RepeatButton Name="PageDown" Command="ScrollBar.PageUpCommand" Opacity="0" Focusable="false"/>
                            </Track.DecreaseRepeatButton>
                        </Track>
                    </Grid>
                    <ControlTemplate.Triggers>
                        <Trigger SourceName="Thumb" Property="IsMouseOver" Value="true">
                            <Setter Value="{DynamicResource ScrollBarHoverColor}" TargetName="Thumb" Property="Background"/>
                        </Trigger>
                        <Trigger SourceName="Thumb" Property="IsDragging" Value="true">
                            <Setter Value="{DynamicResource ScrollBarDraggingColor}" TargetName="Thumb" Property="Background"/>
                        </Trigger>
                        <Trigger Property="IsEnabled" Value="false">
                            <Setter TargetName="Thumb" Property="Visibility" Value="Collapsed"/>
                        </Trigger>
                        <Trigger Property="Orientation" Value="Horizontal">
                            <Setter TargetName="GridRoot" Property="LayoutTransform">
                                <Setter.Value>
                                    <RotateTransform Angle="-90"/>
                                </Setter.Value>
                            </Setter>
                            <Setter TargetName="PART_Track" Property="LayoutTransform">
                                <Setter.Value>
                                    <RotateTransform Angle="-90"/>
                                </Setter.Value>
                            </Setter>
                            <Setter Property="Width" Value="Auto"/>
                            <Setter Property="Height" Value="6"/>
                            <Setter TargetName="Thumb" Property="Tag" Value="Horizontal"/>
                            <Setter TargetName="PageDown" Property="Command" Value="ScrollBar.PageLeftCommand"/>
                            <Setter TargetName="PageUp" Property="Command" Value="ScrollBar.PageRightCommand"/>
                        </Trigger>
                    </ControlTemplate.Triggers>
                </ControlTemplate>
            </Setter.Value>
        </Setter>
    </Style>
</ResourceDictionary>
'@
            $parsedDict = [Windows.Markup.XamlReader]::Parse($slimDictXaml)
            if ($null -ne $parsedDict) {
                $ScrollViewer.Resources.MergedDictionaries.Add($parsedDict)
                if ($null -ne $Window) {
                    $Window.Resources.MergedDictionaries.Add($parsedDict)
                }
            }
        }
    } catch { }
}
