# Authentification, rôles et confidentialité — Mon Assemblée

## Périmètre

La migration `supabase/migrations/2026-12-26_mon_assemblee_auth.sql` initialise le projet Supabase **Mon Assemblée** (`iuesvhqcjkngbdaxybkg`) avec Supabase Auth, les profils, les congrégations, les groupes, les membres, les rapports, les tâches, les rôles, l’audit et les policies RLS. Les migrations `2026-12-27_coordinator_ministry.sql`, `2026-12-28_proclaimer_assembly.sql`, `2026-12-28_roles_structure.sql` et `2026-12-28_roles_refinements.sql` ajoutent les programmes, publications, demandes/avis, territoires, fonctions, rôles d’assemblée avec adjoints, attributions de prédication et gestion des assemblées de la plateforme.

Le PWA synchronise **membres**, **rapports mensuels**, **tâches**, **programmes de réunions**, **activités mensuelles**, **publications d’assemblée**, **demandes/avis**, **territoires**, **fonctions**, **rôles d’assemblée** et **attributions de prédication**. Les autres modules utilisables progressivement restent dans `jw_assemblee_modules_v2` dans `localStorage` ; ils ne sont pas encore migrés.

## Matrice des rôles

| Rôle | Accès principal |
| --- | --- |
| Proclamateur | Lecture des membres de son assemblée, publications et avis, territoire assigné et rapport de prédication personnel ; ne peut pas ajouter d’autres fiches membres. |
| Surveillant de groupe | Les membres, rapports et tâches de son groupe, plus son propre groupe. |
| Surveillant du territoire | Lecture des membres pour attribuer les territoires, gestion des territoires et publication d’assemblée ; pas la modification des fiches membres. |
| Assistant ministériel | Lecture des membres sans ajout ; fonctions `ACCUEIL`, `SONORISATION`, `PROPRETE_SALLE`, `PUBLICATIONS` ou `COMPTABLE` selon les attributions de `member_functions`. |
| Secrétaire | Ajout, modification et suppression des fiches membres et des comptes non privilégiés de son assemblée, lecture et gestion des rapports, publication d’assemblée et traitement des demandes. |
| Anciens (COBE) | Lecture et ajout de tous les membres de leur assemblée, avec adresse, dates de naissance et de baptême ; lecture élargie des rapports et tâches, gestion des tâches, publication d’assemblée et lecture de l’audit. |
| Coordinateur du collège des anciens (`COBE_COORDINATOR`) | Ajout, modification et suppression des fiches membres et des comptes non privilégiés de sa congrégation, attributions des programmes semaine/week-end, tâches et fonctions de sa congrégation, attribution des rôles d’accès non privilégiés, rôles avec adjoints et attributions de prédication. |
| Administrateur local | Gestion des données principales et des profils non privilégiés de sa congrégation. |
| Coordinateur VCM | Programme des réunions et attributions individuelles semaine/week-end de sa congrégation, ses propres données et publication d’assemblée. |
| Administrateur technique | CRUD global des profils, fiches membres et comptes Auth de toutes les assemblées (ajouter, modifier, supprimer), attribution de tous les rôles d’accès (dont `PROCLAIMER` et `COBE`, sauf `TECHNICAL_ADMIN` et `LOCAL_ADMIN` réservés à la plateforme), attribution de toutes les fonctions (dont assistant ministériel), rôles d’assemblée et services de prédication de toutes les assemblées, et gestion des assemblées de la plateforme, sans appartenance à une assemblée ni fiche membre. |

## Premier compte et inscription

1. Dans le SQL Editor Supabase, récupérer le code aléatoire de `setup_secrets` avec un accès administrateur. Ce code est à usage unique et ne doit pas être commité.
2. Créer le premier compte depuis le PWA avec ce code, le nom de l’assemblée et son code. Le trigger Auth crée la congrégation et attribue `LOCAL_ADMIN` au premier profil.
3. Les comptes suivants peuvent utiliser le code de l’assemblée ou, sans code, indiquer le nom exact de leur assemblée. Si une seule assemblée active correspond au nom, sans tenir compte de la casse, le trigger leur attribue `PROCLAIMER` et les active. Sans correspondance ou en cas de doublon, le profil reste `pending`.
4. L’administrateur technique n’appartient à aucune congrégation et peut gérer tous les utilisateurs de toutes les assemblées (ajouter, modifier, supprimer) via la migration `2026-12-30_user_management.sql` et la fonction Edge Supabase `supabase/functions/manage-users`. Le coordinateur COBE et le secrétaire gèrent uniquement les membres et comptes non privilégiés de leur propre assemblée. Aucun utilisateur ne peut modifier son propre rôle, son propre statut ni se supprimer lui-même.
5. La 2FA TOTP reste disponible dans le PWA, mais n’est plus obligatoire pour les rôles nommés depuis la migration `2026-12-26_disable_mfa.sql`.

Le trigger ne permet pas à un utilisateur de choisir un rôle élevé. Le rattachement par nom est limité à une correspondance unique avec une assemblée active.

## Gestion des utilisateurs et des membres

- `TECHNICAL_ADMIN` peut lire, ajouter, modifier et supprimer les profils, les fiches `members` et les comptes Auth de toutes les assemblées. Il ne peut pas appartenir lui-même à une assemblée ni être lié à une fiche membre.
- L’administrateur technique ne peut pas modifier ou supprimer son propre compte, un compte `TECHNICAL_ADMIN`, un compte `LOCAL_ADMIN` ou un administrateur de plateforme actif. L’attribution des rôles privilégiés reste limitée aux règles existantes.
- `COBE_COORDINATOR`, `SECRETARY` et `LOCAL_ADMIN` peuvent ajouter, modifier et supprimer les fiches membres et les comptes Auth non privilégiés de leur assemblée active uniquement. Ils ne peuvent pas gérer les membres d’une autre assemblée ni les comptes privilégiés.
- La création, la modification et la suppression des comptes de connexion `auth.users` passent par la fonction Edge `supabase/functions/manage-users` (clé service role côté serveur, migration `2026-12-30_user_management.sql`) et sont journalisées dans `audit_logs` ; la suppression d’un profil seul ne supprime pas le compte Auth.

## Rapports de prédication et attributions de programme

- Les membres actifs de l’assemblée, dont les proclamateurs et assistants ministériels, peuvent lire les fiches membres. Seuls les rôles autorisés peuvent ajouter, modifier ou supprimer ces fiches ; les anciens peuvent ajouter mais pas modifier ou supprimer.
- Les fonctions des assistants sont portées par `member_functions` : `ACCUEIL`, `SONORISATION`, `PROPRETE_SALLE`, `PUBLICATIONS` et `COMPTABLE`. Elles donnent accès aux espaces correspondants sans leur donner le droit d’ajouter des membres.
- Les entrées de ces modules sont persistées dans `assistant_function_entries` avec RLS : les assistants gèrent leur fonction, les anciens/coordinateurs/administrateurs locaux gèrent leur assemblée, et le secrétaire gère aussi les publications et la comptabilité.
- Un proclamateur peut créer son propre rapport dans `preaching_reports`, avec le nombre d’heures effectuées et le nombre d’études de la Bible (`bible_studies`). Les rôles `PIONNIER_AUXILIAIRE`, `PIONNIER_PERMANENT`, `PIONNIER_SPECIAL` et `MISSIONNAIRE` imposent respectivement 30, 50, 100 et 100 heures.
- À l’envoi d’un rapport `Envoyé`, un trigger crée une notification pour chaque secrétaire actif de l’assemblée, avec les heures et le nombre d’études.
- `COBE_COORDINATOR` et `LOCAL_ADMIN` gèrent les fonctions, rôles d’assemblée et attributions de prédication de leur congrégation ; `TECHNICAL_ADMIN` (et les administrateurs de plateforme) peuvent les gérer dans toutes les assemblées via `can_manage_assignment` et les policies de lecture élargies.
- `COBE_COORDINATOR` et `VCM_COORDINATOR` peuvent ajouter, modifier et supprimer les attributions de `meeting_program_assignments` dans leur assemblée. Chaque attribution liée à un membre et à son compte crée une notification directe pour ce destinataire.

## Confirmation e-mail et Vercel

Le PWA utilise `window.location.origin` comme `emailRedirectTo`. Dans **Supabase Dashboard → Authentication → Settings → URL Configuration**, définissez **Site URL** et **Redirect URLs** avec l’URL Vercel de production, par exemple `https://votre-projet.vercel.app/**`. Ajoutez aussi `http://localhost:3000/**` pour le développement local si nécessaire, puis renvoyez l’e-mail de confirmation.

## Configuration GitHub/Pages

Créer les secrets GitHub suivants sur `YOSHUABYADUNIA/Mon-Assemblee` :

- `SUPABASE_URL` : URL API du projet Supabase Mon Assemblée.
- `SUPABASE_PUBLISHABLE_KEY` : clé publishable du projet, jamais la clé service-role.

Le script `scripts/prepare-static.mjs` génère le site statique et injecte les variables au build. Pour Vercel, `vercel.json` exécute ce script et publie `public`. Configurez `SUPABASE_URL` et `SUPABASE_PUBLISHABLE_KEY`, ou `NEXT_PUBLIC_SUPABASE_URL` et `NEXT_PUBLIC_SUPABASE_ANON_KEY`, dans Vercel ou GitHub. Le workflow Pages utilise les mêmes variables. Les valeurs ne sont pas commitées ; le fichier `supabase-config.js` versionné ne contient que des placeholders.

## Structure des rôles et attributions

- `profiles.role_id` conserve uniquement les rôles d’accès (`PROCLAIMER`, `COBE_COORDINATOR`, `SECRETARY`, `VCM_COORDINATOR`, `SERVICE_OVERSEER`, etc.).
- La colonne `roles.category` distingue `access`, `function`, `assembly` et `ministry`. Les adjoints ont `is_adjoint = true` et un `parent_role_id`.
- `member_functions` contient les fonctions **Ancien** et **Assistant ministériel**, avec **une seule fonction par membre**. Le formulaire de fiche membre ne les définit plus ; les anciennes valeurs sont conservées lors d’une édition.
- `member_assembly_roles` contient les rôles d’assemblée. Un membre peut avoir **plusieurs rôles d’assemblée**, mais chaque rôle principal doit avoir un adjoint différent, appartenant à la même congrégation ; un rôle adjoint ne demande pas d’adjoint supplémentaire.
- `ministry_assignments` contient **Missionnaire**, **Pionnier spécial**, **Pionnier permanent**, **Pionnier auxiliaire** et **Proclamateur non baptisé**, avec **une seule attribution de prédication par membre**.
- Seuls le coordinateur COBE et l’administrateur local de la congrégation gèrent ces attributions. L’administrateur technique ne les gère pas depuis une congrégation, mais peut créer, modifier ou suspendre les assemblées enregistrées dans `congregations` ; la suppression d’une assemblée reste interdite via l’API.
- Les triggers et la contrainte `profiles_technical_admin_no_congregation` empêchent toute congrégation, tout groupe ou toute fiche membre d’être associé à un administrateur technique.

## Proclamateurs, publications et territoires

- Un proclamateur ne peut pas insérer une fiche membre via l’API et les boutons d’ajout sont masqués. La création automatique de sa propre fiche par `sync_profile_member` reste assurée.
- Les publications de `assembly_publications` sont lisibles par tous les membres actifs de la congrégation. Seuls les coordinateurs COBE/VCM, le secrétaire, le responsable de service, les anciens et l’administrateur local peuvent les créer ou les modifier.
- Un membre peut envoyer une demande de publication ou un avis avec `assembly_requests`. Les demandes de publication sont visibles par leur auteur et les responsables ; les avis sont lisibles par la congrégation. Seuls les responsables peuvent traiter les demandes.
- Un proclamateur lit uniquement les territoires dont sa fiche membre est assignée. Le responsable de service et l’administrateur local gèrent les territoires et peuvent lire les membres pour faire l’attribution.
- Les rapports mensuels et les autres données privées ne sont pas rendus publics par ce mécanisme de publication.

## Mon espace et activité mensuelle

- Chaque utilisateur voit le programme des réunions de sa congrégation en lecture seule et peut ouvrir le détail des attributions.
- Il modifie uniquement son nom et son téléphone dans son profil ; son rôle et sa congrégation ne sont pas modifiables depuis cet écran.
- Son activité de prédication est enregistrée par membre, année et mois, avec les heures, les études bibliques et des notes facultatives.
- Les tables `meeting_programs` et `ministry_activities` ont RLS activé, une isolation par congrégation et une journalisation des modifications.

## Isolation, audit et MFA

- Les tables métier sont isolées par `congregation_id` et par le profil actif de l’utilisateur.
- Les références entre membres, groupes, rapports, tâches et profils sont vérifiées pour empêcher les références entre congrégations.
- `audit_logs` est en ajout seul et lisible uniquement par les rôles autorisés.
- Les policies MFA restent en place, mais la migration `2026-12-26_disable_mfa.sql` rend `requires_mfa()` faux : l’obligation 2FA est désactivée pour tous les rôles. Les facteurs déjà enregistrés ne sont pas supprimés.

## Déploiement et limite

Faire une sauvegarde avant d’appliquer la migration à un projet non vide. Le PWA ne doit pas être présenté comme entièrement migré tant que les autres modules locaux ne sont pas connecté à Supabase.
