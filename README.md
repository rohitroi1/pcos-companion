# 🌸 PCOS Companion

A warm, holistic health, cycle, fitness, and AI nutrition companion built with **Flutter** and **Firebase** — designed specifically for managing PCOS with irregular-cycle awareness, personalized vegetarian meal planning, low-friction logging, and real-time cross-platform sync.

🌐 **Live Web App:** [https://pcos-fitness-app-f0b62.web.app](https://pcos-fitness-app-f0b62.web.app)  
📦 **Android Releases:** [GitHub Releases](https://github.com/rohitroi1/pcos-companion/releases/latest)

---

## ✨ Key Features

- **🏠 Smart Home & AI Check-in Assistant**
  - Proactive check-in chat that notices what hasn't been logged yet (meals, workout, lifestyle) and lets you reply in plain language (including past dates like *"40 min gym yesterday"*) to auto-log with accurate numbers.
  - Unified **Quick Log** hub for food, workouts, periods, symptoms, lifestyle, steps, and weight — all with date selection.
  - **Progress & Weight Journey** tracking focused on overall and check-in-to-check-in progress.

- **🗓️ PCOS-Aware Cycle Tracker & Ask PCOS AI**
  - Rolling-average predictions supporting longer/irregular PCOS cycles (15–120 days) with an adaptive prediction window.
  - Full **Cycle Calendar** highlighting logged periods, predicted windows, and all cycle phases (*Follicular*, *Ovulatory*, *Luteal*).
  - Phase-tailored **Mood Outlook**, **Movement**, and **Nutrition** insights.
  - Private **Lifestyle & Cycle Triggers** logging (sleep, stress, alcohol, cannabis, sex & intimacy).
  - **Ask PCOS AI** chat synced with your logged cycle, lifestyle, workouts, nutrition, weight, and steps to help spot patterns behind cycle delays or symptoms.

- **🥗 AI Food Assistant & Rotating Diet Plans**
  - Log meals by photo or natural text — respects explicit meal mentions (e.g., logging `"for breakfast"` in the afternoon).
  - **Meals & Macros** multi-month calendar history tracking **Calories, Protein, Carbs, Fat, and Fiber** for any past day, plus a 30-day average.
  - **Rotating Full-Day PCOS Diet Plans** (with a **Shuffle** button) & phase-sorted vegetarian recipes, plus a dedicated **Foods to Avoid** tab with practical swaps.

- **💪 Workouts, Steps & Health Connect**
  - Multi-month **Workout Calendar**, quick templates, streak counter, and combined daily calorie burn (workouts + steps).
  - **Health Connect / Samsung Health** integration with automatic step syncing on app resume and every 5 minutes, plus a multi-month **Step History Calendar**.

- **💛 Read-Only Partner View**
  - Share an **8-character Partner Code** from Profile so a partner can view cycle support tips, macros, workouts, meals, lifestyle, and weight read-only — accessible straight from Sign-In/Onboarding with persistent session restore.

- **📱 Android Home Screen Widgets & OTA Updates**
  - Native Android widgets: **PCOS Calories Left**, **PCOS Daily Steps**, and **PCOS Cycle & Streak**.
  - Built-in **Update Available** prompt linked to GitHub Releases.

---

## 🛠️ Tech Stack

| Layer | Technology |
|---|---|
| **Framework** | Flutter (Dart), Material 3 |
| **State & Routing** | Riverpod (`flutter_riverpod`), `go_router` |
| **Backend & Sync** | Firebase Auth, Cloud Firestore (real-time `.snapshots()`), Firebase Hosting |
| **AI** | Google Gemini (`google_generative_ai` with multi-key & model failover) |
| **Health & Notifications** | `health` (Health Connect), `flutter_local_notifications` |
| **Charts & Calendar** | `fl_chart`, `table_calendar` |

---

## 🚀 Local Setup

1. **Clone the repository**
   ```bash
   git clone https://github.com/rohitroi1/pcos-companion.git
   cd pcos-companion
   ```

2. **Configure Gemini API keys** (excluded from Git via `.gitignore`)
   ```bash
   cp lib/core/constants/api_keys.example.dart lib/core/constants/api_keys.dart
   ```
   Add your Gemini API key(s) in `lib/core/constants/api_keys.dart` (or pass `--dart-define=GEMINI_API_KEY=...` at build time).

3. **Install dependencies & run tests**
   ```bash
   flutter pub get
   flutter test
   ```

4. **Build**
   - **Android APK:** `flutter build apk --release`
   - **Web:** `flutter build web --release`

---

## 🔒 Security

- `lib/core/constants/api_keys.dart` is gitignored — no API keys or personal health logs are stored in this repository.
- All user data in Cloud Firestore is protected by [firestore.rules](firestore.rules) (authenticated owner-only writes, and read access restricted to the owner or a verified partner code grant).
- Android builds disable cleartext HTTP (`android:usesCleartextTraffic="false"`) and cloud auto-backup (`android:allowBackup="false"`).
