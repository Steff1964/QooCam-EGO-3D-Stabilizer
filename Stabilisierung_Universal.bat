@echo off
setlocal EnableDelayedExpansion
chcp 65001 >nul
title QooCam EGO 3D Stabilizer - Universal Batch Pipeline V16.9

set "SCRIPT_DIR=%~dp0"
set "INI_FILE=%SCRIPT_DIR%EGO_3D_Config.ini"
set "PREVIEW_PS1=%SCRIPT_DIR%Anaglyph_Preview.ps1"

if not exist "!PREVIEW_PS1!" (
    echo [FEHLER] Anaglyph_Preview.ps1 wurde nicht im Skript-Ordner gefunden!
    pause
    exit /b 1
)

set "GYRO_EXE="
set "FFMPEG_EXE="
set "PRESET_FILE="

if exist "!INI_FILE!" (
    for /f "usebackq tokens=1,* delims==" %%A in ("!INI_FILE!") do (
        if /i "%%A"=="GYRO_EXE" set "GYRO_EXE=%%B"
        if /i "%%A"=="FFMPEG_EXE" set "FFMPEG_EXE=%%B"
        if /i "%%A"=="PRESET_FILE" set "PRESET_FILE=%%B"
    )
)

if not exist "!GYRO_EXE!" (
    echo Bitte waehle Gyroflow.exe aus...
    for /f "delims=" %%I in ('powershell -NoProfile -Command "Add-Type -AssemblyName System.Windows.Forms; $f=New-Object System.Windows.Forms.OpenFileDialog; $f.Filter='Gyroflow.exe|Gyroflow.exe|Alle Dateien|*.*'; if($f.ShowDialog() -eq 'OK'){$f.FileName}"') do set "GYRO_EXE=%%I"
)
if not exist "!FFMPEG_EXE!" (
    echo Bitte waehle ffmpeg.exe aus...
    for /f "delims=" %%I in ('powershell -NoProfile -Command "Add-Type -AssemblyName System.Windows.Forms; $f=New-Object System.Windows.Forms.OpenFileDialog; $f.Filter='ffmpeg.exe|ffmpeg.exe|Alle Dateien|*.*'; if($f.ShowDialog() -eq 'OK'){$f.FileName}"') do set "FFMPEG_EXE=%%I"
)
if not exist "!PRESET_FILE!" (
    echo Bitte waehle ego_preset.gyroflow aus...
    for /f "delims=" %%I in ('powershell -NoProfile -Command "Add-Type -AssemblyName System.Windows.Forms; $f=New-Object System.Windows.Forms.OpenFileDialog; $f.Filter='Gyroflow Preset|*.gyroflow|Alle Dateien|*.*'; if($f.ShowDialog() -eq 'OK'){$f.FileName}"') do set "PRESET_FILE=%%I"
)

if not exist "!GYRO_EXE!" exit /b 1
if not exist "!FFMPEG_EXE!" exit /b 1
if not exist "!PRESET_FILE!" exit /b 1

> "!INI_FILE!" echo GYRO_EXE=!GYRO_EXE!
>> "!INI_FILE!" echo FFMPEG_EXE=!FFMPEG_EXE!
>> "!INI_FILE!" echo PRESET_FILE=!PRESET_FILE!

set "ENC_TYPE=CPU"
set "VENC_ARGS=-c:v libx265 -preset medium -crf 17"
"!FFMPEG_EXE!" -hide_banner -encoders 2>nul | findstr /i "hevc_nvenc" >nul
if !errorlevel!==0 (
    set "ENC_TYPE=NVENC"
    set "VENC_ARGS=-c:v hevc_nvenc -preset p6 -rc vbr -cq 17 -b:v 0 -maxrate 50M -bufsize 75M"
    goto :ENC_DONE
)
"!FFMPEG_EXE!" -hide_banner -encoders 2>nul | findstr /i "hevc_qsv" >nul
if !errorlevel!==0 (
    set "ENC_TYPE=QSV"
    set "VENC_ARGS=-c:v hevc_qsv -global_quality 17 -b:v 0 -maxrate 50M -bufsize 75M"
    goto :ENC_DONE
)
"!FFMPEG_EXE!" -hide_banner -encoders 2>nul | findstr /i "hevc_amf" >nul
if !errorlevel!==0 (
    set "ENC_TYPE=AMF"
    set "VENC_ARGS=-c:v hevc_amf -quality quality -qp_i 17 -qp_p 17 -maxrate 50M -bufsize 75M"
)
:ENC_DONE

echo ============================================================================
echo QooCam EGO 3D Stabilizer - Universal Batch Pipeline V16.9
echo Erkannter Video-Encoder: !ENC_TYPE!
echo ============================================================================
echo.

if not exist "stabilized" mkdir "stabilized"
if not exist "temp_gyro_work" mkdir "temp_gyro_work"

set "SERIES_LIST=temp_gyro_work\series_all.txt"
set "QUEUE_LIST=temp_gyro_work\queue_jobs.txt"
set "SEEN_TS_LIST=temp_gyro_work\seen_timestamps.txt"
if exist "!SERIES_LIST!" del /q "!SERIES_LIST!"
if exist "!QUEUE_LIST!" del /q "!QUEUE_LIST!"
if exist "!SEEN_TS_LIST!" del /q "!SEEN_TS_LIST!"
type nul > "!SERIES_LIST!"
type nul > "!QUEUE_LIST!"
type nul > "!SEEN_TS_LIST!"

for /f "delims=" %%F in ('dir /b /a-d /on *.mp4 2^>nul') do (
    set "FN=%%~nF"
    set "PREFIX=!FN:~0,5!"
    if /i not "!PREFIX!"=="temp_" if /i not "!PREFIX!"=="raw_" (
        set "LAST3=!FN:~-3!"
        set "SERIE=!FN!"
        if "!LAST3:~0,1!"=="_" set "SERIE=!FN:~0,-3!"
        findstr /x /i "!SERIE!" "!SERIES_LIST!" >nul
        if errorlevel 1 >> "!SERIES_LIST!" echo !SERIE!
    )
)

echo [PHASE 1] Interaktive Pruefung und Ausrichtung aller Aufnahmen...
echo.
set /a QUEUE_COUNT=0

for /f "usebackq delims=" %%S in ("!SERIES_LIST!") do (
    set "CUR_SERIE=%%S"
    call :CHECK_AND_ALIGN "!CUR_SERIE!"
)

echo.
echo ============================================================================
echo [PHASE 1 ABGESCHLOSSEN] !QUEUE_COUNT! Aufnahme/n in der Render-Warteschlange.
echo ============================================================================
echo.

if !QUEUE_COUNT!==0 (
    echo Keine Aufnahmen zum Rendern ausgewaehlt.
    rd /s /q "temp_gyro_work" 2>nul
    echo Druecken Sie eine beliebige Taste zum Schliessen...
    pause >nul
    exit
)

echo [PHASE 2] Starte vollautomatischen Batch-Export aller !QUEUE_COUNT! Aufnahmen...
echo.
set /a JOB_IDX=0
set /a ALL_OK=1

for /f "usebackq tokens=1,2 delims=|" %%A in ("!QUEUE_LIST!") do (
    set /a JOB_IDX+=1
    call :PROCESS_JOB "%%A" "%%B" "!JOB_IDX!" "!QUEUE_COUNT!"
)

echo.
echo ============================================================================
if !ALL_OK!==1 (
    echo Alle Aufgaben erfolgreich abgeschlossen. Bereinige temp_gyro_work...
    rd /s /q "temp_gyro_work" 2>nul
) else (
    echo [HINWEIS] Mindestens ein Export war unvollstaendig. temp_gyro_work bleibt erhalten.
)
echo Druecken Sie eine beliebige Taste zum Schliessen...
pause >nul
exit

:CHECK_AND_ALIGN
set "SERIE=%~1"
if exist "stabilized\!SERIE!_stabilisiert.mp4" (
    echo [UEBERSPRUNGEN] stabilized\!SERIE!_stabilisiert.mp4 existiert bereits.
    exit /b 0
)
set "FIRST_FILE="
if exist "!SERIE!_01.mp4" set "FIRST_FILE=!SERIE!_01.mp4"
if not defined FIRST_FILE if exist "!SERIE!.mp4" set "FIRST_FILE=!SERIE!.mp4"
if not defined FIRST_FILE exit /b 0

set "GCSV_PROBE=%CD%\temp_gyro_work\probe_gyro.gcsv"
if exist "!GCSV_PROBE!" del /q "!GCSV_PROBE!"
powershell -NoProfile -Command "Start-Process -FilePath '%GYRO_EXE%' -ArgumentList @('%CD%\%FIRST_FILE%', '--export-metadata', '1:%GCSV_PROBE%') -Wait -WindowStyle Hidden" >nul 2>&1

set "HAS_GYRO=0"
if exist "!GCSV_PROBE!" (
    for %%Z in ("!GCSV_PROBE!") do (
        if %%~zZ GTR 1000 set "HAS_GYRO=1"
    )
)

set "TS_PART=!SERIE:~5,15!"
set "IS_DUP=0"
if "!HAS_GYRO!"=="1" (
    findstr /x /i "!TS_PART!" "!SEEN_TS_LIST!" >nul
    if !errorlevel!==0 (
        set "IS_DUP=1"
        set "HAS_GYRO=0"
    ) else (
        >> "!SEEN_TS_LIST!" echo !TS_PART!
    )
)

echo ----------------------------------------------------------------------------
echo Datei / Serie: !SERIE!
if "!HAS_GYRO!"=="1" (
    echo Status: Original-Datei - nicht stabilisiert - erkannt.
    echo [A] Jetzt im Vorschaufenster ausrichten und zur Warteschlange hinzufuegen
    echo [U] Ueberspringen - Datei unveraendert belassen
    choice /c AU /n /m "Auswahl [A / U]: "
    if errorlevel 2 (
        echo [UEBERSPRUNGEN] !SERIE!
        exit /b 0
    )
    call :RUN_PREVIEW "!SERIE!" "!FIRST_FILE!"
    set /a QUEUE_COUNT+=1
    >> "!QUEUE_LIST!" echo !SERIE!^|1
    echo [WARTESCHLANGE #!QUEUE_COUNT!] !SERIE! hinzugefuegt - mit Gyroflow.
    exit /b 0
)

if "!IS_DUP!"=="1" (
    echo Status: Kopie eines bereits erfassten Aufnahmezeitpunkts erkannt.
) else (
    echo Status: Keine Gyro-Daten erkannt - bereits in der Kamera stabilisiert oder ausgerichtet.
)
echo [S] Verschieben in Unterordner Stabilized_in_Cam
echo [L] Verschieben in Unterordner Aligned_in_Cam
echo [A] Jetzt ausrichten und ohne doppeltes Gyroflow mit verarbeiten
echo [U] Ueberspringen - Datei unveraendert belassen
choice /c SLAU /n /m "Auswahl [S / L / A / U]: "
if errorlevel 4 (
    echo [UEBERSPRUNGEN] !SERIE!
    exit /b 0
)
if errorlevel 3 (
    call :RUN_PREVIEW "!SERIE!" "!FIRST_FILE!"
    set /a QUEUE_COUNT+=1
    >> "!QUEUE_LIST!" echo !SERIE!^|0
    echo [WARTESCHLANGE #!QUEUE_COUNT!] !SERIE! hinzugefuegt - ohne Gyroflow.
    exit /b 0
)
if errorlevel 2 (
    if not exist "Aligned_in_Cam" mkdir "Aligned_in_Cam"
    if exist "!SERIE!*.mp4" move /y "!SERIE!*.mp4" "Aligned_in_Cam\" >nul
    echo [VERSCHOBEN] !SERIE! nach Aligned_in_Cam\
    exit /b 0
)
if not exist "Stabilized_in_Cam" mkdir "Stabilized_in_Cam"
if exist "!SERIE!*.mp4" move /y "!SERIE!*.mp4" "Stabilized_in_Cam\" >nul
echo [VERSCHOBEN] !SERIE! nach Stabilized_in_Cam\
exit /b 0

:RUN_PREVIEW
set "P_SERIE=%~1"
set "P_FILE=%~2"
if exist "temp_gyro_work\prev_l.png" del /q "temp_gyro_work\prev_l.png"
if exist "temp_gyro_work\prev_r.png" del /q "temp_gyro_work\prev_r.png"
"!FFMPEG_EXE!" -hide_banner -loglevel error -y -ss 1.5 -i "!P_FILE!" -filter_complex "[0:v]crop=1920:1080:0:0[l];[0:v]crop=1920:1080:1920:0[r]" -map "[l]" -frames:v 1 -update 1 "temp_gyro_work\prev_l.png" -map "[r]" -frames:v 1 -update 1 "temp_gyro_work\prev_r.png"
powershell -NoProfile -ExecutionPolicy Bypass -File "!PREVIEW_PS1!" -FileName "!P_SERIE!"
exit /b 0

:PROCESS_JOB
set "SERIE=%~1"
set "USE_GYRO=%~2"
set "CUR_NUM=%~3"
set "TOT_NUM=%~4"
echo ============================================================================
echo Verarbeite Warteschlange [!CUR_NUM!/!TOT_NUM!]: !SERIE! - Gyroflow=!USE_GYRO!
echo ============================================================================

set "SEG_COUNT=0"
if exist "!SERIE!_01.mp4" goto :COUNT_SEGS
if exist "!SERIE!.mp4" (
    set "SEG_COUNT=1"
    set "SEG_1=!SERIE!.mp4"
    goto :SEGS_READY
)
exit /b 0

:COUNT_SEGS
for /l %%N in (1,1,99) do (
    set "NUM_PAD=0%%N"
    set "NUM_PAD=!NUM_PAD:~-2!"
    if exist "!SERIE!_!NUM_PAD!.mp4" (
        set /a SEG_COUNT+=1
        set "SEG_!SEG_COUNT!=!SERIE!_!NUM_PAD!.mp4"
    )
)

:SEGS_READY
if exist "temp_gyro_work\concat_l.txt" del /q "temp_gyro_work\concat_l.txt"
if exist "temp_gyro_work\concat_r.txt" del /q "temp_gyro_work\concat_r.txt"
if exist "temp_gyro_work\concat_a.txt" del /q "temp_gyro_work\concat_a.txt"
type nul > "temp_gyro_work\concat_l.txt"
type nul > "temp_gyro_work\concat_r.txt"
type nul > "temp_gyro_work\concat_a.txt"

set /a IDX=0
:SEG_LOOP
set /a IDX+=1
if !IDX! GTR !SEG_COUNT! goto :MERGE_SEGS
set /a IDX0=IDX-1
set "IDX_PAD=0!IDX0!"
set "IDX_PAD=!IDX_PAD:~-2!"
call set "SRC_SEG=%%SEG_!IDX!%%"

set "VID_L=temp_gyro_work\vid_l_!IDX_PAD!.mp4"
set "VID_R=temp_gyro_work\vid_r_!IDX_PAD!.mp4"
set "SND_A=temp_gyro_work\snd_!IDX_PAD!.aac"
set "STAB_L=temp_gyro_work\vid_l_!IDX_PAD!_stab.mp4"
set "STAB_R=temp_gyro_work\vid_r_!IDX_PAD!_stab.mp4"

if exist "!VID_L!" if exist "!VID_R!" if exist "!SND_A!" (
    echo [1/4] [Smart-Resume] Split-Dateien fuer Segment !IDX_PAD! vorhanden.
    goto :STEP2_GYRO
)
echo [1/4] Teile !SRC_SEG! in Linkes Auge, Rechtes Auge und Stereoton...
"!FFMPEG_EXE!" -hide_banner -loglevel error -stats -y -i "!SRC_SEG!" -filter_complex "[0:v]crop=1920:1080:0:0[l];[0:v]crop=1920:1080:1920:0[r]" -map "[l]" -c:v libx264 -preset ultrafast -crf 12 "!VID_L!" -map "[r]" -c:v libx264 -preset ultrafast -crf 12 "!VID_R!" -map 0:a -c:a copy "!SND_A!"

:STEP2_GYRO
if "!USE_GYRO!"=="0" (
    echo [2/4] [Kamera-Stabi] Ueberspringe Gyroflow fuer Segment !IDX_PAD!...
    copy /y "!VID_L!" "!STAB_L!" >nul
    copy /y "!VID_R!" "!STAB_R!" >nul
    goto :ADD_CONCAT
)

if exist "!STAB_L!" (
    echo [2/4] [Smart-Resume] Stabilisiertes Linkes Auge !IDX_PAD! vorhanden.
    goto :STEP2_GYRO_R
)
echo [2/4] Stabilisiere Linkes Auge mit Gyroflow - Segment !IDX_PAD!...
"!GYRO_EXE!" "%CD%\!VID_L!" --preset "!PRESET_FILE!" --out-params "{\"output_folder\": \"%CD:\=/%/temp_gyro_work\", \"output_filename\": \"vid_l_!IDX_PAD!_stab.mp4\"}"

:STEP2_GYRO_R
if exist "!STAB_R!" (
    echo [2/4] [Smart-Resume] Stabilisiertes Rechtes Auge !IDX_PAD! vorhanden.
    goto :ADD_CONCAT
)
echo [2/4] Stabilisiere Rechtes Auge mit Gyroflow - Segment !IDX_PAD!...
"!GYRO_EXE!" "%CD%\!VID_R!" --preset "!PRESET_FILE!" --out-params "{\"output_folder\": \"%CD:\=/%/temp_gyro_work\", \"output_filename\": \"vid_r_!IDX_PAD!_stab.mp4\"}"

:ADD_CONCAT
>> "temp_gyro_work\concat_l.txt" echo file 'vid_l_!IDX_PAD!_stab.mp4'
>> "temp_gyro_work\concat_r.txt" echo file 'vid_r_!IDX_PAD!_stab.mp4'
>> "temp_gyro_work\concat_a.txt" echo file 'snd_!IDX_PAD!.aac'
goto :SEG_LOOP

:MERGE_SEGS
echo [3/4] Fuege !SEG_COUNT! Segment/e und Stereoton zusammen...
"!FFMPEG_EXE!" -hide_banner -loglevel error -y -f concat -safe 0 -i "temp_gyro_work\concat_l.txt" -c copy "temp_gyro_work\out_l.mp4"
"!FFMPEG_EXE!" -hide_banner -loglevel error -y -f concat -safe 0 -i "temp_gyro_work\concat_r.txt" -c copy "temp_gyro_work\out_r.mp4"
"!FFMPEG_EXE!" -hide_banner -loglevel error -y -f concat -safe 0 -i "temp_gyro_work\concat_a.txt" -c copy "temp_gyro_work\out_snd.aac"

set "HX=0"
set "HY=0"
set "RADL=0"
set "RADR=0"
set "ZOOM=1.0"

if exist "stabilized\!SERIE!_versatz.txt" (
    for /f "delims=" %%P in ('powershell -NoProfile -Command "$ci=[System.Globalization.CultureInfo]::InvariantCulture; $lines=(Get-Content -LiteralPath 'stabilized\!SERIE!_versatz.txt') | Where-Object { $_.Trim() -ne '' }; $x=[double]::Parse($lines[0].Replace(',','.'),$ci); $y=[double]::Parse($lines[1].Replace(',','.'),$ci); $p=[double]::Parse($lines[2].Replace(',','.'),$ci); $hx=[math]::Round($x/2.0,2); $hy=[math]::Round($y/2.0,2); $rl=[math]::Round(($p/2.0)*[math]::PI/180.0,6); $rr=[math]::Round(-($p/2.0)*[math]::PI/180.0,6); $absP=[math]::Abs($p)*[math]::PI/180.0; $zRot=1.0+[math]::Sin($absP)*1.8; $zShift=1.0+([math]::Abs($hx)/960.0)+([math]::Abs($hy)/540.0); $z=[math]::Round([math]::Max($zRot,$zShift),4); Write-Output ($hx.ToString($ci)+' '+$hy.ToString($ci)+' '+$rl.ToString($ci)+' '+$rr.ToString($ci)+' '+$z.ToString($ci))"') do (
        for /f "tokens=1,2,3,4,5" %%a in ("%%P") do (
            set "HX=%%a"
            set "HY=%%b"
            set "RADL=%%c"
            set "RADR=%%d"
            set "ZOOM=%%e"
        )
    )
)

echo [4/4] Rendere finales Full-SBS 3D-Video mit Versatz HX=!HX! HY=!HY! RADL=!RADL! RADR=!RADR! ZOOM=!ZOOM!...
"!FFMPEG_EXE!" -hide_banner -loglevel error -stats -y -i "temp_gyro_work\out_l.mp4" -i "temp_gyro_work\out_r.mp4" -i "temp_gyro_work\out_snd.aac" -filter_complex "[0:v]rotate=!RADL!:fillcolor=black,scale=iw*!ZOOM!:ih*!ZOOM!,crop=1920:1080:(iw-1920)/2+!HX!:(ih-1080)/2+!HY![l];[1:v]rotate=!RADR!:fillcolor=black,scale=iw*!ZOOM!:ih*!ZOOM!,crop=1920:1080:(iw-1920)/2-!HX!:(ih-1080)/2-!HY![r];[l][r]hstack=inputs=2,setsar=1/2[v]" -map "[v]" -map 2:a !VENC_ARGS! -aspect 16:9 -metadata:s:v:0 stereo_mode=left_right -c:a copy "stabilized\!SERIE!_stabilisiert.mp4"

if not exist "stabilized\!SERIE!_stabilisiert.mp4" (
    echo [FEHLER] Export unvollstaendig fuer !SERIE!.
    set "ALL_OK=0"
    exit /b 1
)
for %%F in ("stabilized\!SERIE!_stabilisiert.mp4") do (
    if %%~zF LSS 50000 (
        echo [FEHLER] Export-Datei zu klein fuer !SERIE!.
        set "ALL_OK=0"
        exit /b 1
    )
)

echo [FERTIG] stabilized\!SERIE!_stabilisiert.mp4 erfolgreich erstellt.
del /q "temp_gyro_work\vid_*" "temp_gyro_work\snd_*" "temp_gyro_work\out_*" "temp_gyro_work\concat_*" 2>nul
exit /b 0
