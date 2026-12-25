# Confidentialité, rôles et audit

## Périmètre

La migration `supabase/migrations/2026-12-19_security.sql` renforce le backend Supabase du projet `Congrégation` (`qgbuuhurfqjherzajxzs`). Elle ne modifie pas le code du PWA et ne remplace pas l’authentification Supabase Auth.

## Matrice des rôles

| Rôle | Accès principal |
| --- | --- |
| Proclamateur | Ses propres profil, rapports, records de pionnier, territoires, tâches, affectations de réunion et consentement S-290. |
| Surveillant de groupe | Ses propres données et les données de son groupe : proclamateurs, rapports, pionniers, territoires, tâches, groupe et visites. |
| Surveillant du territoire | Groupes et territoires, visites et affectations associées ; ses propres données. Pas de lecture des profils ou rapports des autres proclamateurs. |
| Secrétaire | Rapports et records de pionnier de la congrégation, lecture des profils nécessaires, tâches qui lui sont attribuées, documents confidentiels, audit et consentements S-290. |
| Anciens (COBE) | Lecture élargie des données de la congrégation, gestion des réunions et tâches, lecture de l’audit et des consentements. |
| Administrateur local | Gestion des utilisateurs dans sa congrégation et gestion des données de cette congrégation. |
| Coordinateur VCM | Programmes, ordres du jour, décisions et affectations de réunion, plus ses propres données. |
| Administrateur technique | Gestion centralisée des utilisateurs, rôles, invitations, membres et sessions. Aucun accès aux données des congrégations via les tables métier. |

Les permissions `*_own` sont accordées à tous les rôles de congrégation, sauf `TECHNICAL_ADMIN`. Les permissions partagées restent réservées aux rôles explicitement prévus dans `role_permissions`.

## Isolation et intégrité

- Chaque table métier avec `congregation_id` possède une policy restrictive `congregation_isolation`.
- Les fonctions de contrôle vérifient que les groupes, proclamateurs, territoires, affectations et assignataires appartiennent à la même congrégation.
- Les profils et sessions multi-congrégations produisent une trace d’audit par congrégation.
- Les tables `audit_logs`, `data_versions` et `sync_operations` n’autorisent pas les écritures directes des utilisateurs authentifiés. Les écritures sont réservées au backend de confiance ou aux triggers.
- `audit_logs` est en ajout seul : `INSERT`, `UPDATE` et `DELETE` directs sont retirés des rôles API et un trigger bloque la modification ou la suppression.

## Authentification à deux facteurs

La migration impose `aal2` avec un facteur MFA vérifié pour les frères nommés et les administrateurs. Les tokens sans claim `aal` sont traités comme `aal1`.

Le parcours client Supabase Auth est :

1. `supabase.auth.mfa.enroll()` pour enregistrer un facteur TOTP ;
2. `supabase.auth.mfa.challenge()` pour démarrer le défi ;
3. `supabase.auth.mfa.verify()` pour vérifier le code ;
4. actualiser la session pour obtenir un token `aal2`.

L’activation de MFA dans Supabase Auth et l’enrollment des utilisateurs restent nécessaires. Une interface d’enrollment seule ne suffit pas : les policies RLS bloquent les données sensibles tant que `mfa_satisfied()` est faux. En cas de perte d’accès, utiliser le dashboard ou un processus service-role de confiance pour la récupération, sans contourner les policies par le client.

## Consentement S-290

La table `publisher_consents` enregistre le formulaire `S-290`, sa version, le consentement, les dates, la personne qui l’a recueilli et les métadonnées. Le proclamateur peut enregistrer son propre consentement ; le secrétaire et l’administrateur local peuvent le gérer pour leur congrégation.

Cette implémentation technique ne constitue pas une validation juridique du formulaire S-290.

## Déploiement et retour arrière

1. Sauvegarder la base et vérifier les droits du projet Supabase.
2. Appliquer la migration sur une branche de développement et exécuter les scénarios de test.
3. Vérifier les policies, les triggers, les fonctions et les grants avant le projet principal.
4. Pour revenir en arrière, restaurer la sauvegarde ou appliquer une migration inverse validée ; ne pas supprimer les journaux d’audit.

## Limite du PWA actuel

Le fichier `index.html` utilise encore `localStorage` et un code local de 4 à 6 chiffres. Cette migration backend ne rend pas confidentielles les données déjà stockées dans ce PWA. Il faut connecter le client à Supabase Auth et aux tables protégées, ou ne pas utiliser le PWA local pour des données personnelles sensibles, avant de considérer la confidentialité de bout en bout comme terminée.
