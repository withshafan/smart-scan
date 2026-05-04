# SmartScan — Document Scanner & Data Extractor

A **Flutter mobile app** that turns your phone into a full document processing tool.  
Point the camera at any paper, receipt, or note – SmartScan extracts the text using **on‑device ML Kit**, lets you organize everything into categories, and exports the result as PDF, JPG, PNG, or JPEG.  
Everything works **offline first**, with optional cloud sync via Firebase.

<div align="center">
  <a href="https://drive.google.com/file/d/11Yw-QP1lZWMWOOPNw1ivtA81OcKOpHgd/view?usp=sharing">
    <img src="https://img.shields.io/badge/⬇%20Download%20APK-92.8%20MB-brightgreen?style=for-the-badge" alt="Download APK">
  </a>
</div>

---

## 📸 Screenshots

| Home | Scanner | Crop |
|:----:|:-------:|:----:|
| ![Home](screenshots/Home.jpg) | ![Scanner](screenshots/Scanner.jpg) | ![Crop](screenshots/Cropping.jpg) |

| Compress | Export | Profile |
|:--------:|:------:|:-------:|
| ![Compress](screenshots/Compression.jpg) | ![Export](screenshots/Exporting.jpg) | ![Profile](screenshots/Profile.jpg) |

| Settings |
|:--------:|
| ![Settings](screenshots/Setting.jpg) |

---

## ✨ Features

- **Single & Batch Scanning** – capture one page or many, with live preview after each shot  
- **On‑Device OCR** – Google ML Kit runs locally, no internet needed  
- **Real‑Time Crop** – drag corners, dark overlay, rule‑of‑thirds grid  
- **Compress & Resize** – adjust quality and scale, or set a target file size  
- **Export Any Format** – PDF, JPG, PNG, JPEG  
- **Trash with 30‑Day Recovery** – soft‑delete, restore, or permanently erase  
- **Instant Bulk Delete** – select all and delete without any lag  
- **Dark Mode** – toggle in Settings, every screen adapts  
- **Offline First** – scan, crop, compress, and export without internet  
- **Google Sign‑In & Cloud Sync** – back up your scans to Firestore and Storage  
- **Smooth UI** – glassy cards, Material 3, responsive and clean  

---

## 🛠 Tech Stack

| Layer | Technology |
|-------|------------|
| Framework | **Flutter** (Dart) |
| On‑Device OCR | **Google ML Kit** – Text Recognition (Latin) |
| Image Capture | Camera via `image_picker` (back camera) |
| Local Storage | **SQLite** via `sqflite` |
| State Management | **Provider** |
| Cloud Auth | **Firebase Authentication** (Google Sign‑In) |
| Cloud Database | **Firebase Firestore** |
| Cloud File Storage | **Firebase Storage** |
| Image Processing | **`image`** package (crop, resize, color grading) |
| PDF Generation | **`pdf`** |
| File Sharing | **`share_plus`** |
| App Icon | `flutter_launcher_icons` with custom “SS” design |

---

## 📁 Project Structure

lib/
models/
document.dart
category.dart
screens/
home_screen.dart
scanner_screen.dart
document_detail_screen.dart
trash_screen.dart
profile_screen.dart
settings_screen.dart
main_shell.dart
widgets/
document_card.dart
services/
database_service.dart
cloud_service.dart
export_service.dart
providers/
document_provider.dart
auth_provider.dart
theme_provider.dart
utils/
(helpers)
assets/
fonts/
icons/
screenshots/


---

## ⚙️ Getting Started

### Prerequisites
- Flutter SDK 3.x (stable)
- Android Studio or physical Android device
- Firebase project (free tier)

### 1. Clone & install dependencies

```bash
git clone https://github.com/withshafan/smart-scan.git
cd smart-scan
flutter pub get
```

---

### Run the app
```bash
flutter run
```
---

### Build the release APK
```bash
flutter clean
flutter pub get
flutter build apk --release
```
---

### 🧠 Key Technical Decisions
- ML Kit over Tesseract – zero binary dependencies, works out‑of‑the‑box with Flutter, and includes both OCR and document edge detection.
- sqflite for local storage – relational queries (filter by category, sort by date) are clean and fast.
- Provider for state – simple, recommended by Flutter for medium‑complexity apps.
- Firebase Firestore + Storage – only used when signed in; local SQLite always remains the primary store.
- Instant bulk delete – database operations run in parallel without blocking the UI; cloud cleanup happens in the background.
- R8 / ProGuard – code shrinking is disabled to avoid stripping ML Kit classes required by reflection; the APK size is still acceptable for a portfolio.

---

### 📝 Honest Notes
- The Document Scanner API from ML Kit is not enabled by default on all devices; we use the standard camera with image enhancement as a reliable fallback.
- iOS is not yet supported – this build is Android‑only.
- The APK size (≈93 MB) includes native libraries for all CPU architectures; splitting by ABI can reduce download size.
- Cloud sync only works when you sign in with Google; the app never sends data without your consent.

---

### 🗺️ Roadmap
- iOS release on TestFlight
- Handwriting recognition (ML Kit v2)
- Table extraction from scanned forms
- Folder organisation beyond categories
- Direct PDF creation from live camera (CamScanner‑like)

---

### 👨‍💻 Built By
withshafan

Github Link : "https://github.com/withshafan"

---

### 📄 License
This project is licensed under the MIT License

---
