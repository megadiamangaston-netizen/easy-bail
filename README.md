
# 🏠 eBail Intelligent

**eBail Intelligent** est une application mobile complète et innovante dédiée à la gestion immobilière et à la recherche de logements au Cameroun (Yaoundé, Douala, etc.). Elle connecte intelligemment les bailleurs et les locataires grâce à des fonctionnalités avancées et une assistance IA intégrée.

---

## ✨ Fonctionnalités Principales

### 🔍 Pour les Locataires
*   **Recherche Intelligente (IA)** : Trouvez le logement idéal en discutant avec **Ornella**, notre assistante virtuelle alimentée par Gemini et un moteur de recherche vectoriel.
*   **Filtres Avancés** : Recherche par quartier, budget, nombre de pièces, commodités, etc.
*   **Visualisation sur Carte** : Explorez les biens disponibles directement sur une carte interactive.
*   **Paiement Sécurisé** : Payez votre loyer facilement via Mobile Money (Orange Money, MTN Mobile Money) grâce à l'intégration CinetPay.
*   **Gestion des Contrats** : Accédez à vos contrats de bail directement dans l'application.
*   **Signalements** : Signalez rapidement tout problème (fuite, électricité) à votre bailleur.

### 💼 Pour les Bailleurs
*   **Gestion de Propriétés** : Ajoutez et gérez facilement vos appartements, studios, maisons ou locaux commerciaux.
*   **Suivi des Paiements** : Visualisez l'état des paiements de loyer en temps réel.
*   **Dashboard Financier** : Analysez vos revenus et taux d'occupation.
*   **Gestion des Locataires** : Validez les dossiers, assignez les locataires et gérez les départs.
*   **Cloudinary Integration** : Hébergement sécurisé et optimisé des photos de vos biens.

---

## 🛠️ Stack Technologique

*   **Frontend** : Flutter (Dart)
*   **Backend** : Firebase (Auth, Firestore, Storage, Cloud Functions) & Supabase
*   **IA & NLP** : Google Gemini 1.5 Flash
*   **Paiement** : CinetPay API
*   **Cartographie** : Google Maps API
*   **Notifications** : Firebase Cloud Messaging (FCM)
*   **Stockage Images** : Cloudinary

---

## 🚀 Installation et Configuration

### Prérequis
*   Flutter SDK installé (version > 3.7.0)
*   Compte Firebase configuré
*   Clés API pour les services tiers (Google Maps, Gemini, CinetPay, Cloudinary)

### Étapes d'installation

1.  **Cloner le dépôt**
    ```bash
    git clone https://github.com/votre-username/e_bail_intelligent.git
    cd e_bail_intelligent
    ```

2.  **Installer les dépendances**
    ```bash
    flutter pub get
    ```

3.  **Configuration des variables d'environnement (TRÈS IMPORTANT)**
    Pour des raisons de sécurité, les clés API ne sont pas incluses dans le dépôt.
    
    *   Dupliquez le fichier `.env.example` et renommez-le en `.env` à la racine du projet.
    *   Remplissez les valeurs avec vos propres clés API :

    ```properties
    # .env
    
    # Configurations CinetPay (Paiement)
    CINETPAY_API_KEY=votre_api_key_ici
    CINETPAY_SITE_ID=votre_site_id_ici
    CINETPAY_NOTIFY_URL=votre_url_webhook_ici

    # Configurations Google Maps
    GOOGLE_MAPS_API_KEY=votre_google_maps_key_ici
    
    # Configurations Gemini AI
    GEMINI_API_KEY=votre_gemini_key_ici
    
    # Configurations Cloudinary
    CLOUDINARY_CLOUD_NAME=votre_cloud_name
    CLOUDINARY_UPLOAD_PRESET=votre_upload_preset
    
    # Configurations Supabase
    SUPABASE_URL=votre_supabase_url
    SUPABASE_ANON_KEY=votre_supabase_anon_key
    ```

4.  **Lancer l'application**
    ```bash
    flutter run
    ```

---

## 🔒 Sécurité

Ce projet utilise `flutter_dotenv` pour gérer les secrets.
*   Le fichier `.env` est ajouté au `.gitignore` et ne doit **JAMAIS** être commité.
*   Assurez-vous de restreindre vos clés API (Google Maps, Firebase) dans les consoles respectives pour n'autoriser que votre application (SHA-1 fingerprint et Package Name).

---

## 📂 Structure du Projet

```
lib/
├── constants/       # Constantes globales (couleurs, textes, styles)
├── models/          # Modèles de données (Propriete, User, Paiement...)
├── providers/       # Gestion d'état (ThemeProvider...)
├── screens/         # Écrans de l'application (Auth, Bailleur, Locataire...)
├── services/        # Logique métier et API (Firebase, AI, Notification...)
├── utils/           # Utilitaires et helpers
├── widgets/         # Widgets réutilisables
└── main.dart        # Point d'entrée
```

---

## 🤝 Contribution

Les contributions sont les bienvenues ! Pour proposer des modifications :

1.  Forker le projet
2.  Créer une branche (`git checkout -b feature/AmazingFeature`)
3.  Commit vos changements (`git commit -m 'Add some AmazingFeature'`)
4.  Push sur la branche (`git push origin feature/AmazingFeature`)
5.  Ouvrir une Pull Request

---

## 📄 Licence

Distribué sous la licence MIT. Voir `LICENSE` pour plus d'informations.

---

**Développé avec ❤️ pour l'immobilier 2.0 au Cameroun.**
