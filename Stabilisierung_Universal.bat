@echo off
setlocal enabledelayedexpansion

cd /d "%~dp0"

set "INI_FILE=%~dp0EGO_3D_Config.ini"
set "PS1=%~dp0Anaglyph_Preview.ps1"

:: Standard-Vorgaben (werden verwendet, falls noch keine INI existiert)
set "GYROFLOW=F:\Kaufbar\Software\Gyroflow\Gyroflow.exe"
set "FFMPEG=C:\Users\Steff\AppData\Local\Filee\engines\ffmpeg\bin\ffmpeg.exe"
set "PRESET=F:\Kaufbar\Software\Gyroflow\ego_preset.gyroflow"

:: 1. Vorhandene INI-Datei einlesen
if exist "%INI_FILE%" (
    for /f "usebackq tokens=1,* delims==" %%A in ("%INI_FILE%") do (
        if /i "%%A"=="GYROFLOW" set "GYROFLOW=%%B"
        if /i "%%A"=="FFMPEG" set "FFMPEG=%%B"
        if /i "%%A"=="PRESET" set "PRESET=%%B"
    )
)

:: 2. Falls Preset im gleichen Ordner wie das Skript liegt, automatisch bevorzugen
if not exist "%PRESET%" (
    if exist "%~dp0ego_preset.gyroflow" set "PRESET=%~dp0ego_preset.gyroflow"
)

:: 3. Pruefen ob alle 3 Pfade gueltig sind; falls nicht, interaktiven Windows-Dialog starten
set "NEED_CONFIG=0"
if not exist "%GYROFLOW%" set "NEED_CONFIG=1"
if not exist "%FFMPEG%" set "NEED_CONFIG=1"
if not exist "%PRESET%" set "NEED_CONFIG=1"

if "!NEED_CONFIG!"=="1" (
    echo Ein oder mehrere Programmpfade fehlen oder sind ungueltig.
    echo Oeffne Konfigurations-Dialog...
    powershell -NoProfile -ExecutionPolicy Bypass -Command ^
        "Add-Type -AssemblyName System.Windows.Forms;" ^
        "$ini = '%INI_FILE%';" ^
        "$g = '%GYROFLOW%'; $f = '%FFMPEG%'; $p = '%PRESET%';" ^
        "if (-not (Test-Path $g)) { [System.Windows.Forms.MessageBox]::Show('Bitte waehle im naechsten Fenster deine Gyroflow.exe aus.', 'EGO 3D Setup (1/3)', 'OK', 'Information') | Out-Null; $d = New-Object System.Windows.Forms.OpenFileDialog; $d.Title = 'Gyroflow.exe auswaehlen'; $d.Filter = 'Gyroflow.exe|Gyroflow.exe|Programme (*.exe)|*.exe'; if ($d.ShowDialog() -eq 'OK') { $g = $d.FileName } else { exit 1 } };" ^
        "if (-not (Test-Path $f)) { [System.Windows.Forms.MessageBox]::Show('Bitte waehle im naechsten Fenster deine ffmpeg.exe aus.', 'EGO 3D Setup (2/3)', 'OK', 'Information') | Out-Null; $d = New-Object System.Windows.Forms.OpenFileDialog; $d.Title = 'ffmpeg.exe auswaehlen'; $d.Filter = 'ffmpeg.exe|ffmpeg.exe|Programme (*.exe)|*.exe'; if ($d.ShowDialog() -eq 'OK') { $f = $d.FileName } else { exit 1 } };" ^
        "if (-not (Test-Path $p)) { [System.Windows.Forms.MessageBox]::Show('Bitte waehle im naechsten Fenster deine ego_preset.gyroflow aus.', 'EGO 3D Setup (3/3)', 'OK', 'Information') | Out-Null; $d = New-Object System.Windows.Forms.OpenFileDialog; $d.Title = 'Gyroflow Preset (.gyroflow) auswaehlen'; $d.Filter = 'Gyroflow Preset (*.gyroflow)|*.gyroflow|Alle Dateien (*.*)|*.*'; if ($d.ShowDialog() -eq 'OK') { $p = $d.FileName } else { exit 1 } };" ^
        "Set-Content -Path $ini -Value @('GYROFLOW=' + $g, 'FFMPEG=' + $f, 'PRESET=' + $p) -Encoding ASCII"

    if errorlevel 1 (
        echo [ABBRUCH] Konfiguration wurde vom Benutzer abgebrochen.
        pause
        exit
    )

    :: Neu gespeicherte INI einlesen
    for /f "usebackq tokens=1,* delims==" %%A in ("%INI_FILE%") do (
        if /i "%%A"=="GYROFLOW" set "GYROFLOW=%%B"
        if /i "%%A"=="FFMPEG" set "FFMPEG=%%B"
        if /i "%%A"=="PRESET" set "PRESET=%%B"
    )
) else (
    :: Falls alles gueltig war, aber noch keine INI existiert, diese jetzt anlegen
    if not exist "%INI_FILE%" (
        (
            echo GYROFLOW=%GYROFLOW%
            echo FFMPEG=%FFMPEG%
            echo PRESET=%PRESET%
        ) > "%INI_FILE%"
    )
)

if not exist "%PS1%" (
    echo [FEHLER] Anaglyph_Preview.ps1 nicht gefunden!
    echo Bitte lege Anaglyph_Preview.ps1 in denselben Ordner wie Stabilisierung.bat.
    pause
    exit
)

if not exist "stabilized" mkdir "stabilized"
if not exist "temp_gyro_work" mkdir "temp_gyro_work"
del /q "temp_gyro_work\*.*" 2>nul

:: 4. Hardware-Analyse: Pruefen ob NVIDIA NVENC, Intel QSV, AMD AMF oder nur CPU verfuegbar ist
echo Analysiere vorhandene Grafik-Hardware...
set "USE_GPU_GYRO=false"
set "VIDEO_ENC=-c:v libx265 -crf 19 -preset medium -g 60 -tag:v hvc1"
set "GPU_MODE=CPU (Universell / Software-H.265)"

"%FFMPEG%" -y -hide_banner -loglevel error -f lavfi -i color=black:s=256x256:d=0.1 -c:v hevc_nvenc -f null - >nul 2>&1
if not errorlevel 1 (
    set "USE_GPU_GYRO=true"
    set "VIDEO_ENC=-c:v hevc_nvenc -preset p7 -cq 20 -rc vbr -b:v 0 -g 60 -tag:v hvc1"
    set "GPU_MODE=NVIDIA GPU (NVENC Hardware-H.265)"
) else (
    "%FFMPEG%" -y -hide_banner -loglevel error -f lavfi -i color=black:s=256x256:d=0.1 -c:v hevc_qsv -f null - >nul 2>&1
    if not errorlevel 1 (
        set "USE_GPU_GYRO=true"
        set "VIDEO_ENC=-c:v hevc_qsv -global_quality 20 -g 60 -tag:v hvc1"
        set "GPU_MODE=Intel GPU (QuickSync Hardware-H.265)"
    ) else (
        "%FFMPEG%" -y -hide_banner -loglevel error -f lavfi -i color=black:s=256x256:d=0.1 -c:v hevc_amf -f null - >nul 2>&1
        if not errorlevel 1 (
            set "USE_GPU_GYRO=true"
            set "VIDEO_ENC=-c:v hevc_amf -quality quality -rc cqp -qp_i 20 -qp_p 20 -g 60 -tag:v hvc1"
            set "GPU_MODE=AMD GPU (AMF Hardware-H.265)"
        )
    )
)

echo Konfigurationsdatei : %INI_FILE%
echo Erkannter Modus     : !GPU_MODE!
echo Arbeitsverzeichnis  : %cd%
echo.

:: 5. MP4-Dateien einlesen und zusammengehoerige Kamera-Segmente (_01, _02...) gruppieren
powershell -NoProfile -ExecutionPolicy Bypass -Command "$files = Get-ChildItem -File -Filter '*.mp4' | Sort-Object Name; $groups = [ordered]@{}; foreach ($f in $files) { $base = $f.BaseName; if ($base -match '^(\d{4}_\d{8}_\d{6})_(\d+)$') { $key = $matches[1] } else { $key = $base }; if (-not $groups.Contains($key)) { $groups[$key] = New-Object System.Collections.Generic.List[string] }; $groups[$key].Add($f.Name) }; $lines = foreach ($k in $groups.Keys) { $k + '|' + ($groups[$k] -join ';') }; Set-Content -Path 'temp_gyro_work\groups.txt' -Value $lines -Encoding ASCII"

if not exist "temp_gyro_work\groups.txt" (
    echo Keine MP4-Dateien im Verzeichnis gefunden.
    rmdir /s /q "temp_gyro_work" 2>nul
    pause
    exit
)

for /f "usebackq tokens=1,2 delims=|" %%G in ("temp_gyro_work\groups.txt") do (
    set "GROUP_NAME=%%G"
    set "FILE_LIST=%%H"
    set "FINAL_OUT=stabilized\!GROUP_NAME!_stabilisiert.mp4"

    if exist "!FINAL_OUT!" (
        echo [UEBERSPRUNGEN] !GROUP_NAME! existiert bereits.
    ) else (
        echo ============================================================================
        echo Verarbeite Aufnahme-Gruppe: !GROUP_NAME!
        echo Dateien: !FILE_LIST!
        echo ============================================================================

        del /q "temp_gyro_work\Links_*.*" 2>nul
        del /q "temp_gyro_work\Rechts_*.*" 2>nul
        del /q "temp_gyro_work\concat_*.txt" 2>nul
        del /q "temp_gyro_work\prev*.*" 2>nul
        del /q "temp_gyro_work\offset.txt" 2>nul

        set /a "SEG_IDX=0"
        for %%S in (!FILE_LIST!) do (
            set "SRC=%%~fS"
            set "PAD_IDX=0!SEG_IDX!"
            set "PAD_IDX=!PAD_IDX:~-2!"

            echo [Segment !PAD_IDX!] Teile %%S in Links und Rechts...
            start "" /low /b /wait "%FFMPEG%" -y -hide_banner -loglevel warning -stats -i "!SRC!" -filter_complex "[0:v]crop=1920:1080:0:0[left];[0:v]crop=1920:1080:1920:0[right]" -map "[left]" -c:v libx264 -crf 14 -preset ultrafast -an "temp_gyro_work\raw_l_!PAD_IDX!.mp4" -map "[right]" -c:v libx264 -crf 14 -preset ultrafast -an "temp_gyro_work\raw_r_!PAD_IDX!.mp4"

            echo [Segment !PAD_IDX!] Stabilisiere linkes Auge mit Gyroflow...
            "%GYROFLOW%" "temp_gyro_work\raw_l_!PAD_IDX!.mp4" -g "!SRC!" --preset "%PRESET%" -f -p "{ 'synchronization': { 'do_autosync': true, 'initial_offset': -1.0, 'search_size': 2.0 }, 'output': { 'codec': 'H.265/HEVC', 'bitrate': 60, 'use_gpu': !USE_GPU_GYRO!, 'audio': false } }"

            echo [Segment !PAD_IDX!] Stabilisiere rechtes Auge mit Gyroflow...
            "%GYROFLOW%" "temp_gyro_work\raw_r_!PAD_IDX!.mp4" -g "!SRC!" --preset "%PRESET%" -f -p "{ 'synchronization': { 'do_autosync': true, 'initial_offset': -1.0, 'search_size': 2.0 }, 'output': { 'codec': 'H.265/HEVC', 'bitrate': 60, 'use_gpu': !USE_GPU_GYRO!, 'audio': false } }"

            if not exist "temp_gyro_work\raw_l_!PAD_IDX!_stabilized.mp4" (
                echo [FEHLER] Gyroflow hat fuer Segment !PAD_IDX! keine stabilisierte Datei erzeugt!
                pause
                exit
            )

            move /y "temp_gyro_work\raw_l_!PAD_IDX!_stabilized.mp4" "temp_gyro_work\Links_!PAD_IDX!.mp4" >nul
            move /y "temp_gyro_work\raw_r_!PAD_IDX!_stabilized.mp4" "temp_gyro_work\Rechts_!PAD_IDX!.mp4" >nul
            del /q "temp_gyro_work\raw_l_!PAD_IDX!.mp4" 2>nul
            del /q "temp_gyro_work\raw_r_!PAD_IDX!.mp4" 2>nul

            echo file 'Links_!PAD_IDX!.mp4'>> "temp_gyro_work\concat_l.txt"
            echo file 'Rechts_!PAD_IDX!.mp4'>> "temp_gyro_work\concat_r.txt"
            echo file '!SRC!'>> "temp_gyro_work\concat_a.txt"

            set /a "SEG_IDX+=1"
        )

        echo [Zusammenfuehren] Verkette !SEG_IDX! stabilisierte Teil-Clips nahtlos...
        start "" /low /b /wait "%FFMPEG%" -y -hide_banner -loglevel warning -f concat -safe 0 -i "temp_gyro_work\concat_l.txt" -c copy "temp_gyro_work\left_merged.mp4"
        start "" /low /b /wait "%FFMPEG%" -y -hide_banner -loglevel warning -f concat -safe 0 -i "temp_gyro_work\concat_r.txt" -c copy "temp_gyro_work\right_merged.mp4"
        start "" /low /b /wait "%FFMPEG%" -y -hide_banner -loglevel warning -f concat -safe 0 -i "temp_gyro_work\concat_a.txt" -vn -c:a copy "temp_gyro_work\audio_merged.m4a"

        echo [Vorschau] Extrahiere Vorschaubilder fuer 3D-Scheinfenster-Abgleich...
        "%FFMPEG%" -y -hide_banner -loglevel error -ss 00:00:01 -i "temp_gyro_work\left_merged.mp4" -frames:v 1 "temp_gyro_work\prev_l.png"
        "%FFMPEG%" -y -hide_banner -loglevel error -ss 00:00:01 -i "temp_gyro_work\right_merged.mp4" -frames:v 1 "temp_gyro_work\prev_r.png"
        if not exist "temp_gyro_work\prev_l.png" (
            "%FFMPEG%" -y -hide_banner -loglevel error -i "temp_gyro_work\left_merged.mp4" -frames:v 1 "temp_gyro_work\prev_l.png"
            "%FFMPEG%" -y -hide_banner -loglevel error -i "temp_gyro_work\right_merged.mp4" -frames:v 1 "temp_gyro_work\prev_r.png"
        )

        echo Bitte im Vorschaufenster Scheinfenster, Hoehe und Rollwinkel einstellen...
        powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%" -FileName "!GROUP_NAME!"

        set "HX=0"
        set "HY=0"
        set "RADL=0.000000"
        set "RADR=0.000000"
        set "ZOOM=1.0000"
        if exist "temp_gyro_work\offset.txt" (
            for /f "tokens=1,2,3,4,5" %%A in (temp_gyro_work\offset.txt) do (
                set "HX=%%A"
                set "HY=%%B"
                set "RADL=%%C"
                set "RADR=%%D"
                set "ZOOM=%%E"
            )
        )

        set /a "ABS_HX=HX"
        if !ABS_HX! lss 0 set /a "ABS_HX=-ABS_HX"
        set /a "ABS_HY=HY"
        if !ABS_HY! lss 0 set /a "ABS_HY=-ABS_HY"

        set /a "CROP_X=ABS_HX"
        set /a "CROP_Y=ABS_HY"
        set /a "CROP_W=1920 - (ABS_HX * 2)"
        set /a "CROP_H=1080 - (ABS_HY * 2)"

        set /a "L_SRC_X=ABS_HX - HX"
        set /a "L_SRC_Y=ABS_HY - HY"
        set /a "R_SRC_X=ABS_HX + HX"
        set /a "R_SRC_Y=ABS_HY + HY"

        echo [Final] Rendere gesamtes 3D-Video als 3840x1080 mit 16:9-Tag !GPU_MODE!...
        if exist "temp_gyro_work\audio_merged.m4a" (
            start "" /low /b /wait "%FFMPEG%" -y -hide_banner -loglevel warning -stats -i "temp_gyro_work\left_merged.mp4" -i "temp_gyro_work\right_merged.mp4" -i "temp_gyro_work\audio_merged.m4a" -filter_complex "[0:v]rotate=!RADL!:bilinear=1:ow=iw:oh=ih,scale=iw*!ZOOM!:ih*!ZOOM!:flags=lanczos,crop=1920:1080:(iw-1920)/2:(ih-1080)/2,crop=!CROP_W!:!CROP_H!:!L_SRC_X!:!L_SRC_Y!,scale=1920:1080:flags=lanczos[lp];[1:v]rotate=!RADR!:bilinear=1:ow=iw:oh=ih,scale=iw*!ZOOM!:ih*!ZOOM!:flags=lanczos,crop=1920:1080:(iw-1920)/2:(ih-1080)/2,crop=!CROP_W!:!CROP_H!:!R_SRC_X!:!R_SRC_Y!,scale=1920:1080:flags=lanczos[rp];[lp][rp]hstack=inputs=2,setdar=16/9[v]" -map "[v]" -map 2:a:0 !VIDEO_ENC! -c:a copy "!FINAL_OUT!"
        ) else (
            start "" /low /b /wait "%FFMPEG%" -y -hide_banner -loglevel warning -stats -i "temp_gyro_work\left_merged.mp4" -i "temp_gyro_work\right_merged.mp4" -filter_complex "[0:v]rotate=!RADL!:bilinear=1:ow=iw:oh=ih,scale=iw*!ZOOM!:ih*!ZOOM!:flags=lanczos,crop=1920:1080:(iw-1920)/2:(ih-1080)/2,crop=!CROP_W!:!CROP_H!:!L_SRC_X!:!L_SRC_Y!,scale=1920:1080:flags=lanczos[lp];[1:v]rotate=!RADR!:bilinear=1:ow=iw:oh=ih,scale=iw*!ZOOM!:ih*!ZOOM!:flags=lanczos,crop=1920:1080:(iw-1920)/2:(ih-1080)/2,crop=!CROP_W!:!CROP_H!:!R_SRC_X!:!R_SRC_Y!,scale=1920:1080:flags=lanczos[rp];[lp][rp]hstack=inputs=2,setdar=16/9[v]" -map "[v]" !VIDEO_ENC! "!FINAL_OUT!"
        )

        del /q "temp_gyro_work\Links_*.*" 2>nul
        del /q "temp_gyro_work\Rechts_*.*" 2>nul
        del /q "temp_gyro_work\left_merged.mp4" 2>nul
        del /q "temp_gyro_work\right_merged.mp4" 2>nul
        del /q "temp_gyro_work\audio_merged.m4a" 2>nul
        del /q "temp_gyro_work\concat_*.txt" 2>nul
        del /q "temp_gyro_work\prev*.*" 2>nul
        del /q "temp_gyro_work\offset.txt" 2>nul
        echo [FERTIG] Gespeichert unter: !FINAL_OUT!
        echo.
    )
)

rmdir /s /q "temp_gyro_work" 2>nul
echo ============================================================================
echo Alle Videos abgeschlossen!
echo ============================================================================
pause
exit
