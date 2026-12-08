# Trailhead

An offline-first Flutter running, walking, and daily activity tracker built with Clean Architecture, BLoC/Cubit state management, and local Isar persistence.

> **Current Version:** `1.2.0+3` (`mobile/pubspec.yaml`)

## Interactive Prototype

<table>
  <thead>
    <tr>
      <th align="center"><a href="https://www.figma.com/proto/qg8RMT9XWyzGgNBnfQ80rl/Trailhead">View the Trailhead prototype in Figma ↗</a></th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="center"><a href="https://www.figma.com/proto/qg8RMT9XWyzGgNBnfQ80rl/Trailhead"><img src="https://github.com/user-attachments/assets/fb0dc811-7700-47e5-9c2c-558d091fe572" alt="Trailhead Figma preview showing the icon set, color palette, and Home, Record, and You screens"></a></td>
    </tr>
  </tbody>
</table>

## Features

- **Live Run & Walk Tracking**
  - Background GPS tracking with `geolocator` and `flutter_foreground_task`, pace/split calculations, cadence, stride length, GAP (Grade Adjusted Pace), elevation gain, and calorie estimation.
  - Daily step counter and hourly step breakdown using device `pedometer` sensors.
  - Tactile audio cues, haptics, and voice/TTS feedback during workouts.
- **Activity History & 3D Route Flyover**
  - Detailed run breakdowns with interactive route maps (`flutter_map`), split tables, biometric/metric charts (`fl_chart`), and custom shareable activity cards (with subject segmentation via `google_mlkit_subject_segmentation`).
  - **3D Route Flyover** replay with scrubber controls, live telemetry HUD, and video export (`flutter_quick_video_encoder`).
- **GPX Import & Full Data Backup**
  - Import external `.gpx` tracks/routes (`<trkpt>` / `<rtept>`, including namespace-prefixed tags and segmented `<trkseg>` tracks) directly into activity history.
  - Bulk export completed GPS runs to GPX files, plus full JSON backup & restore (overwrite or merge mode) for runs, points, shoes, shoe photos, goals, personal records, weekly reports, steps, preferences, and profile photo.
- **Goals, Stats & Predictions**
  - Daily and monthly distance/step goals, personal records, weekly reports, and race/performance predictions.
- **Weather-Adjusted Pacing & AI Coach**
  - Weather conditions and temperature-adjusted pace guidance, plus an AI coach and conversational chat assistant.
- **Shoe Rotation & Customization**
  - Track mileage per running shoe with local photo support, light/dark themes, km/mi unit switching, and notification reminders.

## Tech Stack

- **Framework:** Flutter (Dart SDK `^3.11.4`)
- **Architecture:** Clean Architecture (`domain` / `data` / `presentation` + feature-scoped `state_management`)
- **State Management & DI:** `flutter_bloc` (Bloc & Cubit) + `get_it` (modular DI under `mobile/lib/core/di/`)
- **Local Persistence:** `isar` (`isar_flutter_libs`, `isar_generator`) + `shared_preferences`
- **Maps & Location:** `flutter_map`, `flutter_map_cache`, `latlong2`, `geolocator`, `flutter_foreground_task`, `pedometer`
- **Media, Charts & Export:** `fl_chart`, `flutter_quick_video_encoder`, `google_mlkit_subject_segmentation`, `image_picker`, `file_picker`, `share_plus`, `audioplayers`, `flutter_tts`, `speech_to_text`
- **Networking & UI:** `dio`, `google_fonts`, `phosphoricons_flutter`, `flutter_local_notifications`

## Project Structure

```text
trailhead/
├── README.md
└── mobile/
    ├── assets/
    │   ├── images/
    │   └── sounds/
    ├── lib/
    │   ├── main.dart
    │   ├── core/
    │   │   └── di/                  # Modular GetIt dependency registration
    │   ├── shared/
    │   │   ├── files/
    │   │   ├── navigation/
    │   │   ├── state_management/    # App-wide global Cubits (theme, units, audio, haptics, profile, live run)
    │   │   ├── theme/               # AppColors, AppTextStyles, AppSpacing, AppThemes
    │   │   └── widgets/             # Reusable app-wide UI primitives
    │   └── features/
    │       ├── ai/
    │       ├── audio/
    │       ├── auth/
    │       ├── chat/
    │       ├── data_management/     # JSON backup/restore & bulk GPX export
    │       ├── goals/
    │       ├── haptics/
    │       ├── history/             # Run detail, charts, splits, 3D flyover & video export
    │       ├── home/                # Home dashboard & daily/weekly summaries
    │       ├── navigation/          # Floating pill navigation scaffold
    │       ├── notifications/
    │       ├── onboarding/
    │       ├── predictions/
    │       ├── profile/             # Settings, profile photo, preferences
    │       ├── run_tracking/        # Live GPS/pedometer workout tracking & calculations
    │       ├── shoes/               # Shoe rotation & mileage tracking
    │       ├── stats/               # Personal records, weekly reports, AI coach
    │       ├── sync/
    │       ├── weather/             # Weather-adjusted pacing
    │       └── you/                 # User hub & GPX activity import
    └── test/                        # Unit & characterization tests
```

## Getting Started

1. **Install dependencies**

   ```bash
   cd mobile
   flutter pub get
   ```

2. **Generate Isar models (if modifying `*Isar` schemas)**

   ```bash
   dart run build_runner build --delete-conflicting-outputs
   ```

3. **Run the app**

   ```bash
   flutter run
   ```

4. **Analyze & run tests**

   ```bash
   flutter analyze
   flutter test
   ```
