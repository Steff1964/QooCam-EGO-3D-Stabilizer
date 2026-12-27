Kandao QooCam EGO – 3D Gyroflow & Stereo Alignment Pipeline

German version below / Deutsche Version weiter unten

English

Fully automated Windows Batch and PowerShell pipeline for electronic image stabilization (EIS) and precision 3D stereo alignment of Kandao QooCam EGO footage (3840×1080 @ 60 fps, Full Side-by-Side).

Key Features

• Automatic Path Configuration (EGO_3D_Config.ini): On first launch, Windows file dialogs let you select Gyroflow.exe, ffmpeg.exe, and ego_preset.gyroflow. All paths are stored persistently.
• Seamless Multi-Segment Joining: Long recordings automatically split by the camera after ~10 minutes (_01.mp4, _02.mp4, etc.) are automatically detected, stabilized per segment, and merged seamlessly without audio or video drift.
• Lossless Stereo Audio: The camera's original 48 kHz AAC stereo track is passed through untouched via -c:a copy.
• Interactive Red-Cyan Anaglyph Preview (Anaglyph_Preview.ps1):
	• Live fine-tuning of Stereo Window / Horizontal Offset (X), Vertical Alignment (Y), and Roll Angle (degrees).
	• Automatic safety zoom prevents black borders after rotation or shifting.
	• 10-Second Countdown & Auto-Save: Clicking Apply (or waiting 10 seconds) saves your alignment parameters to stabilized\<VideoName>_versatz.txt and reloads them automatically on subsequent runs.
• Hardware-Accelerated Full-SBS Export (VBR HQ):
	• Automatic encoder detection for NVIDIA NVENC, Intel QuickSync (QSV), AMD AMF, plus CPU fallback (libx265).
	• Exports at full pixel resolution (3840×1080, true 1080p per eye) using H.265 VBR HQ (-rc vbr -cq 19 -b:v 0 -maxrate 40M) with 16:9 display aspect ratio and stereo_mode=left_right metadata.
• Smart Resume & Auto Cleanup: Completed intermediate files in temp_gyro_work are reused if a run is interrupted, and the temporary folder is automatically cleaned up after a successful export.

Required Files

Place these three files in your working video directory:
1. Stabilisierung_Universal.bat – Main batch processing pipeline
2. Anaglyph_Preview.ps1 – Interactive 3D alignment GUI (Windows PowerShell / WPF)
3. ego_preset.gyroflow – Tuned Gyroflow stabilization profile for smooth 3D pans without zoom pumping

Quick Start

1. Copy your QooCam EGO .mp4 files along with Stabilisierung_Universal.bat, Anaglyph_Preview.ps1, and ego_preset.gyroflow into a folder.
2. Double-click Stabilisierung_Universal.bat.
3. On first run, select your local paths for Gyroflow.exe, ffmpeg.exe, and ego_preset.gyroflow.
4. Once Gyroflow finishes stabilizing, the Anaglyph Preview window opens automatically:
	• Adjust Horizontal (X), Vertical (Y), and Roll if needed and click Übernehmen (Apply) (or wait 10 seconds to auto-apply saved values).
5. Finished 3D videos and their corresponding *_versatz.txt files are saved in the stabilized\ subfolder.

Recommended Playback Settings

• Set output resolution to 4K (3840×2160): Because the pipeline preserves the full 3840×1080 SBS pixel width, outputting at 4K (e.g., via Stereoscopic Player to a 3D projector or 3D TV) retains the full 1920×1080 resolution per eye without horizontal scaling loss.
• Set refresh rate to 120 Hz: For 60 fps (59.94 fps) footage, 120 Hz output cuts frame-pacing intervals down to 8.33 ms and visibly eliminates micro-stutter during camera pans compared to 60 Hz.

Deutsch

Vollautomatisierte Windows-Batch- und PowerShell-Pipeline zur elektronischen Bildstabilisierung (EIS) und präzisen 3D-Stereo-Ausrichtung von Aufnahmen der Kandao QooCam EGO (3840×1080 @ 60 fps, Full Side-by-Side).

Funktionsumfang

• Automatisches Pfad-Setup (EGO_3D_Config.ini): Beim ersten Start öffnet sich ein Windows-Dateidialog zur Auswahl von Gyroflow.exe, ffmpeg.exe und ego_preset.gyroflow. Alle Pfade werden dauerhaft gespeichert.
• Nahtlose Segment-Verkettung: Lange Aufnahmen, die von der Kamera nach ~10 Minuten automatisch in _01.mp4, _02.mp4 usw. aufgeteilt werden, werden automatisch erkannt, einzeln stabilisiert und ohne Bild- oder Tonversatz zu einer durchgehenden Datei zusammengefügt.
• Verlustfreier Stereoton: Die originale AAC-Stereotonspur (48 kHz) der Kamera wird per -c:a copy ohne Neukodierung übernommen.
• Interaktive Rot-Cyan-Anaglyph-Vorschau (Anaglyph_Preview.ps1):
	• Live-Ausrichtung von Scheinfenster (Horizontal X), Höhenversatz (Vertikal Y) und Rollwinkel (Verdrehung in Grad).
	• Automatischer Sicherheits-Zoom verhindert schwarze Ränder bei Korrekturen.
	• 10-Sekunden-Countdown & Auto-Save: Bei einem Klick auf Übernehmen (oder automatisch nach 10 Sekunden) werden die Korrekturwerte im Unterordner stabilized\<Videoname>_versatz.txt gespeichert und bei zukünftigen Durchläufen direkt wieder geladen.
• Hardware-beschleunigter Full-SBS-Export (VBR HQ):
	• Automatische Erkennung von NVIDIA NVENC, Intel QuickSync (QSV), AMD AMF sowie CPU-Fallback (libx265).
	• Export in voller Pixelauflösung (3840×1080, 1080p pro Auge) im H.265 VBR-HQ-Modus (-rc vbr -cq 19 -b:v 0 -maxrate 40M) inklusive 16:9-Display-Flag und stereo_mode=left_right-Metadaten.
• Smart-Resume & Auto-Cleanup: Bereits abgeschlossene Zwischenschritte in temp_gyro_work werden bei einem Abbruch wiederverwendet; nach erfolgreichem Export räumt das Skript den temporären Arbeitsordner selbstständig auf.

Benötigte Dateien im Projektordner

Lege folgende drei Dateien in deinen Video-Ordner:
1. Stabilisierung_Universal.bat – Hauptskript der Verarbeitungspipeline
2. Anaglyph_Preview.ps1 – Interaktives 3D-Ausrichtungsfenster (Windows PowerShell / WPF)
3. ego_preset.gyroflow – Optimiertes Gyroflow-Profil (sanftes Smoothness- und Horizon-Lock-Tuning für ruhige 3D-Schwenks ohne Pumpen)

Schnellstart

1. Kopiere die Original-.mp4-Dateien der QooCam EGO zusammen mit Stabilisierung_Universal.bat, Anaglyph_Preview.ps1 und ego_preset.gyroflow in einen Arbeitsordner.
2. Starte Stabilisierung_Universal.bat per Doppelklick.
3. Wähle beim allerersten Start einmalig deine lokalen Pfade zu Gyroflow.exe, ffmpeg.exe und ego_preset.gyroflow aus.
4. Nach der Gyroflow-Stabilisierung öffnet sich automatisch das Anaglyph-Vorschaufenster:
	• Passe bei Bedarf Scheinfenster (X), Höhe (Y) und Verdrehung an und klicke auf Übernehmen (oder warte 10 Sekunden, falls bereits gespeicherte Werte geladen wurden).
5. Die fertigen 3D-Videos sowie die zugehörigen *_versatz.txt-Dateien landen automatisch im Unterordner stabilized\.


Empfohlene Wiedergabe-Einstellungen (Praxis-Tipp)

• Ausgabeauflösung auf 4K (3840×2160) stellen: Da die Pipeline die volle Full-SBS-Pixelbreite (3840×1080) beibehält, bleibt bei einer 4K-Ausgabe (z. B. im Stereoscopic Player auf 3D-Beamer oder 3D-TV) die volle 1920×1080-Auflösung pro Auge ohne horizontalen Schärfeverlust erhalten.
• Bildwiederholfrequenz auf 120 Hz stellen: Bei 60-fps-Aufnahmen (bzw. 59,94 fps) reduziert eine Ausgabe mit 120 Hz das Frame-Pacing-Timing auf 8,33 ms und eliminiert feine Mikroruckler bei Kameraschwenks deutlich sichtbar im Vergleich zu 60 Hz.
