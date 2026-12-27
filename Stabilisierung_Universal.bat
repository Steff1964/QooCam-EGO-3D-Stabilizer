@echo off
setlocal EnableDelayedExpansion
cd /d "%~dp0"
title QooCam EGO 3D Stabilizer - Universal Batch Pipeline V14.47

echo ===========================================================================
echo QooCam EGO 3D Stabilizer - Universal Batch Pipeline V14.47
echo ===========================================================================
echo.

set "CFG_FILE=%~dp0EGO_3D_Config.ini"
set "GYRO_EXE="
set "FFMPEG_EXE="
set "PRESET_FILE="

if not exist "!CFG_FILE!" goto :ASK_PATHS
for /f "usebackq tokens=1,* delims==" %%A in ("!CFG_FILE!") do (
    if /i "%%A"=="GYRO_EXE" set "GYRO_EXE=%%B"
    if /i "%%A"=="FFMPEG_EXE" set "FFMPEG_EXE=%%B"
    if /i "%%A"=="PRESET_FILE" set "PRESET_FILE=%%B"
)

if not exist "!GYRO_EXE!" goto :ASK_PATHS
if not exist "!FFMPEG_EXE!" goto :ASK_PATHS
if not exist "!PRESET_FILE!" goto :ASK_PATHS
goto :CHECK_GPU

:ASK_PATHS
echo [Konfiguration] Bitte Pfade zu Gyroflow, FFmpeg und Preset auswaehlen...
for /f "delims=" %%I in ('powershell -NoProfile -Command "Add-Type -AssemblyName System.Windows.Forms; $f=New-Object System.Windows.Forms.OpenFileDialog; $f.Title='Gyroflow.exe auswaehlen'; $f.Filter='Gyroflow.exe|Gyroflow.exe|Alle Dateien|*.*'; if($f.ShowDialog() -eq 'OK'){$f.FileName}"') do set "GYRO_EXE=%%I"
if not exist "!GYRO_EXE!" goto :EOF
for /f "delims=" %%I in ('powershell -NoProfile -Command "Add-Type -AssemblyName System.Windows.Forms; $f=New-Object System.Windows.Forms.OpenFileDialog; $f.Title='ffmpeg.exe auswaehlen'; $f.Filter='ffmpeg.exe|ffmpeg.exe|Alle Dateien|*.*'; if($f.ShowDialog() -eq 'OK'){$f.FileName}"') do set "FFMPEG_EXE=%%I"
if not exist "!FFMPEG_EXE!" goto :EOF
for /f "delims=" %%I in ('powershell -NoProfile -Command "Add-Type -AssemblyName System.Windows.Forms; $f=New-Object System.Windows.Forms.OpenFileDialog; $f.Title='ego_preset.gyroflow auswaehlen'; $f.Filter='Gyroflow Preset|*.gyroflow|Alle Dateien|*.*'; if($f.ShowDialog() -eq 'OK'){$f.FileName}"') do set "PRESET_FILE=%%I"
if not exist "!PRESET_FILE!" goto :EOF

echo GYRO_EXE=!GYRO_EXE!>"!CFG_FILE!"
echo FFMPEG_EXE=!FFMPEG_EXE!>>"!CFG_FILE!"
echo PRESET_FILE=!PRESET_FILE!>>"!CFG_FILE!"
echo [OK] Pfade gespeichert in EGO_3D_Config.ini
echo.

:CHECK_GPU
echo Analysiere verfuegbare Grafik-Hardware...
set "ENCODER_MODE=CPU"
set "VIDEO_CODEC_ARGS=-c:v libx265 -preset medium -crf 19"

"!FFMPEG_EXE!" -hide_banner -f lavfi -i color=c=black:s=256x256:d=0.1 -c:v hevc_nvenc -f null - >nul 2>&1
if !errorlevel! equ 0 (
    set "ENCODER_MODE=NVENC"
    set "VIDEO_CODEC_ARGS=-c:v hevc_nvenc -preset p6 -rc vbr -cq 19 -b:v 0 -maxrate 40M -bufsize 60M"
    goto :GPU_DONE
)
"!FFMPEG_EXE!" -hide_banner -f lavfi -i color=c=black:s=256x256:d=0.1 -c:v hevc_qsv -f null - >nul 2>&1
if !errorlevel! equ 0 (
    set "ENCODER_MODE=QSV"
    set "VIDEO_CODEC_ARGS=-c:v hevc_qsv -global_quality 19 -b:v 0 -maxrate 40M -bufsize 60M"
    goto :GPU_DONE
)
"!FFMPEG_EXE!" -hide_banner -f lavfi -i color=c=black:s=256x256:d=0.1 -c:v hevc_amf -f null - >nul 2>&1
if !errorlevel! equ 0 (
    set "ENCODER_MODE=AMF"
    set "VIDEO_CODEC_ARGS=-c:v hevc_amf -quality quality -qp_i 19 -qp_p 19 -maxrate 40M -bufsize 60M"
    goto :GPU_DONE
)

:GPU_DONE
echo Erkannter Video-Encoder: !ENCODER_MODE!
echo.

if not exist "stabilized" mkdir "stabilized"
set "TMP_DIR=temp_gyro_work"

for /f "delims=" %%F in ('dir /b /a-d *.mp4 2^>nul') do call :PROCESS_FILE "%%F"

echo.
echo ===========================================================================
echo Alle Videos im Ordner wurden erfolgreich verarbeitet
echo ===========================================================================
pause
goto :EOF

:PROCESS_FILE
set "CUR_FILE=%~1"
set "BASE_NAME=%~n1"
if /i "!BASE_NAME:~0,5!"=="temp_" goto :EOF
if /i "!BASE_NAME:~0,4!"=="raw_" goto :EOF
if /i "!BASE_NAME:~0,4!"=="vid_" goto :EOF
if /i "!BASE_NAME:~0,4!"=="out_" goto :EOF

set "TAIL=!BASE_NAME:~-3!"
set "SERIE=!BASE_NAME!"
set "IS_SEQ=0"
if "!TAIL!"=="_01" (
    set "SERIE=!BASE_NAME:~0,-3!"
    set "IS_SEQ=1"
)
if "!TAIL:~0,1!"=="_" (
    if not "!TAIL!"=="_01" (
        set "CHK_NUM=!TAIL:~1!"
        if "!CHK_NUM!" geq "02" if "!CHK_NUM!" leq "99" goto :EOF
    )
)

set "FINAL_OUT=stabilized\!SERIE!_stabilisiert.mp4"
if not exist "!FINAL_OUT!" goto :START_SERIE
for %%Z in ("!FINAL_OUT!") do if %%~zZ gtr 10240 (
    echo [UEBERSPRUNGEN] !FINAL_OUT! existiert bereits.
    goto :EOF
)

:START_SERIE
echo.
echo Verarbeite Serie: !SERIE!
if not exist "!TMP_DIR!" mkdir "!TMP_DIR!"
set "SEG_COUNT=0"

if "!IS_SEQ!"=="1" goto :SCAN_SEQ
call :RUN_SEGMENT "!CUR_FILE!" 0
set "SEG_COUNT=1"
goto :MERGE_SEGMENTS

:SCAN_SEQ
set "IDX=1"
:SEQ_LOOP
set "PAD=0!IDX!"
set "PAD=!PAD:~-2!"
set "SEG_FILE=!SERIE!_!PAD!.mp4"
if not exist "!SEG_FILE!" goto :MERGE_SEGMENTS
call :RUN_SEGMENT "!SEG_FILE!" !SEG_COUNT!
set /a SEG_COUNT+=1
set /a IDX+=1
if !IDX! leq 99 goto :SEQ_LOOP
goto :MERGE_SEGMENTS

:RUN_SEGMENT
set "IN_SEG=%~1"
set "S_NUM=%~2"
set "S_PAD=0!S_NUM!"
set "S_PAD=!S_PAD:~-2!"

set "VID_L=!TMP_DIR!\vid_l_!S_PAD!.mp4"
set "VID_R=!TMP_DIR!\vid_r_!S_PAD!.mp4"
set "SND_F=!TMP_DIR!\snd_!S_PAD!.aac"
set "STAB_L=!TMP_DIR!\vid_l_!S_PAD!_stab.mp4"
set "STAB_R=!TMP_DIR!\vid_r_!S_PAD!_stab.mp4"

if not exist "!VID_L!" goto :DO_SPLIT
if not exist "!VID_R!" goto :DO_SPLIT
if not exist "!SND_F!" goto :DO_SPLIT
for %%Z in ("!VID_L!") do if %%~zZ leq 10240 goto :DO_SPLIT
echo [1/4] [Smart-Resume] Vorhandene Split-Dateien fuer Segment !S_PAD! werden wiederverwendet...
goto :CHECK_GYRO_L

:DO_SPLIT
echo [1/4] Teile !IN_SEG! in Linkes Auge, Rechtes Auge und Stereoton...
"!FFMPEG_EXE!" -y -hide_banner -loglevel error -stats -i "!IN_SEG!" -filter_complex "[0:v]crop=1920:1080:0:0,setsar=1[l];[0:v]crop=1920:1080:1920:0,setsar=1[r]" -map "[l]" -c:v libx264 -crf 12 -preset ultrafast "!VID_L!" -map "[r]" -c:v libx264 -crf 12 -preset ultrafast "!VID_R!" -map 0:a -c:a copy "!SND_F!"

:CHECK_GYRO_L
if not exist "!STAB_L!" goto :DO_GYRO_L
for %%Z in ("!STAB_L!") do if %%~zZ leq 10240 goto :DO_GYRO_L
echo [2/4] [Smart-Resume] Vorhandenes stabiles Linkes Auge (!S_PAD!) wird wiederverwendet...
goto :CHECK_GYRO_R

:DO_GYRO_L
echo [2/4] Stabilisiere Linkes Auge mit Gyroflow (!S_PAD!)...
"!GYRO_EXE!" "!VID_L!" --preset "!PRESET_FILE!" --out-params "{'output_folder': '!TMP_DIR!', 'output_filename': 'vid_l_!S_PAD!_stab.mp4'}"

:CHECK_GYRO_R
if not exist "!STAB_R!" goto :DO_GYRO_R
for %%Z in ("!STAB_R!") do if %%~zZ leq 10240 goto :DO_GYRO_R
echo [3/4] [Smart-Resume] Vorhandenes stabiles Rechtes Auge (!S_PAD!) wird wiederverwendet...
goto :EOF

:DO_GYRO_R
echo [3/4] Stabilisiere Rechtes Auge mit Gyroflow (!S_PAD!)...
"!GYRO_EXE!" "!VID_R!" --preset "!PRESET_FILE!" --out-params "{'output_folder': '!TMP_DIR!', 'output_filename': 'vid_r_!S_PAD!_stab.mp4'}"
goto :EOF

:MERGE_SEGMENTS
set "OUT_L=!TMP_DIR!\out_l.mp4"
set "OUT_R=!TMP_DIR!\out_r.mp4"
set "OUT_S=!TMP_DIR!\out_snd.aac"
set "LIST_L=!TMP_DIR!\list_l.txt"
set "LIST_R=!TMP_DIR!\list_r.txt"
set "LIST_S=!TMP_DIR!\list_s.txt"

if exist "!LIST_L!" del /q "!LIST_L!"
if exist "!LIST_R!" del /q "!LIST_R!"
if exist "!LIST_S!" del /q "!LIST_S!"

set "M_IDX=0"
:BUILD_LIST
if !M_IDX! geq !SEG_COUNT! goto :RUN_CONCAT
set "M_PAD=0!M_IDX!"
set "M_PAD=!M_PAD:~-2!"
echo file 'vid_l_!M_PAD!_stab.mp4'>>"!LIST_L!"
echo file 'vid_r_!M_PAD!_stab.mp4'>>"!LIST_R!"
echo file 'snd_!M_PAD!.aac'>>"!LIST_S!"
set /a M_IDX+=1
goto :BUILD_LIST

:RUN_CONCAT
echo [Zusammenfuehren] Verkette !SEG_COUNT! Teil-Clips und Tonspuren...
"!FFMPEG_EXE!" -y -hide_banner -loglevel error -f concat -safe 0 -i "!LIST_L!" -c copy "!OUT_L!"
"!FFMPEG_EXE!" -y -hide_banner -loglevel error -f concat -safe 0 -i "!LIST_R!" -c copy "!OUT_R!"
"!FFMPEG_EXE!" -y -hide_banner -loglevel error -f concat -safe 0 -i "!LIST_S!" -c copy "!OUT_S!"

echo Erstelle Vorschaubilder fuer 3D-Ausrichtung...
set "PREV_L=!TMP_DIR!\prev_l.png"
set "PREV_R=!TMP_DIR!\prev_r.png"
set "OFF_FILE=!TMP_DIR!\offset.txt"
if exist "!OFF_FILE!" del /q "!OFF_FILE!"
"!FFMPEG_EXE!" -y -hide_banner -loglevel error -ss 00:00:02 -i "!OUT_L!" -vframes 1 "!PREV_L!"
"!FFMPEG_EXE!" -y -hide_banner -loglevel error -ss 00:00:02 -i "!OUT_R!" -vframes 1 "!PREV_R!"

if exist "%~dp0Anaglyph_Preview.ps1" (
    powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Anaglyph_Preview.ps1" -LeftImg "!PREV_L!" -RightImg "!PREV_R!" -OutFile "!OFF_FILE!" -FileName "!SERIE!"
)

set "HX=0"
set "HY=0"
set "RADL=0"
set "RADR=0"
set "ZOOM=1.0"
set "VERSATZ_SAVED=stabilized\!SERIE!_versatz.txt"

if exist "!VERSATZ_SAVED!" (
    for /f "delims=" %%V in ('powershell -NoProfile -Command "$lines = Get-Content -LiteralPath '!VERSATZ_SAVED!'; if($lines.Count -ge 3){ $x=[double]($lines[0].Trim() -replace ',','.'); $y=[double]($lines[1].Trim() -replace ',','.'); $p=[double]($lines[2].Trim() -replace ',','.'); $hx=[math]::Round($x/2); $hy=[math]::Round($y/2); $rad=$p*[math]::PI/180.0/2.0; $radl=[math]::Round($rad,6); $radr=[math]::Round(-$rad,6); $zx=(1920.0+2.0*[math]::Abs($hx))/1920.0; $zy=(1080.0+2.0*[math]::Abs($hy))/1080.0; $zr=1.0+[math]::Abs($rad)*1.8; $z=[math]::Round([math]::Max($zx,[math]::Max($zy,$zr)),4); Write-Output ($hx.ToString()+' '+$hy.ToString()+' '+$radl.ToString([System.Globalization.CultureInfo]::InvariantCulture)+' '+$radr.ToString([System.Globalization.CultureInfo]::InvariantCulture)+' '+$z.ToString([System.Globalization.CultureInfo]::InvariantCulture)) }"') do (
        for /f "tokens=1-5" %%a in ("%%V") do (
            set "HX=%%a"
            set "HY=%%b"
            set "RADL=%%c"
            set "RADR=%%d"
            set "ZOOM=%%e"
        )
    )
)

echo [4/4] Rendere finales Full-SBS 3D-Video mit Versatz HX=!HX! HY=!HY! RADL=!RADL! RADR=!RADR! ZOOM=!ZOOM!...
"!FFMPEG_EXE!" -y -hide_banner -loglevel error -stats -i "!OUT_L!" -i "!OUT_R!" -i "!OUT_S!" -filter_complex "[0:v]rotate=!RADL!:fillcolor=black,scale=iw*!ZOOM!:ih*!ZOOM!,crop=1920:1080:(iw-1920)/2+!HX!:(ih-1080)/2+!HY![l];[1:v]rotate=!RADR!:fillcolor=black,scale=iw*!ZOOM!:ih*!ZOOM!,crop=1920:1080:(iw-1920)/2-!HX!:(ih-1080)/2-!HY![r];[l][r]hstack=inputs=2,setsar=1/2[v]" -map "[v]" -map 2:a !VIDEO_CODEC_ARGS! -aspect 16:9 -metadata:s:v:0 stereo_mode=left_right -c:a copy "!FINAL_OUT!"

if not exist "!FINAL_OUT!" goto :EXPORT_FAIL
for %%Z in ("!FINAL_OUT!") do if %%~zZ leq 10240 goto :EXPORT_FAIL
echo [FERTIG] !FINAL_OUT! erfolgreich erstellt. Bereinige !TMP_DIR!...
rmdir /s /q "!TMP_DIR!"
goto :EOF

:EXPORT_FAIL
echo [FEHLER] Export unvollstaendig. !TMP_DIR! bleibt zur Wiederaufnahme erhalten.
goto :EOF
