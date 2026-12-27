# Kandao QooCam EGO – 3D Gyroflow & Stereo Alignment Pipeline

*German version below / Deutsche Version weiter unten*

---

## English

Fully automated two-phase Windows Batch and PowerShell pipeline for electronic image stabilization (EIS) and precision 3D stereo alignment of **Kandao QooCam EGO** footage (3840x1080 @ 60 fps, Full Side-by-Side).

### Prerequisites

Before running the pipeline, make sure the following free tools are installed on your Windows system:

1. **Gyroflow (v1.7.1 or newer):** Used to read the camera's internal IMU telemetry and stabilize both eye streams independently using GPU acceleration.
   * Official Download: [gyroflow.xyz](https://gyroflow.xyz/)
2. **FFmpeg (including `ffprobe`):** Used for splitting left/right eye streams, lossless audio extraction, seamless segment concatenation, stereo alignment, and hardware-accelerated H.265 encoding.
   * Official Download: [ffmpeg.org/download.html](https://ffmpeg.org/download.html) (Windows builds via [gyan.dev](https://www.gyan.dev/ffmpeg/builds/) or [BtbN](https://github.com/BtbN/FFmpeg-Builds/releases))
3. **Windows PowerShell (built into Windows 10/11):** Required for the interactive WPF Red-Cyan Anaglyph alignment GUI (`Anaglyph_Preview.ps1`).

### Key Features

* **Automatic Path Configuration (`EGO_3D_Config.ini`):** On first launch, native Windows file dialogs let you locate `Gyroflow.exe`, `ffmpeg.exe`, and `ego_preset.gyroflow`. All paths are saved persistently for future runs.
* **Intelligent Gyro-Telemetry & Duplicate Detection:**
  * Automatically checks each recording for embedded IMU sensor data (`> 1000 bytes` telemetry) and matching recording timestamps (`YYYYMMDD_HHMMSS`).
  * Distinguishes **unprocessed camera originals** from **copies already stabilized or aligned inside the QooCam EGO / QooCam App**.
* **Fast Single-Key Interactive Workflow (Phase 1):**
  * No `Enter` key required—single keypress menus guide you through every clip before any heavy rendering starts:
  * **For Camera Originals (`[A / U]`):** Press **`A`** to align in the preview window and add to the render queue, or **`U`** to skip.
  * **For In-Camera Processed Copies (`[S / L / A / U]`):** Press **`S`** to move to `Stabilized_in_Cam\`, **`L`** to move to `Aligned_in_Cam\`, **`A`** to align and render **without** double-stabilizing via Gyroflow, or **`U`** to skip.
* **Interactive Red-Cyan Anaglyph Preview (`Anaglyph_Preview.ps1`):**
  * Live adjustment of **Stereo Window / Horizontal Offset (X)**, **Vertical Alignment (Y)**, and **Roll Angle (degrees)**.
  * Automatic safety zoom prevents black borders after rotation or shifting.
  * **10-Second Countdown & Auto-Save:** Clicking *Übernehmen (Apply)* or letting the 10-second timer finish saves your parameters to `stabilized\<VideoName>_versatz.txt` and automatically reloads them on future runs.
* **Unattended Batch Rendering (Phase 2):**
  * Once all clips are queued, Phase 2 runs completely unattended.
  * **Seamless Multi-Segment Joining:** Long recordings automatically split by the camera after ~10 minutes (`_01.mp4`, `_02.mp4`, etc.) are stabilized per segment and merged seamlessly without audio or video drift.
  * **Lossless Stereo Audio:** Passes through the camera's original 48 kHz AAC stereo track untouched (`-c:a copy`).
  * **Hardware-Accelerated Full-SBS VBR HQ Export:** Automatically detects **NVIDIA NVENC**, **Intel QuickSync (QSV)**, **AMD AMF**, or falls back to **CPU (`libx265`)**, exporting full **3840x1080** (`1080p` per eye) in **H.265 VBR HQ** (`-rc vbr -cq 17 -b:v 0 -maxrate 50M`) with `16:9` display aspect ratio and `stereo_mode=left_right` metadata.
* **Smart Resume & Auto Cleanup:** Reuses completed intermediate files in `temp_gyro_work` if a batch is interrupted, and cleans up temporary files automatically once export succeeds.

### Repository Files

Place these three files in your working video directory:

1. `Stabilisierung_Universal.bat` – Main two-phase batch processing pipeline
2. `Anaglyph_Preview.ps1` – Interactive 3D stereo alignment GUI (Windows PowerShell / WPF)
3. `ego_preset.gyroflow` – Tuned Gyroflow stabilization profile for smooth 3D pans without zoom pumping

### Quick Start

1. Copy your QooCam EGO `.mp4` recordings together with `Stabilisierung_Universal.bat`, `Anaglyph_Preview.ps1`, and `ego_preset.gyroflow` into a folder.
2. Double-click **`Stabilisierung_Universal.bat`**.
3. On first launch, select your local paths for `Gyroflow.exe`, `ffmpeg.exe`, and `ego_preset.gyroflow`.
4. **Phase 1:** Follow the single-key prompts (`A`, `S`, `L`, or `U`) to sort copies and align all queued videos in the Anaglyph window one after another.
5. **Phase 2:** Sit back while the pipeline stabilizes, merges, aligns, and exports all queued clips into the **`stabilized\`** subfolder.

### Recommended Playback Settings

* **Set output resolution to 4K (3840x2160):** Because the pipeline preserves the full **3840x1080** SBS pixel width, outputting at 4K (e.g., via *Stereoscopic Player* to a 3D projector or 3D TV) retains the full **1920x1080 resolution per eye** without horizontal scaling loss.
* **Set refresh rate to 120 Hz:** For 60 fps (59.94 fps) footage, **120 Hz** output reduces frame-pacing intervals to 8.33 ms and visibly eliminates micro-stutter during camera pans compared to 60 Hz.

---

## Deutsch

Vollautomatisierte zweiphasige Windows-Batch- und PowerShell-Pipeline zur elektronischen Bildstabilisierung (EIS) und präzisen 3D-Stereo-Ausrichtung von Aufnahmen der **Kandao QooCam EGO** (3840x1080 @ 60 fps, Full Side-by-Side).

### Voraussetzungen (Prerequisites)

Vor der ersten Nutzung müssen folgende kostenlose Programme auf deinem Windows-PC installiert sein:

1. **Gyroflow (v1.7.1 oder neuer):** Liest die internen IMU-Sensordaten der Kamera aus und stabilisiert beide Augen-Streams GPU-beschleunigt.
   * Offizieller Download: [gyroflow.xyz](https://gyroflow.xyz/)
2. **FFmpeg (inklusive `ffprobe`):** Übernimmt das Trennen von linkem/rechtem Auge, die verlustfreie Ton-Extraktion, das nahtlose Zusammenfügen langer Segmente, die 3D-Ausrichtung sowie das hardwarebeschleunigte H.265-Encoding.
   * Offizieller Download: [ffmpeg.org/download.html](https://ffmpeg.org/download.html) (Windows-Builds z. B. über [gyan.dev](https://www.gyan.dev/ffmpeg/builds/) oder [BtbN](https://github.com/BtbN/FFmpeg-Builds/releases))
3. **Windows PowerShell (in Windows 10/11 integriert):** Wird für die interaktive Rot-Cyan-Anaglyph-Vorschau (`Anaglyph_Preview.ps1`) benötigt.

### Funktionsumfang

* **Automatisches Pfad-Setup (`EGO_3D_Config.ini`):** Beim ersten Start öffnen sich Windows-Dateidialoge zur Auswahl von `Gyroflow.exe`, `ffmpeg.exe` und `ego_preset.gyroflow`. Alle Pfade werden dauerhaft gespeichert.
* **Intelligente Gyro-Telemetrie- & Kopien-Erkennung:**
  * Prüft jede Aufnahme automatisch auf eingebettete IMU-Sensordaten (`> 1000 Bytes` Telemetrie) sowie auf doppelte Aufnahme-Zeitstempel (`YYYYMMDD_HHMMSS`).
  * Unterscheidet zuverlässig zwischen **unbearbeiteten Originalaufnahmen** und **Kopien, die bereits in der QooCam EGO oder QooCam-App stabilisiert bzw. ausgerichtet wurden**.
* **Schneller Einzel-Tastendruck-Workflow (Phase 1):**
  * Kein Bestätigen mit `Enter` nötig – alle Clips werden vor dem eigentlichen Rendern blitzschnell per einzelnem Tastendruck vorsortiert und ausgerichtet:
  * **Bei Kamera-Originalen (`[A / U]`):** **`A`** öffnet direkt das Ausrichtungsfenster und fügt den Clip zur Render-Warteschlange hinzu, **`U`** überspringt die Datei.
  * **Bei bereits in der Kamera bearbeiteten Kopien (`[S / L / A / U]`):** **`S`** verschiebt in den Unterordner `Stabilized_in_Cam\`, **`L`** verschiebt in `Aligned_in_Cam\`, **`A`** richtet das Video aus und rendert es **ohne** doppelte Gyroflow-Stabilisierung mit, **`U`** überspringt die Datei.
* **Interaktive Rot-Cyan-Anaglyph-Vorschau (`Anaglyph_Preview.ps1`):**
  * Live-Feinjustierung von **Scheinfenster (Horizontal X)**, **Höhenversatz (Vertikal Y)** und **Rollwinkel (Verdrehung in Grad)**.
  * Automatischer Sicherheits-Zoom verhindert schwarze Ränder nach Drehung oder Verschiebung.
  * **10-Sekunden-Countdown & Auto-Save:** Ein Klick auf *Übernehmen* (oder Ablauf des 10-Sekunden-Timers) speichert deine Werte in `stabilized\<Videoname>_versatz.txt` und lädt sie bei späteren Durchläufen automatisch wieder.
* **Unbeaufsichtigter Batch-Export (Phase 2):**
  * Sobald alle Clips in der Warteschlange liegen, arbeitet Phase 2 komplett selbstständig ohne deine Anwesenheit am Rechner.
  * **Nahtlose Segment-Verkettung:** Lange Aufnahmen, die von der Kamera nach ~10 Minuten automatisch in `_01.mp4`, `_02.mp4` usw. geteilt werden, werden einzeln stabilisiert und ohne Bild- oder Tonversatz zusammengefügt.
  * **Verlustfreier Stereoton:** Die originale 48-kHz-AAC-Stereotonspur der Kamera wird per `-c:a copy` ohne Neukodierung übernommen.
  * **Hardware-beschleunigter Full-SBS VBR-HQ-Export:** Erkennt automatisch **NVIDIA NVENC**, **Intel QuickSync (QSV)**, **AMD AMF** oder nutzt als Fallback die **CPU (`libx265`)** und exportiert in voller Pixelauflösung (**3840x1080**, echte `1080p` pro Auge) im **H.265 VBR-HQ-Modus** (`-rc vbr -cq 17 -b:v 0 -maxrate 50M`) inklusive `16:9`-Anzeigeformat und `stereo_mode=left_right`-Metadaten.
* **Smart-Resume & Auto-Cleanup:** Bereits fertige Zwischenschritte in `temp_gyro_work` werden nach einem Abbruch wiederverwendet; nach erfolgreichem Export räumt das Skript den temporären Arbeitsordner automatisch auf.

### Benötigte Dateien im Projektordner

Lege folgende drei Dateien in deinen Video-Arbeitsordner:

1. `Stabilisierung_Universal.bat` – Hauptskript der zweiphasigen Verarbeitungspipeline
2. `Anaglyph_Preview.ps1` – Interaktives 3D-Ausrichtungsfenster (Windows PowerShell / WPF)
3. `ego_preset.gyroflow` – Optimiertes Gyroflow-Profil für ruhige 3D-Schwenks ohne Zoom-Pumpen

### Schnellstart

1. Kopiere deine Original-`.mp4`-Dateien der QooCam EGO zusammen mit `Stabilisierung_Universal.bat`, `Anaglyph_Preview.ps1` und `ego_preset.gyroflow` in einen Ordner.
2. Starte **`Stabilisierung_Universal.bat`** per Doppelklick.
3. Wähle beim ersten Start einmalig deine lokalen Pfade zu `Gyroflow.exe`, `ffmpeg.exe` und `ego_preset.gyroflow` aus.
4. **Phase 1:** Sortiere Kopien per Einzel-Tastendruck (`A`, `S`, `L` oder `U`) und richte alle gewünschten Videos direkt hintereinander im Anaglyph-Vorschaufenster aus.
5. **Phase 2:** Lasse den PC anschließend vollautomatisch alle Clips stabilisieren, verketten, ausrichten und in den Unterordner **`stabilized\`** exportieren.

### Empfohlene Wiedergabe-Einstellungen (Praxis-Tipp)

* **Ausgabeauflösung auf 4K (3840x2160) stellen:** Da die Pipeline die volle Full-SBS-Pixelbreite (**3840x1080**) beibehält, bleibt bei einer 4K-Ausgabe (z. B. im *Stereoscopic Player* auf 3D-Beamer oder 3D-TV) die volle **1920x1080-Auflösung pro Auge** ohne horizontalen Schärfeverlust erhalten.
* **Bildwiederholfrequenz auf 120 Hz stellen:** Bei 60-fps-Aufnahmen (bzw. 59,94 fps) reduziert eine Ausgabe mit **120 Hz** das Frame-Pacing-Intervall auf 8,33 ms und eliminiert feine Mikroruckler bei Kameraschwenks deutlich sichtbar im Vergleich zu 60 Hz.
