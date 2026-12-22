# Du TP6-2 au TP8 : ce qui a été ajouté et comment le reprendre

Point de départ : le commit `8b4e990` (TP6-2, branche `master`).
Toutes les différences : https://github.com/Wvssim/emsi-connect-flutter/compare/master...tp8-assistant-rag

## 1. Compléments au TP6-2

| Fichier | Ajout |
|---|---|
| `lib/screens/tasks_page.dart` | Modifier le titre et la description d'une tâche, confirmer avant de supprimer, gestion des erreurs regroupée |
| `lib/screens/profile_page.dart` | Affichage de l'identifiant de l'utilisateur |
| `lib/screens/register_page.dart` | Message si l'adresse email doit être confirmée |
| `lib/utils/validators.dart` | Une ligne vide supprimée |

## 2. TP5-2, ajouté au dépôt en même temps

| Fichier | Ajout |
|---|---|
| `lib/screens/multimedia_page.dart` | Espace multimédia (image, son) |
| `lib/screens/home_page.dart` | Entrée « Espace multimédia » dans le menu |
| `pubspec.yaml` | `image_picker`, `record`, `audioplayers`, `permission_handler` |
| `android/`, `ios/` | Dossiers des plateformes, avec les permissions Internet et micro sur Android |
| `.metadata`, `analysis_options.yaml` | Configuration Flutter mise à jour pour ces plateformes |

## 3. TP7 : MVVM, Riverpod, Ollama, FastAPI

**Flutter**

| Fichier | Rôle |
|---|---|
| `pubspec.yaml` | Ajoute `flutter_riverpod` et `http` |
| `lib/main.dart` | `ProviderScope` autour de l'application |
| `lib/models/conversation.dart`, `lib/models/message.dart` | Models |
| `lib/repositories/chat_repository.dart` | Accès aux tables `conversations` et `messages` |
| `lib/services/api_service.dart` | Appels à FastAPI, réponse reçue en streaming |
| `lib/providers/chat_providers.dart` | Providers Riverpod |
| `lib/viewmodels/chat_viewmodel.dart` | État du chat, envoi des 20 derniers messages |
| `lib/screens/conversations_page.dart` | Créer, ouvrir et supprimer une conversation |
| `lib/screens/chat_page.dart` | Écran de discussion |
| `lib/screens/home_page.dart` | « Assistant IA » dans le menu et sur l'accueil |

**Backend**

| Fichier | Rôle |
|---|---|
| `backend/main.py` | `GET /health`, `POST /chat`, `POST /chat/stream` (travail complémentaire) |
| `backend/ollama_service.py` | Prompt, paramètres de génération, appels à `qwen2.5:1.5b` |
| `backend/requirements.txt` | Dépendances Python |
| `docker-compose.yml` | Ollama dans Docker, au lieu d'une installation directe |

## 4. TP8 : RAG sur la brochure EMSI

| Fichier | Rôle |
|---|---|
| `supabase/tp8_rag.sql` | Table `document_chunks` (pgvector) et fonction `match_documents` |
| `backend/ingest_documents.py` | Lecture du PDF, nettoyage, découpage (1200 / 200), vectorisation |
| `backend/embedding_service.py` | Vecteurs de 1024 dimensions avec `bge-m3` |
| `backend/rag_service.py` | Recherche cosinus, top 5, seuil 0,45 |
| `backend/supabase_service.py`, `backend/.env.example` | Connexion à Supabase et modèle de configuration |
| `backend/ollama_service.py` | Prompt documentaire, reformulation des questions (défi 5) |
| `backend/main.py` | Préfixe `@emsi`, pages consultées, ouverture de la brochure (bonus) |
| `lib/screens/chat_page.dart`, `lib/models/message.dart` | Sélecteur Généraliste / Assistant EMSI (défi 1), pages cliquables |
| `pubspec.yaml` | `url_launcher`, pour ouvrir la brochure |
| `backend/evaluate_rag.py` | Mesures des défis 2 à 5 |

**En plus de l'énoncé**

| Fichier | Pourquoi |
|---|---|
| `backend/brochure_lists.py` | Informations présentes dans des images (logos, chiffres), listes complétées si le modèle en oublie, adresses et téléphones recopiés tels quels |
| `backend/local_index.py` | Index local : le RAG fonctionne sans Supabase |

## 5. Tests et documentation

- `test/chat_test.dart` : mode EMSI, streaming, flux coupé, erreur du backend.
- `test/widget_test.dart` : l'ancien test du compteur est remplacé.
- `backend/test_brochure_lists.py` : tests automatiques des listes et des contacts.
- `backend/test_embeddings.py`, `test_extraction.py`, `test_rag.py` : scripts de vérification du TP8.
- `README.md`, `.gitignore` et ce guide.

## 6. Installation

Il faut Flutter, Python 3.12, et Docker Desktop ou Ollama.

**a. Récupérer le code**

```powershell
git clone -b tp8-assistant-rag https://github.com/Wvssim/emsi-connect-flutter.git
cd emsi-connect-flutter
flutter pub get
```

**b. Utiliser son propre projet Supabase**

Dans `lib/main.dart`, remplacer `url` et `publishableKey` par ceux de son projet. Sinon, les comptes et les messages vont dans la base de l'auteur du dépôt. Les tables `tasks`, `conversations` et `messages` du TP6-2 doivent exister, avec la RLS activée.

**c. Installer les modèles**

Avec Docker et une carte NVIDIA :

```powershell
docker compose up -d
docker exec emsi-ollama ollama pull qwen2.5:1.5b
docker exec emsi-ollama ollama pull bge-m3
```

Sans carte NVIDIA, supprimer le bloc `deploy:` de `docker-compose.yml`, ou installer Ollama depuis https://ollama.com/download puis lancer :

```powershell
ollama pull qwen2.5:1.5b
ollama pull bge-m3
```

**d. Préparer le backend**

La brochure n'est pas dans le dépôt : la copier dans `backend/documents/` sous le nom exact `Brochure-EMSI.pdf`.

```powershell
cd backend
mkdir documents
# copier ici la brochure : documents\Brochure-EMSI.pdf
python -m venv .venv
.venv\Scripts\python -m pip install -r requirements.txt
.venv\Scripts\python ingest_documents.py
```

Sans fichier `.env`, l'index est enregistré sur le PC et tout fonctionne. Pour utiliser Supabase, comme le demande le TP8 :

1. Exécuter `supabase/tp8_rag.sql` dans Supabase > SQL Editor.
2. Copier `.env.example` en `.env`, puis y mettre l'URL et la clé `service_role` de **son** projet. Cette clé ne doit jamais être partagée ni mise dans Flutter.
3. Relancer `ingest_documents.py`.

**e. Lancer**

```powershell
# Terminal 1, dans backend
.venv\Scripts\python -m uvicorn main:app --port 8000

# Terminal 2, à la racine
flutter run -d chrome --web-port=3000
```

Le port 3000 est obligatoire : le backend n'accepte que cette origine.

**f. Vérifier**

```powershell
flutter analyze
flutter test
cd backend
.venv\Scripts\python -m unittest test_brochure_lists
```

Dans l'application, mode « Assistant EMSI » :

| Question | Réponse attendue |
|---|---|
| Quand l'EMSI a-t-elle été créée ? | Avril 1986 |
| L'EMSI a-t-elle été créée en 1970 ? | Non |
| Quelles sont les spécialisations IIR ? | 3 spécialisations |
| Adresse du campus de Fès ? | 5, Av. Lalla Aicha, 0535 97 55 55 |
| Quel est le prix de l'inscription ? | Aucun passage pertinent trouvé |

## 7. Ce qui reste à vérifier

- La recherche dans Supabase (`match_documents`) n'a pas encore été testée avec la brochure : les tests ont utilisé l'index local.
- Les tests avec deux comptes (tâches et conversations) restent à faire.
