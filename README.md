# VulnScan Desktop

Application Flutter Desktop (Windows) qui scanne le dossier d'installation de
logiciels et détecte les logiciels vulnérables en comparant leur structure
(fichiers et sous-dossiers) à des **signatures** stockées dans **Supabase**.
Une copie locale (**SQLite**) sert aux analyses et se met à jour depuis Supabase.

Architecture : **MVVM** (Provider). Voir le tableau plus bas.

## Pour l'enseignant : démarrage rapide

### 1. Votre base Supabase
Créez un projet Supabase puis, dans **SQL Editor**, exécutez dans cet ordre :

1. `supabase/schema.sql` : tables, version du catalogue, sécurité (RLS)
2. `supabase/add_signature_function.sql` : fonction d'ajout de signature
3. `supabase/demo_data.sql` : signatures et failles de démonstration
4. *(facultatif)* `supabase/demo_data_10_logiciels.sql` : 10 logiciels de plus

Réglages **Authentication** du projet :
- `Providers > Email` : laisser l'inscription ouverte et **désactiver
  « Confirm email »** (sinon le compte ne se connecte qu'après clic sur un lien reçu par e-mail).

> La connexion par compte est un ajout facultatif : l'énoncé ne la demande pas.
> Elle sert seulement à protéger l'accès au catalogue.

### 2. Configuration de l'application
Copier `.env.example` en `.env` à la racine du projet et renseigner :
```
SUPABASE_URL=https://<votre-projet>.supabase.co
SUPABASE_ANON_KEY=<clé anon / publishable>
```
Le fichier `.env` n'est jamais publié et n'est pas embarqué dans l'application.
Ne jamais utiliser la clé `service_role`.

### 3. Lancement
```powershell
flutter pub get
flutter run -d windows
```
Au démarrage, la page **Créer un compte** s'affiche ; après la création, se
connecter avec le même e-mail et le même mot de passe (lien « Connectez-vous »
en bas de page).

### 4. Essayer
1. Onglet **Mise à jour** > « Synchroniser les signatures » : copie le catalogue Supabase en local.
2. Onglet **Analyse** : « Choisir et enregistrer un dossier » (`test_data/Program Files (test)`), puis l'icône de scan de la carte du dossier. Les verdicts sont dans l'onglet **Résultats**.
   Résultat attendu : 16 logiciels reconnus, 10 vulnérabilités (voir `test_data/LISEZ_MOI.md`).
3. Onglet **Créer signature** : choisir un dossier modèle, nommer le logiciel,
   définir les versions vulnérables / non vulnérables, « Créer la signature » :
   elle est ajoutée à Supabase puis copiée en local.
4. Pour tester la mise à jour : ajouter une signature dans Supabase (SQL Editor
   ou onglet Créer signature), puis « Synchroniser les signatures » : la copie locale se met à jour.

Sans `.env`, l'application affiche comment le configurer ; le catalogue
intégré (`assets/seed_catalog.json`) n'est utilisé que si la base locale est vide.

## Architecture MVVM
| Couche | Dossier | Rôle |
|---|---|---|
| Vues | `lib/views`, `lib/widgets` | Affichage uniquement |
| ViewModels | `lib/viewmodels` | État et actions des écrans (`ChangeNotifier`) |
| Services | `lib/services` | Scan, comparaison aux signatures, synchronisation, génération |
| Dépôts / données | `lib/data` | SQLite (`sqflite`), Supabase |
| Modèles | `lib/models` | Objets métier |
| Règles de version | `lib/core/utils/version_rules.dart` | Comparaison et plages de versions |

## Principe de détection
Une signature = la liste des fichiers et dossiers d'une version d'un logiciel
(avec, au choix, l'empreinte SHA-256 de certains fichiers). Un logiciel est
reconnu quand tous les éléments obligatoires d'une signature existent à un même
endroit du dossier scanné.

La **version réelle** du logiciel scanné est établie dans l'ordre : empreinte
SHA-256, fichier de version (`version`, `version.txt`, …), nom du dossier,
programmes installés (Windows), version de la signature. Elle est comparée aux
plages de la faille :

- `["0..2", "safe:3.0.0.."]` : vulnérable de 0 à 2.x (borne haute incluse à sa
  précision), non vulnérable à partir de 3.0.0 ; entre les deux plages = vulnérable ;
- une faille est rattachée à un produit par son identifiant CPE.

Verdicts : vulnérabilité confirmée, probable, aucune vulnérabilité détectée
(jamais « sûr »), indéterminé / à examiner. Un logiciel sans signature dans le
catalogue n'est pas détecté : l'application ne reconnaît que ce que Supabase décrit.

## Outils
- Programme en ligne de commande : `dart run tool/generate_signature.dart`
- Tests : `flutter test`
- Dossiers d'essai : `test_data/`
