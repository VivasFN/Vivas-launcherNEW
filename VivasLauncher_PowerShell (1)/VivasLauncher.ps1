# VivasLauncher.ps1
# Windows PowerShell 5.1 / PowerShell 7
# No admin rights required.
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Drawing.Drawing2D

[System.Windows.Forms.Application]::EnableVisualStyles()

$Base = Split-Path -Parent $MyInvocation.MyCommand.Path
$Title = "Vivas Launcher"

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

$form = New-Object System.Windows.Forms.Form
$form.Text = $Title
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
$statusText = "Ready"
$statusColor = C 255 255 255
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

    # Title
    $titleFont = New-Object System.Drawing.Font("Segoe UI",25,[System.Drawing.FontStyle]::Bold)
    $g.DrawString("Chapter 2 Season 4",$titleFont,[System.Drawing.Brushes]::White,51,48)

    $small = New-Object System.Drawing.Font("Consolas",10)
    $g.DrawString("Vivas  •  Community modded Fortnite",$small,[System.Drawing.Brushes]::White,52,116)
    $g.DrawString("Not affiliated with Epic Games. Fortnite",$small,[System.Drawing.Brushes]::White,52,134)
    $g.DrawString("is a trademark of Epic Games, Inc.",$small,[System.Drawing.Brushes]::White,52,152)

    # Bottom information cards
    $cardFont = New-Object System.Drawing.Font("Segoe UI",10,[System.Drawing.FontStyle]::Bold)
    $bodyFont = New-Object System.Drawing.Font("Consolas",9)
    $cards = @(
        @{X=25; W=252; Head="FOUNDATION"; Lines=@("• Basic package","• Includes a marketing","  analysis, strategy","  and basic dashboard")},
        @{X=314; W=253; Head="SOLUTION"; Lines=@("• Targeted package","• Assistance in solving","  specific issues and","  pain points")},
        @{X=615; W=254; Head="DIGIT-ALL"; Lines=@("• Full package","• Includes an analysis,","  strategy, complete","  dashboard and social","  media management for","  6 months")}
    )
    foreach($c in $cards) {
        $r = New-Object System.Drawing.Rectangle($c.X,506,$c.W,198)
        $path = RoundRectPath $r 22
        $glass = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
            $r, (C 150 210 246 95), (C 220 242 255 135), 90
        )
        $g.FillPath($glass,$path)
        $g.DrawPath((New-Object System.Drawing.Pen((C 220 245 255 145),1)),$path)
        $glass.Dispose(); $path.Dispose()
        $g.DrawString($c.Head,$cardFont,[System.Drawing.Brushes]::White,$c.X+24,542)
        $y=581
        foreach($line in $c.Lines) {
            $g.DrawString($line,$bodyFont,[System.Drawing.Brushes]::White,$c.X+34,$y)
            $y += 17
        }
    }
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
$selected = "Vivas"

$vivas.Add_Click({$script:selected="Vivas"; $status.Text="Selected: Vivas"})
$fort.Add_Click({$script:selected="Fortnite"; $status.Text="Selected: Fortnite"})
$emote.Add_Click({$script:selected="Emote"; $status.Text="Selected: Emote"})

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

$form.Add_FormClosed({
    foreach($im in @($vivasImg,$fortniteImg,$emoteImg)){
        if($im){$im.Dispose()}
    }
})

[void]$form.ShowDialog()
