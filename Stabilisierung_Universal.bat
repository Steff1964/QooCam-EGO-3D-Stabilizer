@echo off
setlocal enabledelayedexpansion

cd /d "%~dp0"

set "INI_FILE=%~dp0EGO_3D_Config.ini"
set "GYROFLOW="
set "FFMPEG="
set "PRESET="

if exist "%INI_FILE%" (
    for /f "usebackq tokens=1,* delims==" %%A in ("%INI_FILE%") do (
        if /i "%%A"=="GYROFLOW" set "GYROFLOW=%%B"
        if /i "%%A"=="FFMPEG" set "FFMPEG=%%B"
        if /i "%%A"=="PRESET" set "PRESET=%%B"
    )
)

set "NEED_SAVE=0"

if not defined GYROFLOW set "GYROFLOW=F:\Kaufbar\Software\Gyroflow\Gyroflow.exe"
if not exist "%GYROFLOW%" (
    echo [SETUP] Bitte waehlen Sie im Dialog die Datei Gyroflow.exe aus...
    for /f "delims=" %%I in ('powershell -NoProfile -Command "Add-Type -AssemblyName System.Windows.Forms; $f = New-Object System.Windows.Forms.OpenFileDialog; $f.Title = 'Bitte Gyroflow.exe auswaehlen'; $f.Filter = 'Gyroflow (Gyroflow.exe)|Gyroflow.exe|Alle Programme (*.exe)|*.exe'; if ($f.ShowDialog() -eq 'OK') { $f.FileName }"') do set "GYROFLOW=%%I"
    set "NEED_SAVE=1"
)
if not exist "%GYROFLOW%" (
    echo [FEHLER] Keine gueltige Gyroflow.exe ausgewaehlt. Abbruch.
    pause
    exit
)

if not defined FFMPEG set "FFMPEG=C:\Users\Steff\AppData\Local\Filee\engines\ffmpeg\bin\ffmpeg.exe"
if not exist "%FFMPEG%" (
    echo [SETUP] Bitte waehlen Sie im Dialog die Datei ffmpeg.exe aus...
    for /f "delims=" %%I in ('powershell -NoProfile -Command "Add-Type -AssemblyName System.Windows.Forms; $f = New-Object System.Windows.Forms.OpenFileDialog; $f.Title = 'Bitte ffmpeg.exe auswaehlen'; $f.Filter = 'FFmpeg (ffmpeg.exe)|ffmpeg.exe|Alle Programme (*.exe)|*.exe'; if ($f.ShowDialog() -eq 'OK') { $f.FileName }"') do set "FFMPEG=%%I"
    set "NEED_SAVE=1"
)
if not exist "%FFMPEG%" (
    echo [FEHLER] Keine gueltige ffmpeg.exe ausgewaehlt. Abbruch.
    pause
    exit
)

if not defined PRESET set "PRESET=%~dp0ego_preset.gyroflow"
if not exist "%PRESET%" if exist "F:\Kaufbar\Software\Gyroflow\ego_preset.gyroflow" set "PRESET=F:\Kaufbar\Software\Gyroflow\ego_preset.gyroflow"
if not exist "%PRESET%" (
    echo [SETUP] Bitte waehlen Sie im Dialog die Datei ego_preset.gyroflow aus...
    for /f "delims=" %%I in ('powershell -NoProfile -Command "Add-Type -AssemblyName System.Windows.Forms; $f = New-Object System.Windows.Forms.OpenFileDialog; $f.Title = 'Bitte ego_preset.gyroflow auswaehlen'; $f.Filter = 'Gyroflow Preset (*.gyroflow)|*.gyroflow|Alle Dateien (*.*)|*.*'; if ($f.ShowDialog() -eq 'OK') { $f.FileName }"') do set "PRESET=%%I"
    set "NEED_SAVE=1"
)
if not exist "%PRESET%" (
    echo [FEHLER] Keine gueltige ego_preset.gyroflow ausgewaehlt. Abbruch.
    pause
    exit
)

if not exist "%~dp0Anaglyph_Preview.ps1" (
    echo [FEHLER] Anaglyph_Preview.ps1 nicht gefunden im Ordner: "%~dp0"
    pause
    exit
)

if "%NEED_SAVE%"=="1" (
    (
        echo GYROFLOW=%GYROFLOW%
        echo FFMPEG=%FFMPEG%
        echo PRESET=%PRESET%
    ) > "%INI_FILE%"
    echo [INFO] Pfade wurden dauerhaft in EGO_3D_Config.ini gespeichert.
    echo.
)

echo Analysiere verfuegbare Grafik-Hardware fuer H.265 Encoding...
set "VENC_ARGS=-c:v libx265 -crf 19 -preset medium -tag:v hvc1"
set "GPU_MODE=CPU Software Fallback (libx265)"

"%FFMPEG%" -y -hide_banner -loglevel error -f lavfi -i color=c=black:s=256x256:d=0.1 -c:v hevc_nvenc -f null - 2>nul
if !errorlevel! equ 0 (
    set "VENC_ARGS=-c:v hevc_nvenc -preset p7 -tune hq -rc vbr -cq 20 -b:v 0 -maxrate 60M -bufsize 120M -g 60 -tag:v hvc1"
    set "GPU_MODE=NVIDIA GPU (hevc_nvenc)"
    goto :GPU_DONE
)

"%FFMPEG%" -y -hide_banner -loglevel error -f lavfi -i color=c=black:s=256x256:d=0.1 -c:v hevc_qsv -f null - 2>nul
if !errorlevel! equ 0 (
    set "VENC_ARGS=-c:v hevc_qsv -preset veryslow -global_quality 20 -g 60 -tag:v hvc1"
    set "GPU_MODE=Intel QuickSync GPU (hevc_qsv)"
    goto :GPU_DONE
)

"%FFMPEG%" -y -hide_banner -loglevel error -f lavfi -i color=c=black:s=256x256:d=0.1 -c:v hevc_amf -f null - 2>nul
if !errorlevel! equ 0 (
    set "VENC_ARGS=-c:v hevc_amf -quality quality -rc cqp -qp_i 20 -qp_p 20 -g 60 -tag:v hvc1"
    set "GPU_MODE=AMD Radeon GPU (hevc_amf)"
    goto :GPU_DONE
)

:GPU_DONE
echo [HARDWARE] Erkannter Encoder: !GPU_MODE!
echo.

if not exist "stabilized" mkdir "stabilized"
if not exist "temp_gyro_work" mkdir "temp_gyro_work"
del /q "temp_gyro_work\last_versatz.txt" 2>nul

echo Starte Verarbeitung in: %cd%
echo.

set "FOUND=0"
set "LAST_GROUP="

for %%F in (*.mp4) do (
    set "FOUND=1"
    set "FULLNAME=%%~nF"
    set "GROUP_NAME=!FULLNAME!"
    set "SUFFIX=!FULLNAME:~-3!"
    set "CHECK_NUM=!SUFFIX:~1,2!"

    if "!SUFFIX:~0,1!"=="_" (
        set "IS_NUM=1"
        for /f "delims=0123456789" %%N in ("!CHECK_NUM!") do set "IS_NUM=0"
        if "!IS_NUM!"=="1" (
            if not "!CHECK_NUM!"=="00" (
                set "GROUP_NAME=!FULLNAME:~0,-3!"
            )
        )
    )

    if /i "!GROUP_NAME!"=="!LAST_GROUP!" (
        echo [INFO] Segment %%~nxF gehoert zur bereits verarbeiteten Serie !GROUP_NAME! und wird uebersprungen.
    ) else (
        set "LAST_GROUP=!GROUP_NAME!"
        set "FINAL_OUT=stabilized\!GROUP_NAME!_stabilisiert.mp4"

        if exist "!FINAL_OUT!" (
            echo [UEBERSPRUNGEN] !GROUP_NAME!_stabilisiert.mp4 existiert bereits.
        ) else (
            echo ============================================================================
            echo Verarbeite Serie / Clip: !GROUP_NAME!
            echo ============================================================================

            del /q "temp_gyro_work\Links_*.mp4" 2>nul
            del /q "temp_gyro_work\Rechts_*.mp4" 2>nul
            del /q "temp_gyro_work\Audio_*.aac" 2>nul
            del /q "temp_gyro_work\concat_l.txt" 2>nul
            del /q "temp_gyro_work\concat_r.txt" 2>nul
            del /q "temp_gyro_work\concat_a.txt" 2>nul

            set /a SEG_IDX=0

            if exist "!GROUP_NAME!_01.mp4" (
                for %%S in ("!GROUP_NAME!_*.mp4") do (
                    set "IDX_STR=0!SEG_IDX!"
                    set "IDX_STR=!IDX_STR:~-2!"
                    set "SEG_SRC=%%~fS"
                    echo [Segment !IDX_STR!] Teile Video und extrahiere Stereoton aus %%~nxS...
                    start "" /low /b /wait "%FFMPEG%" -y -hide_banner -loglevel warning -stats -i "!SEG_SRC!" -filter_complex "[0:v]crop=1920:1080:0:0[left];[0:v]crop=1920:1080:1920:0[right]" -map "[left]" -c:v libx264 -crf 14 -preset ultrafast -an "temp_gyro_work\raw_l_!IDX_STR!.mp4" -map "[right]" -c:v libx264 -crf 14 -preset ultrafast -an "temp_gyro_work\raw_r_!IDX_STR!.mp4" -map 0:a? -c:a aac -b:a 192k "temp_gyro_work\Audio_!IDX_STR!.aac"

                    echo [Segment !IDX_STR!] Stabilisiere linkes Auge mit Gyroflow...
                    "%GYROFLOW%" "temp_gyro_work\raw_l_!IDX_STR!.mp4" -g "!SEG_SRC!" --preset "%PRESET%" -f -p "{ 'synchronization': { 'do_autosync': true, 'initial_offset': -1.0, 'search_size': 2.0 }, 'output': { 'codec': 'H.265/HEVC', 'bitrate': 60, 'use_gpu': true, 'audio': false } }"

                    echo [Segment !IDX_STR!] Stabilisiere rechtes Auge mit Gyroflow...
                    "%GYROFLOW%" "temp_gyro_work\raw_r_!IDX_STR!.mp4" -g "!SEG_SRC!" --preset "%PRESET%" -f -p "{ 'synchronization': { 'do_autosync': true, 'initial_offset': -1.0, 'search_size': 2.0 }, 'output': { 'codec': 'H.265/HEVC', 'bitrate': 60, 'use_gpu': true, 'audio': false } }"

                    if not exist "temp_gyro_work\raw_l_!IDX_STR!_stabilized.mp4" (
                        echo [FEHLER] Gyroflow hat keine stabilisierte Datei fuer Segment !IDX_STR! erzeugt!
                        pause
                        exit
                    )

                    move /y "temp_gyro_work\raw_l_!IDX_STR!_stabilized.mp4" "temp_gyro_work\Links_!IDX_STR!.mp4" >nul
                    move /y "temp_gyro_work\raw_r_!IDX_STR!_stabilized.mp4" "temp_gyro_work\Rechts_!IDX_STR!.mp4" >nul
                    del /q "temp_gyro_work\raw_l_!IDX_STR!.mp4" 2>nul
                    del /q "temp_gyro_work\raw_r_!IDX_STR!.mp4" 2>nul

                    echo file 'Links_!IDX_STR!.mp4'>> "temp_gyro_work\concat_l.txt"
                    echo file 'Rechts_!IDX_STR!.mp4'>> "temp_gyro_work\concat_r.txt"
                    if exist "temp_gyro_work\Audio_!IDX_STR!.aac" echo file 'Audio_!IDX_STR!.aac'>> "temp_gyro_work\concat_a.txt"

                    set /a SEG_IDX+=1
                )
            ) else (
                set "SEG_SRC=%%~fF"
                echo [1/3] Teile Video und extrahiere Stereoton...
                start "" /low /b /wait "%FFMPEG%" -y -hide_banner -loglevel warning -stats -i "!SEG_SRC!" -filter_complex "[0:v]crop=1920:1080:0:0[left];[0:v]crop=1920:1080:1920:0[right]" -map "[left]" -c:v libx264 -crf 14 -preset ultrafast -an "temp_gyro_work\raw_l_00.mp4" -map "[right]" -c:v libx264 -crf 14 -preset ultrafast -an "temp_gyro_work\raw_r_00.mp4" -map 0:a? -c:a aac -b:a 192k "temp_gyro_work\Audio_00.aac"

                echo [2/3] Stabilisiere linkes Auge mit Gyroflow...
                "%GYROFLOW%" "temp_gyro_work\raw_l_00.mp4" -g "!SEG_SRC!" --preset "%PRESET%" -f -p "{ 'synchronization': { 'do_autosync': true, 'initial_offset': -1.0, 'search_size': 2.0 }, 'output': { 'codec': 'H.265/HEVC', 'bitrate': 60, 'use_gpu': true, 'audio': false } }"

                echo [3/3] Stabilisiere rechtes Auge mit Gyroflow...
                "%GYROFLOW%" "temp_gyro_work\raw_r_00.mp4" -g "!SEG_SRC!" --preset "%PRESET%" -f -p "{ 'synchronization': { 'do_autosync': true, 'initial_offset': -1.0, 'search_size': 2.0 }, 'output': { 'codec': 'H.265/HEVC', 'bitrate': 60, 'use_gpu': true, 'audio': false } }"

                if not exist "temp_gyro_work\raw_l_00_stabilized.mp4" (
                    echo [FEHLER] Gyroflow hat keine stabilisierte Datei erzeugt!
                    pause
                    exit
                )

                move /y "temp_gyro_work\raw_l_00_stabilized.mp4" "temp_gyro_work\Links_00.mp4" >nul
                move /y "temp_gyro_work\raw_r_00_stabilized.mp4" "temp_gyro_work\Rechts_00.mp4" >nul
                del /q "temp_gyro_work\raw_l_00.mp4" 2>nul
                del /q "temp_gyro_work\raw_r_00.mp4" 2>nul

                echo file 'Links_00.mp4'>> "temp_gyro_work\concat_l.txt"
                echo file 'Rechts_00.mp4'>> "temp_gyro_work\concat_r.txt"
                if exist "temp_gyro_work\Audio_00.aac" echo file 'Audio_00.aac'>> "temp_gyro_work\concat_a.txt"
                set /a SEG_IDX=1
            )

            if !SEG_IDX! gtr 1 (
                echo [Zusammenfuehren] Verkette !SEG_IDX! stabilisierte Teil-Clips und Tonspuren nahtlos...
                start "" /low /b /wait "%FFMPEG%" -y -hide_banner -loglevel warning -f concat -safe 0 -i "temp_gyro_work\concat_l.txt" -c copy "temp_gyro_work\left_merged.mp4"
                start "" /low /b /wait "%FFMPEG%" -y -hide_banner -loglevel warning -f concat -safe 0 -i "temp_gyro_work\concat_r.txt" -c copy "temp_gyro_work\right_merged.mp4"
                if exist "temp_gyro_work\concat_a.txt" (
                    start "" /low /b /wait "%FFMPEG%" -y -hide_banner -loglevel warning -f concat -safe 0 -i "temp_gyro_work\concat_a.txt" -c copy "temp_gyro_work\audio_merged.aac"
                )
            ) else (
                move /y "temp_gyro_work\Links_00.mp4" "temp_gyro_work\left_merged.mp4" >nul
                move /y "temp_gyro_work\Rechts_00.mp4" "temp_gyro_work\right_merged.mp4" >nul
                if exist "temp_gyro_work\Audio_00.aac" move /y "temp_gyro_work\Audio_00.aac" "temp_gyro_work\audio_merged.aac" >nul
            )

            echo [Vorschau] Extrahiere Vorschaubilder fuer 3D-Scheinfenster-Abgleich...
            "%FFMPEG%" -y -hide_banner -loglevel error -ss 00:00:01 -i "temp_gyro_work\left_merged.mp4" -frames:v 1 "temp_gyro_work\prev_l.png"
            "%FFMPEG%" -y -hide_banner -loglevel error -ss 00:00:01 -i "temp_gyro_work\right_merged.mp4" -frames:v 1 "temp_gyro_work\prev_r.png"
            if not exist "temp_gyro_work\prev_l.png" (
                "%FFMPEG%" -y -hide_banner -loglevel error -i "temp_gyro_work\left_merged.mp4" -frames:v 1 "temp_gyro_work\prev_l.png"
                "%FFMPEG%" -y -hide_banner -loglevel error -i "temp_gyro_work\right_merged.mp4" -frames:v 1 "temp_gyro_work\prev_r.png"
            )

            echo Bitte im Vorschaufenster Scheinfenster, Hoehe und Rollwinkel einstellen...
            powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Anaglyph_Preview.ps1" -LeftImg "temp_gyro_work\prev_l.png" -RightImg "temp_gyro_work\prev_r.png" -VideoName "!GROUP_NAME!" -OutTxt "temp_gyro_work\offset.txt" -DefaultTxt "%~dp0Default-Versatz.txt" -LastTxt "temp_gyro_work\last_versatz.txt" -VideoVersatzTxt "%~dp0stabilized\!GROUP_NAME!_versatz.txt"

            set "HX=0"
            set "HY=0"
            set "RADL=0.0"
            set "RADR=0.0"
            set "ZOOM=1.0"
            set "CROP_W=1920"
            set "CROP_H=1080"
            set "L_SRC_X=0"
            set "L_SRC_Y=0"
            set "R_SRC_X=0"
            set "R_SRC_Y=0"

            if exist "temp_gyro_work\offset.txt" (
                for /f "tokens=1,2,3,4,5,6,7,8,9,10,11" %%A in (temp_gyro_work\offset.txt) do (
                    set "HX=%%A"
                    set "HY=%%B"
                    set "RADL=%%C"
                    set "RADR=%%D"
                    set "ZOOM=%%E"
                    set "CROP_W=%%F"
                    set "CROP_H=%%G"
                    set "L_SRC_X=%%H"
                    set "L_SRC_Y=%%I"
                    set "R_SRC_X=%%J"
                    set "R_SRC_Y=%%K"
                )
            )

            echo [Final] Rendere gesamtes 3D-Video via !GPU_MODE! als 3840x1080 mit 16:9-Tag...
            if exist "temp_gyro_work\audio_merged.aac" (
                start "" /low /b /wait "%FFMPEG%" -y -hide_banner -loglevel warning -stats -i "temp_gyro_work\left_merged.mp4" -i "temp_gyro_work\right_merged.mp4" -i "temp_gyro_work\audio_merged.aac" -filter_complex "[0:v]rotate=!RADL!:bilinear=1:ow=iw:oh=ih,scale=iw*!ZOOM!:ih*!ZOOM!:flags=lanczos,crop=1920:1080:(iw-1920)/2:(ih-1080)/2,crop=!CROP_W!:!CROP_H!:!L_SRC_X!:!L_SRC_Y!,scale=1920:1080:flags=lanczos[lp];[1:v]rotate=!RADR!:bilinear=1:ow=iw:oh=ih,scale=iw*!ZOOM!:ih*!ZOOM!:flags=lanczos,crop=1920:1080:(iw-1920)/2:(ih-1080)/2,crop=!CROP_W!:!CROP_H!:!R_SRC_X!:!R_SRC_Y!,scale=1920:1080:flags=lanczos[rp];[lp][rp]hstack=inputs=2,setdar=16/9[v]" -map "[v]" -map 2:a -c:v !VENC_ARGS! -c:a copy "!FINAL_OUT!"
            ) else (
                start "" /low /b /wait "%FFMPEG%" -y -hide_banner -loglevel warning -stats -i "temp_gyro_work\left_merged.mp4" -i "temp_gyro_work\right_merged.mp4" -filter_complex "[0:v]rotate=!RADL!:bilinear=1:ow=iw:oh=ih,scale=iw*!ZOOM!:ih*!ZOOM!:flags=lanczos,crop=1920:1080:(iw-1920)/2:(ih-1080)/2,crop=!CROP_W!:!CROP_H!:!L_SRC_X!:!L_SRC_Y!,scale=1920:1080:flags=lanczos[lp];[1:v]rotate=!RADR!:bilinear=1:ow=iw:oh=ih,scale=iw*!ZOOM!:ih*!ZOOM!:flags=lanczos,crop=1920:1080:(iw-1920)/2:(ih-1080)/2,crop=!CROP_W!:!CROP_H!:!R_SRC_X!:!R_SRC_Y!,scale=1920:1080:flags=lanczos[rp];[lp][rp]hstack=inputs=2,setdar=16/9[v]" -map "[v]" -c:v !VENC_ARGS! "!FINAL_OUT!"
            )

            del /q "temp_gyro_work\Links_*.mp4" 2>nul
            del /q "temp_gyro_work\Rechts_*.mp4" 2>nul
            del /q "temp_gyro_work\Audio_*.aac" 2>nul
            del /q "temp_gyro_work\left_merged.mp4" 2>nul
            del /q "temp_gyro_work\right_merged.mp4" 2>nul
            del /q "temp_gyro_work\audio_merged.aac" 2>nul
            del /q "temp_gyro_work\concat_*.txt" 2>nul
            del /q "temp_gyro_work\prev_*.png" 2>nul
            del /q "temp_gyro_work\offset.txt" 2>nul

            echo [FERTIG] Gespeichert unter: !FINAL_OUT!
            echo.
        )
    )
)

del /q "temp_gyro_work\*.*" 2>nul
rmdir "temp_gyro_work" 2>nul

if "!FOUND!"=="0" (
    echo [HINWEIS] Im aktuellen Ordner wurden keine .mp4-Dateien gefunden!
    echo Aktueller Ordner: %cd%
    echo Bitte kopieren Sie diese Batch-Datei in den Ordner mit den Rohvideos.
    echo.
)

echo ============================================================================
echo Alle Videos abgeschlossen
echo ============================================================================
pause
exit
