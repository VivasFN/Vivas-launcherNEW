# VivasLauncher.ps1
# Vivas Launcher - Windows PowerShell 5.1 / PowerShell 7
# No admin rights required.
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

[System.Windows.Forms.Application]::EnableVisualStyles()

$Base = Split-Path -Parent $MyInvocation.MyCommand.Path
$Title = "Vivas Launcher"
$LauncherVersion = "1.1.0"

# Update source on GitHub.
# version.json in the repository must have the same version as $LauncherVersion.
$RepoRaw = "https://raw.githubusercontent.com/VivasFN/Vivas-launcherNEW/main"
$VersionUrl = "$RepoRaw/version.json"
$UpdateFiles = @(
    "VivasLauncher.ps1",
    "Run Vivas Launcher.bat",
    "vivas_card.png",
    "fortnite_card.png",
    "emote_card.png",
    "README.txt"
)

function C([int]$r,[int]$g,[int]$b,[int]$a=255) {
    return [System.Drawing.Color]::FromArgb($a,$r,$g,$b)
}

function RoundRectPath($rect, [int]$radius) {
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = $radius * 2
    $p.AddArc($rect.X, $rect.Y, $d, $d, 180, 90)
    $p.AddArc($rect.Right-$d, $rect.Y, $d, $d, 270, 90)
    $p.AddArc($rect.Right-$d, $rect.Bottom-$d, $d, $d, 0, 90)
    $p.AddArc($rect.X, $rect.Bottom-$d, $d, $d, 90, 90)
    $p.CloseFigure()
    return $p
}

function Make-Image($name) {
    $p = Join-Path $Base $name
    if (Test-Path $p) { return [System.Drawing.Image]::FromFile($p) }
    return $null
}

function Draw-GlassCard($g, [int]$x, [int]$y, [int]$w, [int]$h, [int]$radius = 22) {
    $r = New-Object System.Drawing.Rectangle($x,$y,$w,$h)
    $path = RoundRectPath $r $radius
    $glass = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
        $r, (C 150 210 246 95), (C 220 242 255 135), 90
    )
    $pen = New-Object System.Drawing.Pen((C 220 245 255 145),1)
    $g.FillPath($glass,$path)
    $g.DrawPath($pen,$path)
    $pen.Dispose(); $glass.Dispose(); $path.Dispose()
}

# ---------- Vivas Settings (saved to the game GameUserSettings.ini) ----------

$SettingsPath = Join-Path $Base "vivas_settings.json"
$GameSettings = @{
    Potato = $false
    StretchX = 1920
    StretchY = 1080
}

function Load-LauncherSettings {
    if (-not (Test-Path $SettingsPath)) { return }
    try {
        $data = Get-Content -Path $SettingsPath -Raw | ConvertFrom-Json
        if ($null -ne $data.Potato) { $GameSettings.Potato = [bool]$data.Potato }
        if ($null -ne $data.StretchX) {
            $x = [int]$data.StretchX
            if ($x -ge 1440 -and $x -le 1920) { $GameSettings.StretchX = $x }
        }
    } catch { }
}

function Save-LauncherSettings {
    try {
        $json = @{
            Potato = $GameSettings.Potato
            StretchX = $GameSettings.StretchX
            StretchY = $GameSettings.StretchY
        } | ConvertTo-Json
        [System.IO.File]::WriteAllText($SettingsPath, $json, (New-Object System.Text.UTF8Encoding($false)))
    } catch { }
}

function Get-StretchText([int]$x) {
    if ($x -eq 1920) { return "1920 x 1080  -  16:9 native" }
    if ($x -eq 1440) { return "1440 x 1080  -  4:3 max stretch" }
    $ratio = [Math]::Round($x / 1080.0, 2)
    return ("{0} x 1080  -  {1}:1 stretched" -f $x, $ratio)
}

function Find-GameConfigs {
    $paths = New-Object System.Collections.Generic.List[string]
    $candidates = @(
        (Join-Path $Base "FortniteGame\Saved\Config\WindowsClient\GameUserSettings.ini"),
        (Join-Path $Base "FortniteGame\Saved\Config\WindowsNoEditor\GameUserSettings.ini"),
        (Join-Path $Base "Modded-Game\FortniteGame\Saved\Config\WindowsClient\GameUserSettings.ini"),
        (Join-Path $Base "Modded-Game\FortniteGame\Saved\Config\WindowsNoEditor\GameUserSettings.ini"),
        (Join-Path $env:LOCALAPPDATA "FortniteGame\Saved\Config\WindowsClient\GameUserSettings.ini"),
        (Join-Path $env:LOCALAPPDATA "FortniteGame\Saved\Config\WindowsNoEditor\GameUserSettings.ini")
    )
    foreach ($c in $candidates) {
        if ((Test-Path $c) -and -not ($paths.Contains($c))) { $paths.Add($c) }
    }
    # Also look inside the Modded-Game folder in case the game is installed there.
    $modded = Join-Path $Base "Modded-Game"
    if (Test-Path $modded) {
        try {
            $found = Get-ChildItem -Path $modded -Filter "GameUserSettings.ini" -Recurse -File -ErrorAction SilentlyContinue
            foreach ($f in $found) {
                if (-not ($paths.Contains($f.FullName))) { $paths.Add($f.FullName) }
            }
        } catch { }
    }
    if ($paths.Count -eq 0 -and $env:LOCALAPPDATA) {
        # Create the default config so the settings still apply on the next launch.
        $default = Join-Path $env:LOCALAPPDATA "FortniteGame\Saved\Config\WindowsClient\GameUserSettings.ini"
        try {
            $dir = Split-Path -Parent $default
            if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
            if (-not (Test-Path $default)) {
                [System.IO.File]::WriteAllText($default, "[/Script/Engine.GameUserSettings]`r`n[ScalabilityGroups]`r`n", (New-Object System.Text.UTF8Encoding($false)))
            }
            $paths.Add($default)
        } catch { }
    }
    return $paths
}

function Set-IniValues {
    param([string]$Path, [System.Collections.IDictionary]$Sections)
    $lines = New-Object System.Collections.Generic.List[string]
    if (Test-Path $Path) {
        $raw = [System.IO.File]::ReadAllLines($Path)
        foreach ($l in $raw) { $lines.Add($l) }
    }
    foreach ($section in $Sections.Keys) {
        $wanted = $Sections[$section]
        $header = "[$section]"
        $start = -1
        for ($i = 0; $i -lt $lines.Count; $i++) {
            if ($lines[$i].Trim() -ieq $header) { $start = $i; break }
        }
        if ($start -lt 0) {
            $lines.Add($header)
            $start = $lines.Count - 1
        }
        $end = $lines.Count
        for ($i = $start + 1; $i -lt $lines.Count; $i++) {
            $t = $lines[$i].Trim()
            if ($t.StartsWith("[") -and $t.EndsWith("]")) { $end = $i; break }
        }
        foreach ($key in $wanted.Keys) {
            $val = [string]$wanted[$key]
            $found = -1
            for ($i = $start + 1; $i -lt $end; $i++) {
                $t = $lines[$i]
                $eq = $t.IndexOf("=")
                if ($eq -gt 0 -and $t.Substring(0, $eq).Trim() -ieq $key) { $found = $i; break }
            }
            if ($found -ge 0) {
                $lines[$found] = "$key=$val"
            } else {
                $lines.Insert($end, "$key=$val")
                $end++
            }
        }
    }
    [System.IO.File]::WriteAllLines($Path, $lines.ToArray(), (New-Object System.Text.UTF8Encoding($false)))
}

function Apply-GameSettings {
    $configs = Find-GameConfigs
    $applied = 0
    $potato = [bool]$GameSettings.Potato
    $sx = [int]$GameSettings.StretchX
    $sy = [int]$GameSettings.StretchY
    $quality = if ($potato) { 0 } else { 3 }

    foreach ($cfg in $configs) {
        try {
            $engine = [ordered]@{}
            # Stretch resolution
            $engine["ResolutionSizeX"] = $sx
            $engine["ResolutionSizeY"] = $sy
            $engine["LastUserConfirmedResolutionSizeX"] = $sx
            $engine["LastUserConfirmedResolutionSizeY"] = $sy
            $engine["FullscreenMode"] = 0
            $engine["LastConfirmedFullscreenMode"] = 0
            $engine["PreferredFullscreenMode"] = 0
            $engine["bUseVSync"] = if ($potato) { "False" } else { "True" }

            # Graphics quality
            $groups = [ordered]@{}
            $groups["sg.ResolutionQuality"] = if ($potato) { "50.000000" } else { "100.000000" }
            $groups["sg.ViewDistanceQuality"] = $quality
            $groups["sg.AntiAliasingQuality"] = $quality
            $groups["sg.ShadowQuality"] = $quality
            $groups["sg.PostProcessQuality"] = $quality
            $groups["sg.TextureQuality"] = $quality
            $groups["sg.EffectsQuality"] = $quality
            $groups["sg.FoliageQuality"] = $quality
            $groups["sg.ShadingQuality"] = $quality

            $sections = [ordered]@{
                "/Script/Engine.GameUserSettings" = $engine
                "ScalabilityGroups" = $groups
            }
            Set-IniValues -Path $cfg -Sections $sections
            $applied++
        } catch { }
    }
    return $applied
}

# ---------- Launcher state ----------

Load-LauncherSettings
$script:potatoOn = [bool]$GameSettings.Potato
$script:stretchX = [int]$GameSettings.StretchX
$script:tab = "Home"
$script:settingsMsg = "Change a setting above. Vivas Launcher writes it to the game config."
$script:updatePopupOpen = $false
$script:updateInstalled = $false
$script:updateTask = $null
$script:updateTimer = $null
$script:updateCheckStart = Get-Date
$script:updDlg = $null

# ---------- Window ----------

$form = New-Object System.Windows.Forms.Form
$form.Text = "$Title v$LauncherVersion"
$form.ClientSize = New-Object System.Drawing.Size(900,724)
$form.StartPosition = "CenterScreen"
$form.FormBorderStyle = "FixedSingle"
$form.MaximizeBox = $false
$form.MinimizeBox = $true
$form.BackColor = C 12 44 82
$form.Font = New-Object System.Drawing.Font("Segoe UI",10)

$canvas = New-Object System.Windows.Forms.Panel
$canvas.Dock = "Fill"
$canvas.BackColor = C 18 57 108
$form.Controls.Add($canvas)

# State
$selected = "Vivas"
$launchBusy = $false

# Images
$vivasImg = Make-Image "vivas_card.png"
$fortniteImg = Make-Image "fortnite_card.png"
$emoteImg = Make-Image "emote_card.png"

$canvas.Add_Paint({
    param($sender,$e)
    $g = $e.Graphics
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit

    # Full background gradient
    $rect = $canvas.ClientRectangle
    $brush = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
        $rect, (C 5 18 34), (C 92 174 225), 90
    )
    $g.FillRectangle($brush,$rect)
    $brush.Dispose()

    $titleFont = New-Object System.Drawing.Font("Segoe UI",25,[System.Drawing.FontStyle]::Bold)
    $small = New-Object System.Drawing.Font("Consolas",10)

    if ($script:tab -eq "Home") {
        # Title
        $g.DrawString("Chapter 2 Season 4",$titleFont,[System.Drawing.Brushes]::White,51,48)
        $g.DrawString("Vivas  -  Community modded Fortnite  -  v$LauncherVersion",$small,[System.Drawing.Brushes]::White,52,116)
        $g.DrawString("Not affiliated with Epic Games. Fortnite",$small,[System.Drawing.Brushes]::White,52,134)
        $g.DrawString("is a trademark of Epic Games, Inc.",$small,[System.Drawing.Brushes]::White,52,152)

        # Bottom information cards
        $cardFont = New-Object System.Drawing.Font("Segoe UI",10,[System.Drawing.FontStyle]::Bold)
        $bodyFont = New-Object System.Drawing.Font("Consolas",9)
        $cards = @(
            @{X=25; W=252; Head="FOUNDATION"; Lines=@("- Basic package","- Includes a marketing","  analysis, strategy","  and basic dashboard")},
            @{X=314; W=253; Head="SOLUTION"; Lines=@("- Targeted package","- Assistance in solving","  specific issues and","  pain points")},
            @{X=615; W=254; Head="DIGIT-ALL"; Lines=@("- Full package","- Includes an analysis,","  strategy, complete","  dashboard and social","  media management for","  6 months")}
        )
        foreach($c in $cards) {
            Draw-GlassCard $g $c.X 506 $c.W 198 22
            $g.DrawString($c.Head,$cardFont,[System.Drawing.Brushes]::White,$c.X+24,542)
            $y=581
            foreach($line in $c.Lines) {
                $g.DrawString($line,$bodyFont,[System.Drawing.Brushes]::White,$c.X+34,$y)
                $y += 17
            }
        }
        $cardFont.Dispose(); $bodyFont.Dispose()
    } else {
        # Vivas Settings tab
        $g.DrawString("Vivas Settings",$titleFont,[System.Drawing.Brushes]::White,51,48)
        $g.DrawString("Potato graphics and in-game stretch resolution. Saved to the game config.",$small,[System.Drawing.Brushes]::White,52,116)

        $cardFont = New-Object System.Drawing.Font("Segoe UI",13,[System.Drawing.FontStyle]::Bold)
        $bodyFont = New-Object System.Drawing.Font("Consolas",9)
        $valueFont = New-Object System.Drawing.Font("Segoe UI",16,[System.Drawing.FontStyle]::Bold)
        $hintFont = New-Object System.Drawing.Font("Consolas",8)

        # Potato graphics card
        Draw-GlassCard $g 60 200 780 118 18
        $g.DrawString("Potato Graphics",$cardFont,[System.Drawing.Brushes]::White,92,216)
        $g.DrawString("Lowers every graphics quality option to the lowest preset (0)",$bodyFont,[System.Drawing.Brushes]::White,94,254)
        $g.DrawString("and sets resolution quality to 50 percent. Use it for more FPS.",$bodyFont,[System.Drawing.Brushes]::White,94,270)
        $potatoText = if ($script:potatoOn) { "Current: ON  -  potato graphics" } else { "Current: OFF  -  normal graphics" }
        $g.DrawString($potatoText,$bodyFont,[System.Drawing.Brushes]::White,94,290)

        # Stretch resolution card
        Draw-GlassCard $g 60 336 780 236 18
        $g.DrawString("In-Game Stretch Resolution",$cardFont,[System.Drawing.Brushes]::White,92,352)
        $g.DrawString("Drag the slider to set the game width. The height stays at 1080.",$bodyFont,[System.Drawing.Brushes]::White,94,386)

        $sf = New-Object System.Drawing.StringFormat
        $sf.Alignment = "Center"; $sf.LineAlignment = "Center"
        $valueRect = New-Object System.Drawing.RectangleF(60,466,780,32)
        $g.DrawString((Get-StretchText $script:stretchX),$valueFont,[System.Drawing.Brushes]::White,$valueRect,$sf)
        $sf.Dispose()
        $g.DrawString("1440 x 1080 = 4:3 max stretch",$hintFont,[System.Drawing.Brushes]::White,118,522)
        $g.DrawString("1920 x 1080 = 16:9 native",$hintFont,[System.Drawing.Brushes]::White,650,522)

        # Message line
        $msgFont = New-Object System.Drawing.Font("Segoe UI",10,[System.Drawing.FontStyle]::Bold)
        $sf2 = New-Object System.Drawing.StringFormat
        $sf2.Alignment = "Center"; $sf2.LineAlignment = "Center"
        $msgRect = New-Object System.Drawing.RectangleF(60,596,780,48)
        $g.DrawString($script:settingsMsg,$msgFont,[System.Drawing.Brushes]::White,$msgRect,$sf2)
        $sf2.Dispose(); $msgFont.Dispose()

        $cardFont.Dispose(); $bodyFont.Dispose(); $valueFont.Dispose(); $hintFont.Dispose()
    }
    $titleFont.Dispose(); $small.Dispose()
})

function Add-RoundedButton {
    param(
        [string]$Text,
        [int]$X,[int]$Y,[int]$W,[int]$H,
        [scriptblock]$Click
    )
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $Text
    $b.Location = New-Object System.Drawing.Point($X,$Y)
    $b.Size = New-Object System.Drawing.Size($W,$H)
    $b.FlatStyle = "Flat"
    $b.FlatAppearance.BorderSize = 0
    $b.BackColor = [System.Drawing.Color]::Transparent
    $b.ForeColor = [System.Drawing.Color]::White
    $b.Font = New-Object System.Drawing.Font("Segoe UI",10,[System.Drawing.FontStyle]::Bold)
    $b.Cursor = [System.Windows.Forms.Cursors]::Hand
    $b.UseVisualStyleBackColor = $false
    $b.Add_Paint({
        param($s,$e)
        $e.Graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $r = New-Object System.Drawing.Rectangle(0,0,$s.Width-1,$s.Height-1)
        $path = RoundRectPath $r 13
        $top = C 2 28 58
        $bottom = if($s.Tag -eq "hover"){ C 96 182 238 } else { C 36 115 191 }
        $br = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
            $r,$top,$bottom,90
        )
        $e.Graphics.FillPath($br,$path)
        $e.Graphics.DrawPath((New-Object System.Drawing.Pen((C 225 245 255),1)),$path)
        $br.Dispose(); $path.Dispose()
        $sf = New-Object System.Drawing.StringFormat
        $sf.Alignment = "Center"; $sf.LineAlignment = "Center"
        $e.Graphics.DrawString($s.Text,$s.Font,[System.Drawing.Brushes]::White,$r,$sf)
        $sf.Dispose()
    })
    $b.Add_MouseEnter({ $this.Tag="hover"; $this.Invalidate() })
    $b.Add_MouseLeave({ $this.Tag="normal"; $this.Invalidate() })
    $b.Add_Click($Click)
    $canvas.Controls.Add($b)
    return $b
}

# Tabs
$homeTab = Add-RoundedButton -Text "Home" -X 630 -Y 56 -W 100 -H 40 -Click { Set-Tab "Home" }
$settingsTab = Add-RoundedButton -Text "Vivas Settings" -X 742 -Y 56 -W 138 -H 40 -Click { Set-Tab "Settings" }

# Three selectable cards
$vivas = New-Object System.Windows.Forms.Button
$vivas.Location = New-Object System.Drawing.Point(63,192)
$vivas.Size = New-Object System.Drawing.Size(288,177)
$vivas.FlatStyle = "Flat"; $vivas.FlatAppearance.BorderSize=0
$vivas.BackColor = C 55 170 240
$vivas.ForeColor = [System.Drawing.Color]::White
$vivas.Text = ""
$vivas.Cursor = [System.Windows.Forms.Cursors]::Hand
$vivas.Tag = "selected"
$vivas.Add_Click({
    $script:selected = "Vivas"
    $status.Text = "Selected: Vivas"
    $status.ForeColor = [System.Drawing.Color]::White
})
$canvas.Controls.Add($vivas)

$fort = New-Object System.Windows.Forms.Button
$fort.Location = New-Object System.Drawing.Point(408,192)
$fort.Size = New-Object System.Drawing.Size(289,178)
$fort.FlatStyle = "Flat"; $fort.FlatAppearance.BorderSize=0
$fort.Text = ""
$fort.Cursor = [System.Windows.Forms.Cursors]::Hand
$canvas.Controls.Add($fort)

$emote = New-Object System.Windows.Forms.Button
$emote.Location = New-Object System.Drawing.Point(716,181)
$emote.Size = New-Object System.Drawing.Size(163,198)
$emote.FlatStyle = "Flat"; $emote.FlatAppearance.BorderSize=0
$emote.Text = ""
$emote.Cursor = [System.Windows.Forms.Cursors]::Hand
$canvas.Controls.Add($emote)

# Draw images on cards
foreach($pair in @(@($vivas,$vivasImg),@($fort,$fortniteImg),@($emote,$emoteImg))) {
    $btn=$pair[0]; $im=$pair[1]
    if($im) {
        $btn.BackgroundImage = $im
        $btn.BackgroundImageLayout = "Stretch"
    }
}

$fort.Add_Click({$script:selected="Fortnite"; $status.Text="Selected: Fortnite"; $status.ForeColor = [System.Drawing.Color]::White})
$emote.Add_Click({$script:selected="Emote"; $status.Text="Selected: Emote"; $status.ForeColor = [System.Drawing.Color]::White})

# White selection dot
$dot = New-Object System.Windows.Forms.Label
$dot.Location = New-Object System.Drawing.Point(366,267)
$dot.Size = New-Object System.Drawing.Size(29,29)
$dot.BackColor = [System.Drawing.Color]::White
$dot.Text = ""
$canvas.Controls.Add($dot)

# Status text
$status = New-Object System.Windows.Forms.Label
$status.Location = New-Object System.Drawing.Point(50,468)
$status.Size = New-Object System.Drawing.Size(800,30)
$status.TextAlign = "MiddleCenter"
$status.Text = "Ready"
$status.ForeColor = [System.Drawing.Color]::White
$status.BackColor = [System.Drawing.Color]::Transparent
$status.Font = New-Object System.Drawing.Font("Segoe UI",10,[System.Drawing.FontStyle]::Bold)
$canvas.Controls.Add($status)

# Launch button
$launch = Add-RoundedButton -Text "Launch" -X 133 -Y 410 -W 650 -H 56 -Click {
    if($script:launchBusy){ return }
    $script:launchBusy = $true
    # Apply Vivas Settings on every launch because the game can reset its config file.
    try { Apply-GameSettings | Out-Null } catch { }
    $status.Text = "Searching for files"
    $launch.Text = "Searching for files"
    $status.ForeColor = [System.Drawing.Color]::White
    $launch.Enabled = $false

    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = 5000
    $timer.Add_Tick({
        $this.Stop()
        $this.Dispose()

        # Change these if your modded Fortnite executable has a different name.
        $candidates = @(
            (Join-Path $Base "FortniteClient-Win64-Shipping.exe"),
            (Join-Path $Base "VivasFortnite.exe"),
            (Join-Path $Base "Fortnite.exe")
        )
        $exe = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1

        if($exe) {
            try {
                Start-Process -FilePath $exe -WorkingDirectory (Split-Path $exe)
                $status.Text = "Launching $selected"
                $launch.Text = "Launching $selected"
                $status.ForeColor = [System.Drawing.Color]::White
            } catch {
                $status.Text = "Could not launch the game"
                $launch.Text = "Launch"
                $status.ForeColor = C 255 180 180
            }
        } else {
            $status.Text = "Files could not be verified"
            $launch.Text = "Launch"
            $status.ForeColor = C 255 230 170
        }

        $script:launchBusy = $false
        $launch.Enabled = $true
    })
    $timer.Start()
}

# ---------- Vivas Settings tab controls ----------

$potatoToggle = New-Object System.Windows.Forms.Button
$potatoToggle.Location = New-Object System.Drawing.Point(718, 238)
$potatoToggle.Size = New-Object System.Drawing.Size(104, 44)
$potatoToggle.FlatStyle = "Flat"
$potatoToggle.FlatAppearance.BorderSize = 0
$potatoToggle.BackColor = [System.Drawing.Color]::Transparent
$potatoToggle.ForeColor = [System.Drawing.Color]::White
$potatoToggle.Text = ""
$potatoToggle.Cursor = [System.Windows.Forms.Cursors]::Hand
$potatoToggle.TabStop = $false
$potatoToggle.Visible = $false
$potatoToggle.Add_Paint({
    param($s,$e)
    $e.Graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $on = [bool]$script:potatoOn
    $track = New-Object System.Drawing.Rectangle(2,4,$s.Width-5,$s.Height-9)
    $path = RoundRectPath $track ([int]($track.Height/2))
    $trackColor = if ($on) { C 52 199 89 } else { C 110 130 150 }
    $tb = New-Object System.Drawing.SolidBrush($trackColor)
    $e.Graphics.FillPath($tb,$path)
    $tb.Dispose(); $path.Dispose()
    $d = $track.Height - 6
    $kx = if ($on) { $track.Right - $d - 3 } else { $track.X + 3 }
    $kb = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::White)
    $e.Graphics.FillEllipse($kb, $kx, $track.Y + 3, $d, $d)
    $kb.Dispose()
    $tf = New-Object System.Drawing.Font("Segoe UI",8,[System.Drawing.FontStyle]::Bold)
    $sf = New-Object System.Drawing.StringFormat
    $sf.Alignment = "Center"; $sf.LineAlignment = "Center"
    $txt = if ($on) { "ON" } else { "OFF" }
    $halfW = [int]($track.Width/2)
    if ($on) { $tr = New-Object System.Drawing.Rectangle($track.X, $track.Y, $halfW, $track.Height) }
    else { $tr = New-Object System.Drawing.Rectangle($track.X + $halfW, $track.Y, $halfW, $track.Height) }
    $e.Graphics.DrawString($txt,$tf,[System.Drawing.Brushes]::White,$tr,$sf)
    $tf.Dispose(); $sf.Dispose()
})
$potatoToggle.Add_Click({
    $script:potatoOn = -not $script:potatoOn
    $GameSettings.Potato = [bool]$script:potatoOn
    Save-LauncherSettings
    $count = 0
    try { $count = Apply-GameSettings } catch { }
    if ($count -gt 0) {
        if ($script:potatoOn) {
            $script:settingsMsg = "Potato graphics turned ON. Saved to the game config. Press Launch to apply it in game."
        } else {
            $script:settingsMsg = "Potato graphics turned OFF. Graphics set back to normal. Press Launch to apply it in game."
        }
    } else {
        $script:settingsMsg = "Potato graphics changed, but the game config file could not be written."
    }
    $potatoToggle.Invalidate()
    $canvas.Invalidate()
})
$canvas.Controls.Add($potatoToggle)

$stretchBar = New-Object System.Windows.Forms.TrackBar
$stretchBar.Location = New-Object System.Drawing.Point(120, 410)
$stretchBar.Size = New-Object System.Drawing.Size(660, 45)
$stretchBar.AutoSize = $false
$stretchBar.Minimum = 1440
$stretchBar.Maximum = 1920
$stretchBar.SmallChange = 8
$stretchBar.LargeChange = 32
$stretchBar.TickFrequency = 48
$stretchBar.TickStyle = [System.Windows.Forms.TickStyle]::BottomRight
$stretchBar.BackColor = C 22 74 132
$stretchBar.Value = [int]$script:stretchX
$stretchBar.Visible = $false
$stretchBar.Add_ValueChanged({
    $v = $this.Value
    $snap = [int]([Math]::Round($v / 8.0) * 8)
    if ($snap -lt 1440) { $snap = 1440 }
    if ($snap -gt 1920) { $snap = 1920 }
    if ($snap -ne $v) { $this.Value = $snap; return }
    if ($script:stretchX -ne $snap) {
        $script:stretchX = $snap
        $GameSettings.StretchX = $snap
        Save-LauncherSettings
        $count = 0
        try { $count = Apply-GameSettings } catch { }
        if ($count -gt 0) {
            $script:settingsMsg = "Stretch resolution saved to the game config. Press Launch to apply it in game."
        } else {
            $script:settingsMsg = "Stretch resolution changed, but the game config file could not be written."
        }
        $canvas.Invalidate()
    }
})
$canvas.Controls.Add($stretchBar)

function Set-Tab([string]$name) {
    $script:tab = $name
    $isHome = ($name -eq "Home")
    foreach ($c in @($vivas,$fort,$emote,$dot,$status,$launch)) { $c.Visible = $isHome }
    foreach ($c in @($potatoToggle,$stretchBar)) { $c.Visible = -not $isHome }
    $canvas.Invalidate()
}

Set-Tab "Home"

# ---------- Update check and update popup ----------

function Show-UpdatePopup($info) {
    if ($script:updatePopupOpen) { return }
    $script:updatePopupOpen = $true
    $script:updateInstalled = $false
    $script:updInfo = $info

    $dlg = New-Object System.Windows.Forms.Form
    $dlg.Text = "Vivas Launcher Update"
    $dlg.ClientSize = New-Object System.Drawing.Size(540, 380)
    $dlg.StartPosition = "CenterParent"
    $dlg.FormBorderStyle = "FixedDialog"
    $dlg.MaximizeBox = $false
    $dlg.MinimizeBox = $false
    $dlg.BackColor = C 10 36 68
    $dlg.ForeColor = [System.Drawing.Color]::White
    $dlg.Font = New-Object System.Drawing.Font("Segoe UI",10)
    $dlg.TopMost = $true

    $head = New-Object System.Windows.Forms.Label
    $head.Text = "A new version of Vivas Launcher is available!"
    $head.Font = New-Object System.Drawing.Font("Segoe UI",12,[System.Drawing.FontStyle]::Bold)
    $head.ForeColor = [System.Drawing.Color]::White
    $head.BackColor = [System.Drawing.Color]::Transparent
    $head.Location = New-Object System.Drawing.Point(28, 24)
    $head.Size = New-Object System.Drawing.Size(490, 52)
    $dlg.Controls.Add($head)

    $ver = New-Object System.Windows.Forms.Label
    $ver.Text = "Your version: $LauncherVersion      New version: $($info.version)"
    $ver.ForeColor = C 190 225 255
    $ver.BackColor = [System.Drawing.Color]::Transparent
    $ver.Location = New-Object System.Drawing.Point(28, 82)
    $ver.Size = New-Object System.Drawing.Size(490, 24)
    $dlg.Controls.Add($ver)

    $notes = ""
    if ($info.notes) { $notes = [string]$info.notes }
    $notesLbl = New-Object System.Windows.Forms.Label
    $notesLbl.Text = "What's new:`r`n$notes"
    $notesLbl.ForeColor = [System.Drawing.Color]::White
    $notesLbl.BackColor = [System.Drawing.Color]::Transparent
    $notesLbl.Location = New-Object System.Drawing.Point(28, 118)
    $notesLbl.Size = New-Object System.Drawing.Size(490, 104)
    $dlg.Controls.Add($notesLbl)

    $progress = New-Object System.Windows.Forms.ProgressBar
    $progress.Location = New-Object System.Drawing.Point(28, 232)
    $progress.Size = New-Object System.Drawing.Size(484, 14)
    $progress.Visible = $false
    $dlg.Controls.Add($progress)

    $stateLbl = New-Object System.Windows.Forms.Label
    $stateLbl.Text = ""
    $stateLbl.ForeColor = C 190 225 255
    $stateLbl.BackColor = [System.Drawing.Color]::Transparent
    $stateLbl.Location = New-Object System.Drawing.Point(28, 254)
    $stateLbl.Size = New-Object System.Drawing.Size(484, 44)
    $dlg.Controls.Add($stateLbl)

    $updateBtn = New-Object System.Windows.Forms.Button
    $updateBtn.Text = "Update Now"
    $updateBtn.Location = New-Object System.Drawing.Point(28, 312)
    $updateBtn.Size = New-Object System.Drawing.Size(190, 42)
    $updateBtn.FlatStyle = "Flat"
    $updateBtn.FlatAppearance.BorderSize = 1
    $updateBtn.FlatAppearance.BorderColor = C 225 245 255
    $updateBtn.BackColor = C 36 115 191
    $updateBtn.ForeColor = [System.Drawing.Color]::White
    $updateBtn.Font = New-Object System.Drawing.Font("Segoe UI",10,[System.Drawing.FontStyle]::Bold)
    $updateBtn.Cursor = [System.Windows.Forms.Cursors]::Hand
    $updateBtn.UseVisualStyleBackColor = $false
    $dlg.Controls.Add($updateBtn)

    $laterBtn = New-Object System.Windows.Forms.Button
    $laterBtn.Text = "Later"
    $laterBtn.Location = New-Object System.Drawing.Point(390, 312)
    $laterBtn.Size = New-Object System.Drawing.Size(122, 42)
    $laterBtn.FlatStyle = "Flat"
    $laterBtn.FlatAppearance.BorderSize = 1
    $laterBtn.FlatAppearance.BorderColor = C 150 210 246
    $laterBtn.BackColor = C 22 66 118
    $laterBtn.ForeColor = [System.Drawing.Color]::White
    $laterBtn.Font = New-Object System.Drawing.Font("Segoe UI",10,[System.Drawing.FontStyle]::Bold)
    $laterBtn.Cursor = [System.Windows.Forms.Cursors]::Hand
    $laterBtn.UseVisualStyleBackColor = $false
    $dlg.Controls.Add($laterBtn)

    $script:updHead = $head
    $script:updVer = $ver
    $script:updNotes = $notesLbl
    $script:updProgress = $progress
    $script:updState = $stateLbl
    $script:updUpdateBtn = $updateBtn
    $script:updLaterBtn = $laterBtn
    $script:updDlg = $dlg

    $laterBtn.Add_Click({
        $script:updDlg.Close()
    })
    $dlg.Add_FormClosed({
        $script:updatePopupOpen = $false
        if ($script:updDlg -ne $null) {
            $script:updDlg.Dispose()
            $script:updDlg = $null
        }
    })

    $updateBtn.Add_Click({
        if ($script:updateInstalled) {
            # Restart the launcher with the new files.
            try {
                $bat = Join-Path $script:Base "Run Vivas Launcher.bat"
                if (Test-Path $bat) {
                    Start-Process -FilePath $bat
                } else {
                    $ps1 = Join-Path $script:Base "VivasLauncher.ps1"
                    Start-Process -FilePath "powershell.exe" -ArgumentList @("-NoProfile","-ExecutionPolicy","Bypass","-File","`"$ps1`"")
                }
            } catch { }
            $script:updDlg.Close()
            $script:form.Close()
            return
        }

        $script:updUpdateBtn.Enabled = $false
        $script:updLaterBtn.Enabled = $false
        $script:updProgress.Visible = $true
        $script:updProgress.Maximum = $script:UpdateFiles.Count
        $script:updProgress.Value = 0
        $script:updState.ForeColor = C 190 225 255
        $script:updState.Text = "Connecting to GitHub..."
        [System.Windows.Forms.Application]::DoEvents()

        $wc = New-Object System.Net.WebClient
        $wc.Headers.Add("User-Agent", "VivasLauncher/" + $script:LauncherVersion)
        $tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("VivasLauncherUpdate_" + [Guid]::NewGuid().ToString("N"))
        $failedFiles = @()

        try {
            New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null
            $i = 0
            foreach ($f in $script:UpdateFiles) {
                $script:updState.Text = "Downloading $f ..."
                [System.Windows.Forms.Application]::DoEvents()
                $url = $script:RepoRaw + "/VivasLauncher/" + ($f -replace ' ','%20')
                $dest = Join-Path $tmpDir $f
                $wc.DownloadFile($url, $dest)
                $i++
                $script:updProgress.Value = $i
                [System.Windows.Forms.Application]::DoEvents()
            }

            $script:updState.Text = "Installing update..."
            [System.Windows.Forms.Application]::DoEvents()
            foreach ($f in $script:UpdateFiles) {
                try {
                    Copy-Item -Path (Join-Path $tmpDir $f) -Destination (Join-Path $script:Base $f) -Force -ErrorAction Stop
                } catch {
                    $failedFiles += $f
                }
            }
            $wc.Dispose()
            Remove-Item -Path $tmpDir -Recurse -Force -ErrorAction SilentlyContinue

            if ($failedFiles -contains "VivasLauncher.ps1") {
                throw "Could not replace the launcher file."
            }

            $script:updateInstalled = $true
            $script:updHead.Text = "Update installed!"
            $script:updVer.Text = "Vivas Launcher is now on version $($script:updInfo.version)."
            $script:updNotes.Text = "The new files are in place. Restart the launcher to use the new version."
            if ($failedFiles.Count -gt 0) {
                $script:updState.ForeColor = C 255 230 170
                $script:updState.Text = "Some files could not be replaced: " + ($failedFiles -join ", ")
            } else {
                $script:updState.ForeColor = C 160 255 190
                $script:updState.Text = "Update complete."
            }
            $script:updProgress.Value = $script:updProgress.Maximum
            $script:updUpdateBtn.Text = "Restart Now"
            $script:updUpdateBtn.Enabled = $true
            $script:updLaterBtn.Text = "Close"
            $script:updLaterBtn.Enabled = $true
        } catch {
            try { if ($wc) { $wc.Dispose() } } catch { }
            try { Remove-Item -Path $tmpDir -Recurse -Force -ErrorAction SilentlyContinue } catch { }
            $script:updState.ForeColor = C 255 180 180
            $script:updState.Text = "Update failed. Check your internet connection and try again."
            $script:updProgress.Visible = $false
            $script:updUpdateBtn.Enabled = $true
            $script:updLaterBtn.Enabled = $true
        }
    })

    [void]$dlg.ShowDialog($form)
}

function Request-UpdateCheck {
    if ($script:updateTask -ne $null) { return }
    try {
        $wc = New-Object System.Net.WebClient
        $wc.Encoding = [System.Text.Encoding]::UTF8
        $wc.Headers.Add("User-Agent", "VivasLauncher/" + $LauncherVersion)
        $script:updateTask = $wc.DownloadStringTaskAsync($VersionUrl)
        $script:updateCheckStart = Get-Date
    } catch {
        $script:updateTask = $null
        return
    }
    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = 300
    $script:updateTimer = $timer
    $timer.Add_Tick({
        $task = $script:updateTask
        if ($task -eq $null) { $this.Stop(); $this.Dispose(); return }
        $finished = $false
        if ($task.IsCompleted -or $task.IsFaulted -or $task.IsCanceled) { $finished = $true }
        if (((Get-Date) - $script:updateCheckStart).TotalSeconds -gt 12) { $finished = $true }
        if (-not $finished) { return }
        $this.Stop()
        $this.Dispose()
        $script:updateTask = $null
        if (-not $task.IsCompleted -or $task.IsFaulted -or $task.IsCanceled) { return }
        try {
            $info = $task.Result | ConvertFrom-Json
            if ($info -and $info.version) {
                $remote = [version]([string]$info.version)
                if ($remote -gt [version]$script:LauncherVersion) {
                    Show-UpdatePopup $info
                }
            }
        } catch { }
    })
    $timer.Start()
}

$form.Add_FormClosed({
    foreach($im in @($vivasImg,$fortniteImg,$emoteImg)){
        if($im){$im.Dispose()}
    }
    if ($script:updateTimer -ne $null) {
        try { $script:updateTimer.Stop(); $script:updateTimer.Dispose() } catch { }
    }
})

$form.Add_Shown({
    Request-UpdateCheck
})

[void]$form.ShowDialog()
