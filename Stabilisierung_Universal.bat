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

if not exist "%GYROFLOW%" (
    echo Bitte waehle im Dialogfenster die Gyroflow.exe aus...
    for /f "delims=" %%I in ('powershell -NoProfile -Command "Add-Type -AssemblyName System.Windows.Forms; $f = New-Object System.Windows.Forms.OpenFileDialog; $f.Title = 'Bitte Gyroflow.exe auswaehlen'; $f.Filter = 'Gyroflow.exe|Gyroflow.exe|Alle Programme (*.exe)|*.exe'; if($f.ShowDialog() -eq 'OK'){ $f.FileName }"') do set "GYROFLOW=%%I"
    set "NEED_SAVE=1"
)
if not exist "%GYROFLOW%" (
    echo [FEHLER] Keine gueltige Gyroflow.exe ausgewaehlt. Abbruch.
    pause
    exit
)

if not exist "%FFMPEG%" (
    echo Bitte waehle im Dialogfenster die ffmpeg.exe aus...
    for /f "delims=" %%I in ('powershell -NoProfile -Command "Add-Type -AssemblyName System.Windows.Forms; $f = New-Object System.Windows.Forms.OpenFileDialog; $f.Title = 'Bitte ffmpeg.exe auswaehlen'; $f.Filter = 'ffmpeg.exe|ffmpeg.exe|Alle Programme (*.exe)|*.exe'; if($f.ShowDialog() -eq 'OK'){ $f.FileName }"') do set "FFMPEG=%%I"
    set "NEED_SAVE=1"
)
if not exist "%FFMPEG%" (
    echo [FEHLER] Keine gueltige ffmpeg.exe ausgewaehlt. Abbruch.
    pause
    exit
)

if not exist "%PRESET%" (
    if exist "%~dp0ego_preset.gyroflow" (
        set "PRESET=%~dp0ego_preset.gyroflow"
        set "NEED_SAVE=1"
    ) else (
        echo Bitte waehle im Dialogfenster die Preset-Datei ego_preset.gyroflow aus...
        for /f "delims=" %%I in ('powershell -NoProfile -Command "Add-Type -AssemblyName System.Windows.Forms; $f = New-Object System.Windows.Forms.OpenFileDialog; $f.Title = 'Bitte ego_preset.gyroflow auswaehlen'; $f.Filter = 'Gyroflow Preset (*.gyroflow)|*.gyroflow|Alle Dateien (*.*)|*.*'; if($f.ShowDialog() -eq 'OK'){ $f.FileName }"') do set "PRESET=%%I"
        set "NEED_SAVE=1"
    )
)
if not exist "%PRESET%" (
    echo [FEHLER] Keine gueltige Preset-Datei ausgewaehlt. Abbruch.
    pause
    exit
)

if "%NEED_SAVE%"=="1" (
    (
        echo GYROFLOW=%GYROFLOW%
        echo FFMPEG=%FFMPEG%
        echo PRESET=%PRESET%
    ) > "%INI_FILE%"
    echo [INFO] Pfade wurden in EGO_3D_Config.ini gespeichert.
)

if not exist "%~dp0Anaglyph_Preview.ps1" (
    echo [FEHLER] Anaglyph_Preview.ps1 fehlt im selben Ordner wie diese Batch-Datei!
    pause
    exit
)

echo Analysiere verfuegbare Grafik-Hardware fuer H.265 Encoding...
set "GPU_MODE=CPU"

"%FFMPEG%" -hide_banner -loglevel error -f lavfi -i color=black:s=256x256:d=0.1 -c:v hevc_nvenc -f null - >nul 2>&1
if not errorlevel 1 (
    set "GPU_MODE=NVENC"
    echo [OK] NVIDIA GPU erkannt ^(hevc_nvenc^).
    goto :gpu_done
)

"%FFMPEG%" -hide_banner -loglevel error -f lavfi -i color=black:s=256x256:d=0.1 -c:v hevc_qsv -f null - >nul 2>&1
if not errorlevel 1 (
    set "GPU_MODE=QSV"
    echo [OK] Intel QuickSync GPU erkannt ^(hevc_qsv^).
    goto :gpu_done
)

"%FFMPEG%" -hide_banner -loglevel error -f lavfi -i color=black:s=256x256:d=0.1 -c:v hevc_amf -f null - >nul 2>&1
if not errorlevel 1 (
    set "GPU_MODE=AMF"
    echo [OK] AMD GPU erkannt ^(hevc_amf^).
    goto :gpu_done
)

echo [INFO] Keine dedizierte GPU-Encoding-Engine erkannt - nutze CPU ^(libx265^).

:gpu_done
echo.

if not exist "stabilized" mkdir "stabilized"
if not exist "temp_gyro_work" mkdir "temp_gyro_work"

set "DONE_SERIES=;"
set "FOUND_ANY=0"

for %%F in (*.mp4) do (
    set "FOUND_ANY=1"
    set "FILENAME=%%~nF"
    set "SERIE=!FILENAME!"

    if "!FILENAME:~-3,1!"=="_" (
        set "TAIL=!FILENAME:~-2!"
        set "IS_NUM=1"
        for /f "delims=0123456789" %%N in ("!TAIL!") do set "IS_NUM=0"
        if "!IS_NUM!"=="1" (
            set "SERIE=!FILENAME:~0,-3!"
        )
    )

    echo !DONE_SERIES! | findstr /c:";!SERIE!;" >nul
    if not errorlevel 1 (
        echo [INFO] Segment %%~nxF gehoert zur bereits verarbeiteten Serie !SERIE! und wird uebersprungen.
    ) else (
        set "DONE_SERIES=!DONE_SERIES!!SERIE!;"
        set "FINAL_OUT=stabilized\!SERIE!_stabilisiert.mp4"

        if exist "!FINAL_OUT!" (
            echo [UEBERSPRUNGEN] !SERIE!_stabilisiert.mp4 existiert bereits.
        ) else (
            echo ============================================================================
            echo Verarbeite Aufnahme-Serie: !SERIE!
            echo ============================================================================

            if exist "temp_gyro_work\*.*" del /q "temp_gyro_work\*.*"

            set /a IDX=0
            set "HAS_AUDIO=0"

            for %%S in ("!SERIE!*.mp4") do (
                set "SEG_NAME=%%~nS"
                set "SEG_SRC=%%~fS"
                set "MATCH=0"

                if /i "!SEG_NAME!"=="!SERIE!" set "MATCH=1"
                if /i "!SEG_NAME:~0,-3!"=="!SERIE!" (
                    if "!SEG_NAME:~-3,1!"=="_" set "MATCH=1"
                )

                if "!MATCH!"=="1" (
                    set "IDX_STR=0!IDX!"
                    set "IDX_STR=!IDX_STR:~-2!"

                    echo [Segment !IDX_STR!] Teile Video %%~nxS in Links, Rechts und Tonspur...
                    start "" /low /b /wait "%FFMPEG%" -y -hide_banner -loglevel warning -stats -i "!SEG_SRC!" -filter_complex "[0:v]crop=1920:1080:0:0[left];[0:v]crop=1920:1080:1920:0[right]" -map "[left]" -c:v libx264 -crf 14 -preset ultrafast -an "temp_gyro_work\raw_l_!IDX_STR!.mp4" -map "[right]" -c:v libx264 -crf 14 -preset ultrafast -an "temp_gyro_work\raw_r_!IDX_STR!.mp4"

                    start "" /low /b /wait "%FFMPEG%" -y -hide_banner -loglevel error -i "!SEG_SRC!" -vn -c:a copy "temp_gyro_work\Audio_!IDX_STR!.aac"
                    if exist "temp_gyro_work\Audio_!IDX_STR!.aac" (
                        for %%A in ("temp_gyro_work\Audio_!IDX_STR!.aac") do (
                            if %%~zA GTR 0 set "HAS_AUDIO=1"
                        )
                    )

                    echo [Segment !IDX_STR!] Stabilisiere linkes Auge mit Gyroflow...
                    "%GYROFLOW%" "temp_gyro_work\raw_l_!IDX_STR!.mp4" -g "!SEG_SRC!" --preset "%PRESET%" -f -p "{ 'synchronization': { 'do_autosync': true, 'initial_offset': -1.0, 'search_size': 2.0 }, 'output': { 'codec': 'H.265/HEVC', 'bitrate': 120, 'use_gpu': true, 'audio': false } }"

                    echo [Segment !IDX_STR!] Stabilisiere rechtes Auge mit Gyroflow...
                    "%GYROFLOW%" "temp_gyro_work\raw_r_!IDX_STR!.mp4" -g "!SEG_SRC!" --preset "%PRESET%" -f -p "{ 'synchronization': { 'do_autosync': true, 'initial_offset': -1.0, 'search_size': 2.0 }, 'output': { 'codec': 'H.265/HEVC', 'bitrate': 120, 'use_gpu': true, 'audio': false } }"

                    if not exist "temp_gyro_work\raw_l_!IDX_STR!_stabilized.mp4" (
                        echo [FEHLER] Gyroflow hat keine stabilisierte Datei fuer Segment !IDX_STR! erzeugt!
                        pause
                        exit
                    )

                    move /y "temp_gyro_work\raw_l_!IDX_STR!_stabilized.mp4" "temp_gyro_work\Links_!IDX_STR!.mp4" >nul
                    move /y "temp_gyro_work\raw_r_!IDX_STR!_stabilized.mp4" "temp_gyro_work\Rechts_!IDX_STR!.mp4" >nul

                    del /q "temp_gyro_work\raw_l_!IDX_STR!.mp4" 2>nul
                    del /q "temp_gyro_work\raw_r_!IDX_STR!.mp4" 2>nul

                    set /a IDX+=1
                )
            )

            if !IDX! GTR 1 (
                echo [Zusammenfuehren] Verkette !IDX! stabilisierte Teil-Clips und Tonspuren nahtlos...
                if exist "temp_gyro_work\concat_l.txt" del /q "temp_gyro_work\concat_l.txt"
                if exist "temp_gyro_work\concat_r.txt" del /q "temp_gyro_work\concat_r.txt"
                if exist "temp_gyro_work\concat_a.txt" del /q "temp_gyro_work\concat_a.txt"

                set /a LAST_IDX=!IDX!-1
                for /l %%K in (0,1,!LAST_IDX!) do (
                    set "K_STR=0%%K"
                    set "K_STR=!K_STR:~-2!"
                    echo file 'Links_!K_STR!.mp4'>> "temp_gyro_work\concat_l.txt"
                    echo file 'Rechts_!K_STR!.mp4'>> "temp_gyro_work\concat_r.txt"
                    if exist "temp_gyro_work\Audio_!K_STR!.aac" (
                        echo file 'Audio_!K_STR!.aac'>> "temp_gyro_work\concat_a.txt"
                    )
                )

                start "" /low /b /wait "%FFMPEG%" -y -hide_banner -loglevel warning -f concat -safe 0 -i "temp_gyro_work\concat_l.txt" -c copy "temp_gyro_work\left_merged.mp4"
                start "" /low /b /wait "%FFMPEG%" -y -hide_banner -loglevel warning -f concat -safe 0 -i "temp_gyro_work\concat_r.txt" -c copy "temp_gyro_work\right_merged.mp4"
                if "!HAS_AUDIO!"=="1" (
                    start "" /low /b /wait "%FFMPEG%" -y -hide_banner -loglevel warning -f concat -safe 0 -i "temp_gyro_work\concat_a.txt" -c copy "temp_gyro_work\audio_merged.aac"
                )
            ) else (
                move /y "temp_gyro_work\Links_00.mp4" "temp_gyro_work\left_merged.mp4" >nul
                move /y "temp_gyro_work\Rechts_00.mp4" "temp_gyro_work\right_merged.mp4" >nul
                if exist "temp_gyro_work\Audio_00.aac" (
                    move /y "temp_gyro_work\Audio_00.aac" "temp_gyro_work\audio_merged.aac" >nul
                )
            )

            echo [Vorschau] Extrahiere Vorschaubilder fuer 3D-Scheinfenster-Abgleich...
            "%FFMPEG%" -y -hide_banner -loglevel error -ss 00:00:01 -i "temp_gyro_work\left_merged.mp4" -frames:v 1 "temp_gyro_work\prev_l.png"
            "%FFMPEG%" -y -hide_banner -loglevel error -ss 00:00:01 -i "temp_gyro_work\right_merged.mp4" -frames:v 1 "temp_gyro_work\prev_r.png"
            if not exist "temp_gyro_work\prev_l.png" (
                "%FFMPEG%" -y -hide_banner -loglevel error -i "temp_gyro_work\left_merged.mp4" -frames:v 1 "temp_gyro_work\prev_l.png"
                "%FFMPEG%" -y -hide_banner -loglevel error -i "temp_gyro_work\right_merged.mp4" -frames:v 1 "temp_gyro_work\prev_r.png"
            )

            echo Bitte im Vorschaufenster Scheinfenster, Hoehe und Rollwinkel einstellen...
            powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Anaglyph_Preview.ps1" -VideoName "!SERIE!"

            set "CROP_W=1920"
            set "CROP_H=1080"
            set "L_SRC_X=0"
            set "L_SRC_Y=0"
            set "R_SRC_X=0"
            set "R_SRC_Y=0"
            set "RADL=0"
            set "RADR=0"
            set "ZOOM=1.0"

            if exist "temp_gyro_work\offset.txt" (
                for /f "tokens=1-9" %%A in (temp_gyro_work\offset.txt) do (
                    set "CROP_W=%%A"
                    set "CROP_H=%%B"
                    set "L_SRC_X=%%C"
                    set "L_SRC_Y=%%D"
                    set "R_SRC_X=%%E"
                    set "R_SRC_Y=%%F"
                    set "RADL=%%G"
                    set "RADR=%%H"
                    set "ZOOM=%%I"
                )
            )

            set "VF_CHAIN=[0:v]rotate=!RADL!:bilinear=1:ow=iw:oh=ih,scale=iw*!ZOOM!:ih*!ZOOM!:flags=lanczos,crop=1920:1080:(iw-1920)/2:(ih-1080)/2,crop=!CROP_W!:!CROP_H!:!L_SRC_X!:!L_SRC_Y!,scale=1920:1080:flags=lanczos[lp];[1:v]rotate=!RADR!:bilinear=1:ow=iw:oh=ih,scale=iw*!ZOOM!:ih*!ZOOM!:flags=lanczos,crop=1920:1080:(iw-1920)/2:(ih-1080)/2,crop=!CROP_W!:!CROP_H!:!R_SRC_X!:!R_SRC_Y!,scale=1920:1080:flags=lanczos[rp];[lp][rp]hstack=inputs=2,setdar=16/9[v]"

            echo [Final] Rendere gesamtes 3D-Video via !GPU_MODE! als 3840x1080 mit 16:9-Tag...

            if "!HAS_AUDIO!"=="1" (
                if "!GPU_MODE!"=="NVENC" (
                    start "" /low /b /wait "%FFMPEG%" -y -hide_banner -loglevel warning -stats -i "temp_gyro_work\left_merged.mp4" -i "temp_gyro_work\right_merged.mp4" -i "temp_gyro_work\audio_merged.aac" -filter_complex "!VF_CHAIN!" -map "[v]" -map 2:a -c:v hevc_nvenc -preset p7 -cq 20 -g 60 -tag:v hvc1 -c:a copy "!FINAL_OUT!"
                ) else if "!GPU_MODE!"=="QSV" (
                    start "" /low /b /wait "%FFMPEG%" -y -hide_banner -loglevel warning -stats -i "temp_gyro_work\left_merged.mp4" -i "temp_gyro_work\right_merged.mp4" -i "temp_gyro_work\audio_merged.aac" -filter_complex "!VF_CHAIN!" -map "[v]" -map 2:a -c:v hevc_qsv -global_quality 20 -g 60 -tag:v hvc1 -c:a copy "!FINAL_OUT!"
                ) else if "!GPU_MODE!"=="AMF" (
                    start "" /low /b /wait "%FFMPEG%" -y -hide_banner -loglevel warning -stats -i "temp_gyro_work\left_merged.mp4" -i "temp_gyro_work\right_merged.mp4" -i "temp_gyro_work\audio_merged.aac" -filter_complex "!VF_CHAIN!" -map "[v]" -map 2:a -c:v hevc_amf -quality quality -qp_i 20 -qp_p 20 -g 60 -tag:v hvc1 -c:a copy "!FINAL_OUT!"
                ) else (
                    start "" /low /b /wait "%FFMPEG%" -y -hide_banner -loglevel warning -stats -i "temp_gyro_work\left_merged.mp4" -i "temp_gyro_work\right_merged.mp4" -i "temp_gyro_work\audio_merged.aac" -filter_complex "!VF_CHAIN!" -map "[v]" -map 2:a -c:v libx265 -crf 19 -preset medium -g 60 -tag:v hvc1 -c:a copy "!FINAL_OUT!"
                )
            ) else (
                if "!GPU_MODE!"=="NVENC" (
                    start "" /low /b /wait "%FFMPEG%" -y -hide_banner -loglevel warning -stats -i "temp_gyro_work\left_merged.mp4" -i "temp_gyro_work\right_merged.mp4" -filter_complex "!VF_CHAIN!" -map "[v]" -c:v hevc_nvenc -preset p7 -cq 20 -g 60 -tag:v hvc1 "!FINAL_OUT!"
                ) else if "!GPU_MODE!"=="QSV" (
                    start "" /low /b /wait "%FFMPEG%" -y -hide_banner -loglevel warning -stats -i "temp_gyro_work\left_merged.mp4" -i "temp_gyro_work\right_merged.mp4" -filter_complex "!VF_CHAIN!" -map "[v]" -c:v hevc_qsv -global_quality 20 -g 60 -tag:v hvc1 "!FINAL_OUT!"
                ) else if "!GPU_MODE!"=="AMF" (
                    start "" /low /b /wait "%FFMPEG%" -y -hide_banner -loglevel warning -stats -i "temp_gyro_work\left_merged.mp4" -i "temp_gyro_work\right_merged.mp4" -filter_complex "!VF_CHAIN!" -map "[v]" -c:v hevc_amf -quality quality -qp_i 20 -qp_p 20 -g 60 -tag:v hvc1 "!FINAL_OUT!"
                ) else (
                    start "" /low /b /wait "%FFMPEG%" -y -hide_banner -loglevel warning -stats -i "temp_gyro_work\left_merged.mp4" -i "temp_gyro_work\right_merged.mp4" -filter_complex "!VF_CHAIN!" -map "[v]" -c:v libx265 -crf 19 -preset medium -g 60 -tag:v hvc1 "!FINAL_OUT!"
                )
            )

            del /q "temp_gyro_work\*.*" 2>nul
            echo [FERTIG] Gespeichert unter: !FINAL_OUT!
            echo.
        )
    )
)

if "!FOUND_ANY!"=="0" (
    echo [HINWEIS] Keine MP4-Dateien in diesem Verzeichnis gefunden.
)

rmdir "temp_gyro_work" 2>nul
echo ============================================================================
echo Alle Videos abgeschlossen
echo ============================================================================
pause
exit
