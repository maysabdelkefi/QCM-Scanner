<div align="center">

# 📝 QCM Scanner

**Application mobile Flutter de correction automatique de QCM par reconnaissance optique de marques (OMR)**

![Flutter](https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-0175C2?style=for-the-badge&logo=dart&logoColor=white)
![SQLite](https://img.shields.io/badge/SQLite-003B57?style=for-the-badge&logo=sqlite&logoColor=white)
![Android](https://img.shields.io/badge/Android-3DDC84?style=for-the-badge&logo=android&logoColor=white)

[Fonctionnalités](#-fonctionnalités) •
[Fonctionnement](#-fonctionnement) •
[Architecture](#-architecture) •
[Installation](#-installation) •
[Tests](#-tests) •
[Auteur](#-auteur)

</div>

---

## 📖 À propos

**QCM Scanner** permet aux enseignants de gérer l'ensemble du cycle d'un examen à choix multiples, directement depuis un smartphone :

1. **Préparer** l'examen (import des questions, configuration, génération de versions).
2. **Imprimer** les grilles de réponses au format PDF.
3. **Corriger** les copies par scan avec la caméra (OMR) ou par saisie manuelle.
4. **Exploiter** les résultats et les exporter en CSV.

L'objectif est de réduire le temps de correction, d'éliminer les erreurs de calcul et de faciliter la création de plusieurs versions d'un même sujet pour limiter la triche.

---

## ✨ Fonctionnalités

### 🛠️ Préparation de l'examen
- **Import des questions** depuis un fichier JSON
- **Configuration** de l'examen (nombre de questions, d'options, barème)
- **Génération automatique de versions** (mélange des questions et des options)
- **Export PDF** des sujets et des grilles de réponses

### 📷 Correction
- **Scan OMR** : détection des cases cochées à partir d'une photo de la grille
- **Correction de perspective** (homographie) pour tolérer un cadrage imparfait
- **Saisie manuelle** en alternative ou pour corriger une détection douteuse

### 📊 Résultats
- **Calcul automatique des notes** selon le barème et la version de la copie
- **Consultation des résultats** par copie
- **Export CSV** pour Excel, Google Sheets ou un ENT

### 💾 Données
- **Stockage local** avec SQLite : fonctionne hors ligne

---

## 🔄 Fonctionnement

```text
┌────────────┐   ┌────────────┐   ┌────────────┐   ┌────────────┐
│  1. Import │ → │ 2. Config  │ → │ 3. Version │ → │ 4. PDF     │
│  JSON      │   │  examen    │   │  générées  │   │  grilles   │
└────────────┘   └────────────┘   └────────────┘   └────────────┘
                                                          │
┌────────────┐   ┌────────────┐   ┌────────────┐          ▼
│ 7. Export  │ ← │ 6. Notes   │ ← │ 5. Scan    │ ←  Impression
│  CSV       │   │  calculées │   │  OMR       │    et passage
└────────────┘   └────────────┘   └────────────┘
```

**Pipeline OMR :** chargement de l'image → détection des repères de la grille → correction de perspective (homographie) → lecture de chaque case → comparaison avec le corrigé de la version → calcul de la note.

---

## 🏗️ Architecture

Le projet suit une organisation par couches et par fonctionnalités :

```text
lib/
├── main.dart                  # Point d'entrée
├── core/
│   ├── grid_layout.dart       # Géométrie de la grille de réponses
│   └── omr/
│       ├── omr_engine.dart        # Moteur de reconnaissance des marques
│       ├── homography.dart        # Correction de perspective
│       └── omr_image_loader.dart  # Chargement et prétraitement des images
├── data/
│   ├── db/
│   │   └── app_database.dart      # Base de données SQLite
│   ├── models/                    # Exam, Question, Option, Version, CopyResult
│   ├── repositories/
│   │   └── exam_repository.dart   # Accès aux données
│   └── services/
│       ├── json_import_service.dart    # Import des questions
│       ├── version_generator.dart      # Génération des versions
│       ├── grid_pdf_service.dart       # PDF des grilles de réponses
│       ├── pdf_service.dart            # PDF des sujets
│       ├── grader.dart                 # Calcul des notes
│       ├── results_store.dart          # Stockage des résultats
│       └── csv_export_service.dart     # Export CSV
└── features/
    ├── home/                  # Écran d'accueil
    ├── prepare/               # Import et configuration
    ├── correct/               # Scan et saisie manuelle
    └── results/               # Consultation des résultats
```

| Couche | Rôle |
|--------|------|
| `core` | Logique métier pure : moteur OMR et géométrie de la grille |
| `data` | Modèles, persistance et services (PDF, CSV, import, notation) |
| `features` | Interface utilisateur, organisée par écran |

---

## 🚀 Installation

### Prérequis
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (version stable récente)
- [Android Studio](https://developer.android.com/studio) ou VS Code avec les extensions Flutter et Dart
- Un appareil Android ou un émulateur

Vérifier l'installation :

```bash
flutter doctor
```

### Lancer le projet

```bash
# 1. Cloner le dépôt
git clone https://github.com/maysabdelkefi/QCM-Scanner.git
cd QCM-Scanner

# 2. Installer les dépendances
flutter pub get

# 3. Lancer l'application
flutter run
```

### Générer un APK

```bash
flutter build apk --release
```

Le fichier se trouve dans `build/app/outputs/flutter-apk/app-release.apk`.

---

## 📥 Format d'import JSON

Exemple de structure pour importer les questions (à adapter au format exact attendu par l'application) :

```json
{
  "title": "Examen de Programmation",
  "questions": [
    {
      "text": "Quel mot-clé permet de déclarer une constante en Dart ?",
      "options": [
        { "text": "var", "correct": false },
        { "text": "final", "correct": true },
        { "text": "let", "correct": false },
        { "text": "def", "correct": false }
      ]
    }
  ]
}
```

---

## 🧪 Tests

Le projet inclut des tests unitaires couvrant les parties critiques : modèles, sérialisation, génération de versions, géométrie de la grille et moteur OMR.

```bash
flutter test
```

| Fichier | Couverture |
|---------|-----------|
| `exam_model_test.dart` | Modèles de l'examen |
| `serialization_test.dart` | Sérialisation / désérialisation |
| `version_generator_test.dart` | Génération des versions |
| `grid_layout_test.dart` | Géométrie de la grille |
| `omr_test.dart` | Moteur de reconnaissance |

---

## 📸 Captures d'écran

> Ajoute ici tes captures d'écran (dossier `screenshots/`).

| Accueil | Préparation | Scan | Résultats |
|:---:|:---:|:---:|:---:|
| ![Accueil](screenshots/home.png) | ![Préparation](screenshots/prepare.png) | ![Scan](screenshots/scan.png) | ![Résultats](screenshots/results.png) |

---

## 🗺️ Pistes d'amélioration

- [ ] Support iOS
- [ ] Correction de plusieurs copies en lot
- [ ] Statistiques par question (taux de réussite, difficulté)
- [ ] Export PDF du rapport de classe
- [ ] Synchronisation cloud
- [ ] Mode sombre

---

## 🤝 Contribuer

Les contributions sont les bienvenues :

1. Forker le projet
2. Créer une branche : `git checkout -b feature/ma-fonctionnalite`
3. Commiter : `git commit -m "Ajout de ma fonctionnalité"`
4. Pousser : `git push origin feature/ma-fonctionnalite`
5. Ouvrir une Pull Request

---

## 👩‍💻 Auteur

**Mays Abdelkefi**

</div>
