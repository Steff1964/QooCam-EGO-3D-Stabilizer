param([string]$FileName)
Add-Type -AssemblyName System.Windows.Forms, System.Drawing

$csharpCode = @"
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class FastAnaglyph {
    public static Bitmap Render(Bitmap bmpL, Bitmap bmpR, int dx, int dy, float deg) {
        int w = bmpL.Width;
        int h = bmpL.Height;

        Bitmap rotL = new Bitmap(w, h, PixelFormat.Format32bppPArgb);
        using (Graphics gL = Graphics.FromImage(rotL)) {
            gL.InterpolationMode = InterpolationMode.Bilinear;
            gL.TranslateTransform(w / 2.0f, h / 2.0f);
            gL.RotateTransform(-deg / 2.0f);
            gL.TranslateTransform(-w / 2.0f, -h / 2.0f);
            gL.DrawImage(bmpL, 0, 0, w, h);
        }

        Bitmap rotR = new Bitmap(w, h, PixelFormat.Format32bppPArgb);
        using (Graphics gR = Graphics.FromImage(rotR)) {
            gR.InterpolationMode = InterpolationMode.Bilinear;
            gR.TranslateTransform(w / 2.0f, h / 2.0f);
            gR.RotateTransform(deg / 2.0f);
            gR.TranslateTransform(-w / 2.0f, -h / 2.0f);
            gR.DrawImage(bmpR, 0, 0, w, h);
        }

        Bitmap outBmp = new Bitmap(w, h, PixelFormat.Format32bppArgb);
        Rectangle rect = new Rectangle(0, 0, w, h);

        BitmapData dL = rotL.LockBits(rect, ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
        BitmapData dR = rotR.LockBits(rect, ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
        BitmapData dO = outBmp.LockBits(rect, ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);

        int totalInts = w * h;
        int[] bufL = new int[totalInts];
        int[] bufR = new int[totalInts];
        int[] bufO = new int[totalInts];

        Marshal.Copy(dL.Scan0, bufL, 0, totalInts);
        Marshal.Copy(dR.Scan0, bufR, 0, totalInts);

        int hlx = -dx / 4;
        int hly = -dy / 4;
        int hrx = dx / 4;
        int hry = dy / 4;
        int black = unchecked((int)0xFF000000);

        for (int y = 0; y < h; y++) {
            int ly = y - hly;
            int ry = y - hry;
            int rowO = y * w;

            if (ly < 0 || ly >= h || ry < 0 || ry >= h) {
                for (int x = 0; x < w; x++) bufO[rowO + x] = black;
                continue;
            }

            int rowL = ly * w;
            int rowR = ry * w;

            int xStart = 0;
            if (hlx > xStart) xStart = hlx;
            if (hrx > xStart) xStart = hrx;

            int xEnd = w;
            if (w + hlx < xEnd) xEnd = w + hlx;
            if (w + hrx < xEnd) xEnd = w + hrx;

            for (int x = 0; x < xStart && x < w; x++) bufO[rowO + x] = black;
            for (int x = xStart; x < xEnd; x++) {
                int pixL = bufL[rowL + x - hlx];
                int pixR = bufR[rowR + x - hrx];
                bufO[rowO + x] = black | (pixL & 0x00FF0000) | (pixR & 0x0000FFFF);
            }
            for (int x = (xEnd > 0 ? xEnd : 0); x < w; x++) bufO[rowO + x] = black;
        }

        Marshal.Copy(bufO, 0, dO.Scan0, totalInts);

        rotL.UnlockBits(dL);
        rotR.UnlockBits(dR);
        outBmp.UnlockBits(dO);
        rotL.Dispose();
        rotR.Dispose();

        return outBmp;
    }
}
"@

Add-Type -TypeDefinition $csharpCode -ReferencedAssemblies System.Drawing

$defaultFile = 'Default-Versatz.txt'
$lastFile = 'temp_gyro_work\last_versatz.txt'
$videoVersatzFile = "stabilized\${FileName}_versatz.txt"

if (-not (Test-Path -LiteralPath $defaultFile)) {
    Set-Content -LiteralPath $defaultFile -Value "0`r`n0`r`n0.0"
}

function Read-VersatzFile($path) {
    if (Test-Path -LiteralPath $path) {
        $lines = Get-Content -LiteralPath $path | Where-Object { $_.Trim() -ne '' }
        if ($lines.Count -ge 3) {
            try {
                $vx = [int]([double]($lines[0].Trim().Replace(',', '.')))
                $vy = [int]([double]($lines[1].Trim().Replace(',', '.')))
                $vp = [double]($lines[2].Trim().Replace(',', '.'))
                return @($vx, $vy, [int][Math]::Round($vp * 10.0))
            } catch {}
        }
    }
    return $null
}

$initVals = $null
$sourceNote = ''
if (Test-Path -LiteralPath $videoVersatzFile) {
    $initVals = Read-VersatzFile $videoVersatzFile
    if ($null -ne $initVals) { $sourceNote = ' (Vorhandene Video-Werte geladen)' }
}
if ($null -eq $initVals -and (Test-Path -LiteralPath $lastFile)) {
    $initVals = Read-VersatzFile $lastFile
    if ($null -ne $initVals) { $sourceNote = ' (Werte vom vorherigen Video)' }
}
if ($null -eq $initVals) {
    $initVals = Read-VersatzFile $defaultFile
    if ($null -ne $initVals) { $sourceNote = ' (Default-Werte geladen)' }
}
if ($null -eq $initVals) {
    $initVals = @(0, 0, 0)
}

$prevLPath = [System.IO.Path]::Combine((Get-Location).Path, 'temp_gyro_work', 'prev_l.png')
$prevRPath = [System.IO.Path]::Combine((Get-Location).Path, 'temp_gyro_work', 'prev_r.png')

$imgL = [System.Drawing.Bitmap]::FromFile($prevLPath)
$imgR = [System.Drawing.Bitmap]::FromFile($prevRPath)
$w = 960
$h = 540
$bmpL = New-Object System.Drawing.Bitmap($imgL, $w, $h)
$bmpR = New-Object System.Drawing.Bitmap($imgR, $w, $h)

$form = New-Object System.Windows.Forms.Form
$form.Text = "3D-Abgleich: $FileName$sourceNote"
$form.Size = New-Object System.Drawing.Size(1025, 835)
$form.StartPosition = 'CenterScreen'
$form.TopMost = $true
$form.KeyPreview = $true

$pb = New-Object System.Windows.Forms.PictureBox
$pb.Location = New-Object System.Drawing.Point(12, 12)
$pb.Size = New-Object System.Drawing.Size($w, $h)
$form.Controls.Add($pb)

$fontLbl = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold)
$fontNum = New-Object System.Drawing.Font('Segoe UI', 9.5)
$fontBtn = New-Object System.Drawing.Font('Segoe UI', 8.5)

$lblX = New-Object System.Windows.Forms.Label; $lblX.Text = 'Scheinfenster X:'; $lblX.Location = New-Object System.Drawing.Point(12, 566); $lblX.Size = New-Object System.Drawing.Size(125, 25); $lblX.Font = $fontLbl; $form.Controls.Add($lblX)
$numX = New-Object System.Windows.Forms.NumericUpDown; $numX.Location = New-Object System.Drawing.Point(140, 563); $numX.Size = New-Object System.Drawing.Size(65, 25); $numX.Font = $fontNum; $numX.Minimum = -360; $numX.Maximum = 360; $numX.Increment = 2; $form.Controls.Add($numX)
$lblXu = New-Object System.Windows.Forms.Label; $lblXu.Text = 'px'; $lblXu.Location = New-Object System.Drawing.Point(208, 566); $lblXu.Size = New-Object System.Drawing.Size(25, 25); $lblXu.Font = $fontNum; $form.Controls.Add($lblXu)
$btnXm = New-Object System.Windows.Forms.Button; $btnXm.Text = '-2'; $btnXm.Location = New-Object System.Drawing.Point(235, 560); $btnXm.Size = New-Object System.Drawing.Size(42, 32); $form.Controls.Add($btnXm)
$trkX = New-Object System.Windows.Forms.TrackBar; $trkX.Location = New-Object System.Drawing.Point(281, 560); $trkX.Size = New-Object System.Drawing.Size(445, 45); $trkX.Minimum = -360; $trkX.Maximum = 360; $trkX.TickFrequency = 20; $trkX.SmallChange = 2; $trkX.LargeChange = 10; $form.Controls.Add($trkX)
$btnXp = New-Object System.Windows.Forms.Button; $btnXp.Text = '+2'; $btnXp.Location = New-Object System.Drawing.Point(730, 560); $btnXp.Size = New-Object System.Drawing.Size(42, 32); $form.Controls.Add($btnXp)

$lblY = New-Object System.Windows.Forms.Label; $lblY.Text = 'Hoehe Y:'; $lblY.Location = New-Object System.Drawing.Point(12, 616); $lblY.Size = New-Object System.Drawing.Size(125, 25); $lblY.Font = $fontLbl; $form.Controls.Add($lblY)
$numY = New-Object System.Windows.Forms.NumericUpDown; $numY.Location = New-Object System.Drawing.Point(140, 613); $numY.Size = New-Object System.Drawing.Size(65, 25); $numY.Font = $fontNum; $numY.Minimum = -180; $numY.Maximum = 180; $numY.Increment = 2; $form.Controls.Add($numY)
$lblYu = New-Object System.Windows.Forms.Label; $lblYu.Text = 'px'; $lblYu.Location = New-Object System.Drawing.Point(208, 616); $lblYu.Size = New-Object System.Drawing.Size(25, 25); $lblYu.Font = $fontNum; $form.Controls.Add($lblYu)
$btnYm = New-Object System.Windows.Forms.Button; $btnYm.Text = '-2'; $btnYm.Location = New-Object System.Drawing.Point(235, 610); $btnYm.Size = New-Object System.Drawing.Size(42, 32); $form.Controls.Add($btnYm)
$trkY = New-Object System.Windows.Forms.TrackBar; $trkY.Location = New-Object System.Drawing.Point(281, 610); $trkY.Size = New-Object System.Drawing.Size(445, 45); $trkY.Minimum = -180; $trkY.Maximum = 180; $trkY.TickFrequency = 20; $trkY.SmallChange = 2; $trkY.LargeChange = 10; $form.Controls.Add($trkY)
$btnYp = New-Object System.Windows.Forms.Button; $btnYp.Text = '+2'; $btnYp.Location = New-Object System.Drawing.Point(730, 610); $btnYp.Size = New-Object System.Drawing.Size(42, 32); $form.Controls.Add($btnYp)

$lblR = New-Object System.Windows.Forms.Label; $lblR.Text = 'Verdrehung:'; $lblR.Location = New-Object System.Drawing.Point(12, 666); $lblR.Size = New-Object System.Drawing.Size(125, 25); $lblR.Font = $fontLbl; $form.Controls.Add($lblR)
$numR = New-Object System.Windows.Forms.NumericUpDown; $numR.Location = New-Object System.Drawing.Point(140, 663); $numR.Size = New-Object System.Drawing.Size(65, 25); $numR.Font = $fontNum; $numR.DecimalPlaces = 1; $numR.Minimum = -5.0; $numR.Maximum = 5.0; $numR.Increment = 0.1; $form.Controls.Add($numR)
$lblRu = New-Object System.Windows.Forms.Label; $lblRu.Text = 'Grad'; $lblRu.Location = New-Object System.Drawing.Point(208, 666); $lblRu.Size = New-Object System.Drawing.Size(32, 25); $lblRu.Font = $fontNum; $form.Controls.Add($lblRu)
$btnRm = New-Object System.Windows.Forms.Button; $btnRm.Text = '-0.1'; $btnRm.Location = New-Object System.Drawing.Point(235, 660); $btnRm.Size = New-Object System.Drawing.Size(42, 32); $form.Controls.Add($btnRm)
$trkR = New-Object System.Windows.Forms.TrackBar; $trkR.Location = New-Object System.Drawing.Point(281, 660); $trkR.Size = New-Object System.Drawing.Size(445, 45); $trkR.Minimum = -50; $trkR.Maximum = 50; $trkR.TickFrequency = 5; $trkR.SmallChange = 1; $trkR.LargeChange = 5; $form.Controls.Add($trkR)
$btnRp = New-Object System.Windows.Forms.Button; $btnRp.Text = '+0.1'; $btnRp.Location = New-Object System.Drawing.Point(730, 660); $btnRp.Size = New-Object System.Drawing.Size(42, 32); $form.Controls.Add($btnRp)

$btnReadDef = New-Object System.Windows.Forms.Button; $btnReadDef.Text = 'Read Default'; $btnReadDef.Location = New-Object System.Drawing.Point(12, 725); $btnReadDef.Size = New-Object System.Drawing.Size(104, 36); $btnReadDef.Font = $fontBtn; $form.Controls.Add($btnReadDef)
$btnReadVer = New-Object System.Windows.Forms.Button; $btnReadVer.Text = 'Read Versatz'; $btnReadVer.Location = New-Object System.Drawing.Point(122, 725); $btnReadVer.Size = New-Object System.Drawing.Size(104, 36); $btnReadVer.Font = $fontBtn; $form.Controls.Add($btnReadVer)
$btnSaveDef = New-Object System.Windows.Forms.Button; $btnSaveDef.Text = 'Save Default'; $btnSaveDef.Location = New-Object System.Drawing.Point(232, 725); $btnSaveDef.Size = New-Object System.Drawing.Size(104, 36); $btnSaveDef.Font = $fontBtn; $form.Controls.Add($btnSaveDef)
$btnReset = New-Object System.Windows.Forms.Button; $btnReset.Text = 'Reset (0/0/0)'; $btnReset.Location = New-Object System.Drawing.Point(342, 725); $btnReset.Size = New-Object System.Drawing.Size(104, 36); $btnReset.Font = $fontBtn; $form.Controls.Add($btnReset)

$lblTimer = New-Object System.Windows.Forms.Label
$lblTimer.Location = New-Object System.Drawing.Point(454, 732)
$lblTimer.Size = New-Object System.Drawing.Size(325, 25)
$lblTimer.Font = $fontLbl
$lblTimer.ForeColor = [System.Drawing.Color]::DarkBlue
$lblTimer.Text = 'Auto-Start in 10 Sek. (Eingabe stoppt Timer)'
$form.Controls.Add($lblTimer)

$btn = New-Object System.Windows.Forms.Button
$btn.Text = 'Uebernehmen'
$btn.Location = New-Object System.Drawing.Point(790, 562)
$btn.Size = New-Object System.Drawing.Size(195, 199)
$btn.Font = New-Object System.Drawing.Font('Segoe UI', 11, [System.Drawing.FontStyle]::Bold)
$btn.Add_Click({ $form.Close() })
$form.Controls.Add($btn)

$script:dx = $initVals[0]
$script:dy = $initVals[1]
$script:rot10 = $initVals[2]
$script:busy = $true
$script:secondsLeft = 10
$script:timerActive = $true

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 1000

$stopTimer = {
    if ($script:timerActive) {
        $script:timerActive = $false
        $timer.Stop()
        $lblTimer.Text = 'Timer gestoppt (Manueller Modus)'
        $lblTimer.ForeColor = [System.Drawing.Color]::DarkGreen
    }
}

$timer.Add_Tick({
    if (-not $script:timerActive) { return }
    $script:secondsLeft--
    if ($script:secondsLeft -le 0) {
        $timer.Stop()
        $form.Close()
    } else {
        $lblTimer.Text = "Auto-Start in $($script:secondsLeft) Sek. (Eingabe stoppt Timer)"
    }
})

$update = {
  if ($script:busy) { return }; $script:busy = $true
  $script:dx = [int]([Math]::Round($script:dx / 2.0) * 2)
  $script:dy = [int]([Math]::Round($script:dy / 2.0) * 2)
  $script:dx = [Math]::Max(-360, [Math]::Min(360, $script:dx))
  $script:dy = [Math]::Max(-180, [Math]::Min(180, $script:dy))
  $script:rot10 = [Math]::Max(-50, [Math]::Min(50, [int]$script:rot10))

  if ($trkX.Value -ne $script:dx) { $trkX.Value = $script:dx }
  if ($trkY.Value -ne $script:dy) { $trkY.Value = $script:dy }
  if ($trkR.Value -ne $script:rot10) { $trkR.Value = $script:rot10 }

  if ([int]$numX.Value -ne $script:dx) { $numX.Value = $script:dx }
  if ([int]$numY.Value -ne $script:dy) { $numY.Value = $script:dy }
  $deg = [Math]::Round($script:rot10 / 10.0, 1)
  if ([double]$numR.Value -ne $deg) { $numR.Value = [decimal]$deg }

  $out = [FastAnaglyph]::Render($bmpL, $bmpR, $script:dx, $script:dy, [float]$deg)
  if ($pb.Image) { $pb.Image.Dispose() }
  $pb.Image = $out
  $script:busy = $false
}

$trkX.Add_Scroll({ & $stopTimer; $script:dx = $trkX.Value; & $update })
$trkY.Add_Scroll({ & $stopTimer; $script:dy = $trkY.Value; & $update })
$trkR.Add_Scroll({ & $stopTimer; $script:rot10 = $trkR.Value; & $update })

$numX.Add_ValueChanged({ if (-not $script:busy) { & $stopTimer; $script:dx = [int]$numX.Value; & $update } })
$numY.Add_ValueChanged({ if (-not $script:busy) { & $stopTimer; $script:dy = [int]$numY.Value; & $update } })
$numR.Add_ValueChanged({ if (-not $script:busy) { & $stopTimer; $script:rot10 = [int][Math]::Round([double]$numR.Value * 10.0); & $update } })

$btnXm.Add_Click({ & $stopTimer; $script:dx -= 2; & $update })
$btnXp.Add_Click({ & $stopTimer; $script:dx += 2; & $update })
$btnYm.Add_Click({ & $stopTimer; $script:dy -= 2; & $update })
$btnYp.Add_Click({ & $stopTimer; $script:dy += 2; & $update })
$btnRm.Add_Click({ & $stopTimer; $script:rot10 -= 1; & $update })
$btnRp.Add_Click({ & $stopTimer; $script:rot10 += 1; & $update })

$btnReadDef.Add_Click({
    & $stopTimer
    $vals = Read-VersatzFile $defaultFile
    if ($null -ne $vals) {
        $script:dx = $vals[0]; $script:dy = $vals[1]; $script:rot10 = $vals[2]
        & $update
        $lblTimer.Text = 'Default-Versatz.txt geladen'
    } else {
        $lblTimer.Text = 'Fehler beim Lesen von Default-Versatz.txt'
    }
})

$btnReadVer.Add_Click({
    & $stopTimer
    $ofd = New-Object System.Windows.Forms.OpenFileDialog
    $ofd.Title = 'Versatz-Datei auswaehlen'
    $ofd.Filter = 'Textdateien (*.txt)|*.txt|Alle Dateien (*.*)|*.*'
    $stabDir = [System.IO.Path]::Combine((Get-Location).Path, 'stabilized')
    if (Test-Path -LiteralPath $stabDir) {
        $ofd.InitialDirectory = $stabDir
    } else {
        $ofd.InitialDirectory = (Get-Location).Path
    }
    if ($ofd.ShowDialog($form) -eq [System.Windows.Forms.DialogResult]::OK) {
        $vals = Read-VersatzFile $ofd.FileName
        if ($null -ne $vals) {
            $script:dx = $vals[0]; $script:dy = $vals[1]; $script:rot10 = $vals[2]
            & $update
            $shortName = [System.IO.Path]::GetFileName($ofd.FileName)
            $lblTimer.Text = "Geladen: $shortName"
        } else {
            $lblTimer.Text = 'Ungueltiges Dateiformat in Versatz-Datei'
        }
    }
})

$btnSaveDef.Add_Click({
    & $stopTimer
    $degStr = ($script:rot10 / 10.0).ToString('0.0', [System.Globalization.CultureInfo]::InvariantCulture)
    Set-Content -LiteralPath $defaultFile -Value "$($script:dx)`r`n$($script:dy)`r`n$degStr"
    $lblTimer.Text = 'Als Default-Versatz.txt gespeichert!'
})

$btnReset.Add_Click({
    & $stopTimer
    $script:dx = 0; $script:dy = 0; $script:rot10 = 0
    & $update
    $lblTimer.Text = 'Werte auf 0 / 0 / 0.0 zurueckgesetzt'
})

$form.Add_KeyDown({
  param($s, $e)
  if ($numX.Focused -or $numY.Focused -or $numR.Focused) {
    & $stopTimer
    if ($e.KeyCode -eq 'Return') { $e.SuppressKeyPress = $true; $pb.Focus(); & $update }
    return
  }
  $step = if ($e.Shift) { 10 } else { 2 }
  if ($e.KeyCode -eq 'A') { & $stopTimer; $script:dx -= $step; & $update }
  elseif ($e.KeyCode -eq 'D') { & $stopTimer; $script:dx += $step; & $update }
  elseif ($e.KeyCode -eq 'W') { & $stopTimer; $script:dy -= $step; & $update }
  elseif ($e.KeyCode -eq 'S') { & $stopTimer; $script:dy += $step; & $update }
  elseif ($e.KeyCode -eq 'Q') { & $stopTimer; $script:rot10 -= 1; & $update }
  elseif ($e.KeyCode -eq 'E') { & $stopTimer; $script:rot10 += 1; & $update }
})

$form.Add_Shown({
    $script:busy = $false
    $form.Activate()
    & $update
    $timer.Start()
})

[void]$form.ShowDialog()
$timer.Stop()

$degFinalStr = ($script:rot10 / 10.0).ToString('0.0', [System.Globalization.CultureInfo]::InvariantCulture)
$versatzContent = "$($script:dx)`r`n$($script:dy)`r`n$degFinalStr"
Set-Content -LiteralPath $lastFile -Value $versatzContent
Set-Content -LiteralPath $videoVersatzFile -Value $versatzContent

$hx = [int](-$script:dx / 2)
$hy = [int](-$script:dy / 2)
$halfDeg = $script:rot10 / 20.0
$radL = (-$halfDeg * [Math]::PI / 180.0).ToString('0.000000', [System.Globalization.CultureInfo]::InvariantCulture)
$radR = ($halfDeg * [Math]::PI / 180.0).ToString('0.000000', [System.Globalization.CultureInfo]::InvariantCulture)
$absRad = [Math]::Abs($halfDeg * [Math]::PI / 180.0)
$zoom = (1.0 + (1920.0 / 1080.0) * [Math]::Sin($absRad) + 0.002).ToString('0.0000', [System.Globalization.CultureInfo]::InvariantCulture)
if ($script:rot10 -eq 0) { $zoom = '1.0000' }

Set-Content -LiteralPath 'temp_gyro_work\offset.txt' -Value "$hx $hy $radL $radR $zoom"
$imgL.Dispose(); $imgR.Dispose(); $bmpL.Dispose(); $bmpR.Dispose()
