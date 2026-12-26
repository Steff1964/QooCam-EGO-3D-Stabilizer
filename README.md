
QooCam-EGO-3D-Stabilizer

Batch tool for Kandao QooCam EGO 3D videos on Windows 10/11: stabilizes left and right views synchronously using Gyroflow, merges split camera segments seamlessly, provides an interactive Red-Cyan Anaglyph alignment window (parallax, vertical offset, and roll angle), and exports high-quality H.265 (HEVC) files with stereo audio.

Features

• True 3D Stabilization via Gyroflow: Splits 3840×1080 Full-SBS clips into left/right views, stabilizes both identically using the original video's embedded gyro telemetry (-950 ms sync offset & lens profile included in ego_preset.gyroflow), and recombines them.
• Automatic Segment Concatenation: Detects multi-part camera recordings split at ~3.5 GB (_01.mp4, _02.mp4, etc.) and merges them seamlessly before final rendering.
• Interactive Anaglyph Alignment GUI:
	• Live Red-Cyan Anaglyph preview with C#-accelerated rendering.
	• Symmetrical adjustment of Horizontal Parallax (X), Vertical Offset (Y), and Roll Angle (phi in 0.1° steps).
	• Controls via sliders, fine-tuning buttons (-2/+2, -0.1/+0.1), direct numeric input, or keyboard (W/A/S/D + Q/E).
	• 10-second auto-start countdown for unattended batch processing (automatically pauses on any user input).
	• Saves per-video offsets (<Videoname>_versatz.txt) and supports reusable defaults (Default-Versatz.txt via Read Default / Save Default / Read Versatz).
• Universal Hardware Detection: Automatically detects NVIDIA NVENC, Intel QuickSync, or AMD AMF for fast H.265 hardware encoding—or falls back cleanly to CPU (libx265) on any PC.
• Ready for 3D Projectors & Players: Outputs 3840×1080 H.265 (hvc1) tagged as 16:9 Half-SBS (easily adjustable to 32:9 in the batch file if needed).

Requirements

1. Windows 10 or Windows 11
2. Gyroflow (v1.6.0 or newer)
3. FFmpeg (with H.265 support)

Quick Start

1. Download all files from this repository (Stabilisierung_Universal.bat, Anaglyph_Preview.ps1, ego_preset.gyroflow, last_versatz.txt) and copy them into the folder containing your raw QooCam EGO .mp4 files.
2. Double-click Stabilisierung_Universal.bat.
3. First-time setup: If the paths to Gyroflow.exe, ffmpeg.exe, or ego_preset.gyroflow are not found yet, a file dialog will automatically ask you to select them once and save your paths to EGO_3D_Config.ini.
4. 3D Alignment: After Gyroflow stabilizes the left and right eye, the Anaglyph preview opens:
	• Align the foreground window/parallax (X), height (Y), and roll (phi) until red/cyan fringes match your desired zero-plane.
	• Press Enter or click Übernehmen to start final rendering (or wait 10 seconds for automatic batch continuation).
5. Finished videos and their corresponding _versatz.txt files are saved in the stabilized subfolder.

Deutsche Anleitung

Windows-Stapelverarbeitung für Kandao QooCam EGO 3D-Videos: Stabilisiert linkes und rechtes Auge synchron über Gyroflow, fügt geteilte Kamera-Segmente nahtlos zusammen, bietet ein interaktives Rot-Cyan-Anaglyph-Abgleichfenster (Scheinfenster/Parallaxe, Höhe und Rollwinkel) und exportiert platzsparende H.265 (HEVC)-Dateien mit Original-Stereoton.

Funktionen im Überblick

• Echte 3D-Stabilisierung mit Gyroflow: Teilt 3840×1080 Full-SBS-Videos in linkes und rechtes Teilbild, stabilisiert beide identisch mithilfe der eingebetteten Gyro-Daten (inklusive -950 ms Sync-Offset und Linsenprofil in ego_preset.gyroflow) und setzt sie wieder zusammen.
• Nahtlose Segment-Verkettung: Erkennt automatisch zusammengehörige Teilaufnahmen ab ~3,5 GB (_01.mp4, _02.mp4 usw.) und verbindet sie vor dem finalen Rendering ohne Übergangssprung.
• Interaktiver 3D-Abgleich (Anaglyph-Vorschau):
	• Symmetrische Korrektur von Scheinfenster (X), Höhenversatz (Y) und Rollwinkel (phi in 0,1°-Schritten).
	• Bedienung wahlweise per Schieberegler, Feinjustage-Buttons (-2/+2, -0.1/+0.1), direkter Zahleneingabe oder Tastatur (W/A/S/D sowie Q/E).
	• 10-Sekunden-Countdown für unbeaufsichtigte Stapelverarbeitung (stoppt sofort bei jeder manuellen Eingabe).
	• Speichert zu jedem Video die genutzten Werte (<Videoname>_versatz.txt) und unterstützt eigene Standardwerte (Default-Versatz.txt über Read Default / Save Default / Read Versatz).
• Universelle Hardware-Erkennung: Erkennt automatisch NVIDIA NVENC, Intel QuickSync oder AMD AMF für schnelles H.265-Hardware-Encoding – und weicht auf Rechnern ohne dedizierte GPU automatisch auf CPU-Encoding (libx265) aus.
• 3D-Beamer- & Player-kompatibel: Gibt 3840×1080 H.265 (hvc1) mit 16:9-Seitenverhältnis-Tag aus (lässt sich bei Bedarf in der .bat-Datei unter setdar= auf 32/9 ändern).

Kurzanleitung

1. Alle Dateien (Stabilisierung_Universal.bat, Anaglyph_Preview.ps1, ego_preset.gyroflow, last_versatz.txt) in den Ordner mit den rohen QooCam-EGO-Videos kopieren.
2. Stabilisierung_Universal.bat per Doppelklick starten.
3. Ersteinrichtung: Beim ersten Start öffnet sich automatisch ein Dateiauswahl-Dialog für Gyroflow.exe, ffmpeg.exe und ego_preset.gyroflow. Die Pfade werden dauerhaft in EGO_3D_Config.ini gespeichert.
4. 3D-Abgleich: Nach der Stabilisierung öffnet sich das Vorschaufenster. Scheinfenster (X), Höhe (Y) und Verdrehung (phi) anpassen und mit Enter (oder Übernehmen) bestätigen.
5. Die fertigen Videos samt _versatz.txt landen im Unterordner stabilized.

Credits

• Lens calibration profile included in ego_preset.gyroflow originally created by Eddy (Gyroflow Issue #897).
