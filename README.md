
Pour l'enseignant : démarrage rapide 

1. Votre base Supabase
Créez un projet Supabase puis, dans **SQL Editor**, exécutez dans cet ordre :

1. `supabase/schema.sql` : tables, version du catalogue, sécurité (RLS)
2. `supabase/add_signature_function.sql` : fonction d'ajout de signature
3. `supabase/demo_data.sql` : signatures et failles de démonstration
4. (facultatif) `supabase/demo_data_10_logiciels.sql` : 10 logiciels de plus

Réglages Authentication du projet :
- `Providers > Email` : laisser l'inscription ouverte et **désactiver
  « Confirm email »** (sinon le compte ne se connecte qu'après clic sur un lien reçu par e-mail).

> La connexion par compte est un ajout facultatif : l'énoncé ne la demande pas.
> Elle sert seulement à protéger l'accès au catalogue.

2. Configuration de l'application
Copier `.env.example` en `.env` à la racine du projet et renseigner :
SUPABASE_URL=https://<votre-projet>.supabase.co
SUPABASE_ANON_KEY=<clé anon / publishable> puis vous lancer l'application sur windows.
```
Le fichier `.env` n'est jamais publié et n'est pas embarqué dans l'application.
Ne jamais utiliser la clé `service_role`.


- Dossiers d'essai : `test_data/`
