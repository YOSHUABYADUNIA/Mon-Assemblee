# Authentification, rôles et confidentialité — Mon Assemblée

## Périmètre

La migration `supabase/migrations/2026-12-26_mon_assemblee_auth.sql` initialise le projet Supabase **Mon Assemblée** (`iuesvhqcjkngbdaxybkg`) avec Supabase Auth, les profils, les congrégations, les groupes, les membres, les rapports, les tâches, les rôles, l’audit et les policies RLS.

Le PWA synchronise ce périmètre principal : **membres**, **rapports mensuels** et **tâches**. Les autres modules utilisables progressivement restent dans `jw_assemblee_modules_v2` dans `localStorage` ; ils ne sont pas encore migrés.

## Matrice des rôles

| Rôle | Accès principal |
| --- | --- |
| Proclamateur | Son propre profil, membre, rapport et tâche. |
| Surveillant de groupe | Les membres, rapports et tâches de son groupe, plus son propre groupe. |
| Surveillant du territoire | La gestion des groupes et ses propres données ; pas les membres ou rapports des autres. |
| Secrétaire | Lecture des membres et rapports de l’assemblée, gestion des rapports, ses propres tâches et l’audit. |
| Anciens (COBE) | Lecture élargie des membres, rapports et tâches, gestion des tâches et lecture de l’audit. |
| Administrateur local | Gestion des données principales et des profils de sa congrégation. |
| Coordinateur VCM | Ses propres données dans ce périmètre. |
| Administrateur technique | Gestion centralisée des utilisateurs et rôles, sans accès aux données métier des congrégations. |

## Premier compte et inscription

1. Dans le SQL Editor Supabase, récupérer le code aléatoire de `setup_secrets` avec un accès administrateur. Ce code est à usage unique et ne doit pas être commité.
2. Créer le premier compte depuis le PWA avec ce code, le nom de l’assemblée et son code. Le trigger Auth crée la congrégation et attribue `LOCAL_ADMIN` au premier profil.
3. Les comptes suivants utilisent le code de l’assemblée et commencent avec le rôle `PROCLAIMER`.
4. Un administrateur local attribue le groupe et les rôles autorisés. Seuls un administrateur technique ou le service-role peuvent attribuer `LOCAL_ADMIN` ou `TECHNICAL_ADMIN`.
5. La 2FA TOTP reste disponible dans le PWA, mais n’est plus obligatoire pour les rôles nommés depuis la migration `2026-12-26_disable_mfa.sql`.

Le trigger ne permet pas à un utilisateur de choisir son rôle ou sa congrégation par les métadonnées de son compte.

## Confirmation e-mail et Vercel

Le PWA utilise `window.location.origin` comme `emailRedirectTo`. Dans **Supabase Dashboard → Authentication → Settings → URL Configuration**, définissez **Site URL** et **Redirect URLs** avec l’URL Vercel de production, par exemple `https://votre-projet.vercel.app/**`. Ajoutez aussi `http://localhost:3000/**` pour le développement local si nécessaire, puis renvoyez l’e-mail de confirmation.

## Configuration GitHub/Pages

Créer les secrets GitHub suivants sur `YOSHUABYADUNIA/Mon-Assemblee` :

- `SUPABASE_URL` : URL API du projet Supabase Mon Assemblée.
- `SUPABASE_PUBLISHABLE_KEY` : clé publishable du projet, jamais la clé service-role.

Le script `scripts/prepare-static.mjs` génère le site statique et injecte les variables au build. Pour Vercel, `vercel.json` exécute ce script et publie `public`. Configurez `SUPABASE_URL` et `SUPABASE_PUBLISHABLE_KEY`, ou `NEXT_PUBLIC_SUPABASE_URL` et `NEXT_PUBLIC_SUPABASE_ANON_KEY`, dans Vercel ou GitHub. Le workflow Pages utilise les mêmes variables. Les valeurs ne sont pas commitées ; le fichier `supabase-config.js` versionné ne contient que des placeholders.

## Isolation, audit et MFA

- Les tables métier sont isolées par `congregation_id` et par le profil actif de l’utilisateur.
- Les références entre membres, groupes, rapports, tâches et profils sont vérifiées pour empêcher les références entre congrégations.
- `audit_logs` est en ajout seul et lisible uniquement par les rôles autorisés.
- Les policies MFA restent en place, mais la migration `2026-12-26_disable_mfa.sql` rend `requires_mfa()` faux : l’obligation 2FA est désactivée pour tous les rôles. Les facteurs déjà enregistrés ne sont pas supprimés.

## Déploiement et limite

Faire une sauvegarde avant d’appliquer la migration à un projet non vide. Le PWA ne doit pas être présenté comme entièrement migré tant que les autres modules locaux ne sont pas connecté à Supabase.
