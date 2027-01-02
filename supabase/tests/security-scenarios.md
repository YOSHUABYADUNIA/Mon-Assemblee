# Scénarios de validation — Mon Assemblée

Exécuter ces scénarios sur un projet Supabase de test avec deux congrégations et des comptes de test. Ne pas utiliser de données de production.

## Inscription et profil

- Le premier compte avec le code `setup_secrets` crée la congrégation et reçoit `LOCAL_ADMIN`.
- Un compte suivant avec le code de congrégation reçoit `PROCLAIMER`.
- Sans code, un nom correspondant à une seule assemblée active, sans tenir compte de la casse, reçoit `PROCLAIMER` et est actif.
- Un nom absent, inconnu ou correspondant à plusieurs assemblées actives laisse le profil `pending`.
- Un code de congrégation inconnu ne déclenche pas le rattachement par nom.
- Un utilisateur ne peut pas choisir `LOCAL_ADMIN`, `TECHNICAL_ADMIN` ou un autre rôle élevé dans les métadonnées de son compte.
- L’administrateur technique peut lire, ajouter, modifier et supprimer les profils et fiches membres de toutes les assemblées, sous réserve des protections des comptes privilégiés.
- Le coordinateur COBE et le secrétaire peuvent ajouter, modifier et supprimer les fiches membres de leur assemblée active uniquement.
- Le coordinateur COBE et le secrétaire ne peuvent pas modifier les membres d’une autre assemblée ni gérer les profils ou les comptes Auth privilégiés ; la gestion des comptes non privilégiés de leur propre assemblée passe par la fonction Edge `manage-users`.
- L’administrateur technique ne peut pas modifier ou supprimer son propre compte, un compte `TECHNICAL_ADMIN`, un compte `LOCAL_ADMIN` ou un administrateur de plateforme actif.

## Rapports et attributions de programme

- Les anciens peuvent ajouter tous les membres de leur assemblée, avec adresse, date de naissance et date de baptême, mais ne peuvent pas modifier ou supprimer ces fiches.
- Les proclamateurs et assistants ministériels lisent les membres de leur assemblée sans pouvoir ajouter d’autres fiches.
- Les fonctions `ACCUEIL`, `SONORISATION`, `PROPRETE_SALLE`, `PUBLICATIONS` et `COMPTABLE` sont attribuées via `member_functions` et ne donnent pas le droit d’ajouter des membres.
- Les entrées `assistant_function_entries` sont lisibles et modifiables par l’assistant de la fonction, les responsables autorisés de la même assemblée et le secrétaire pour les publications/comptabilité ; une autre assemblée reste interdite.
- Un rapport de prédication ne peut être créé que pour son propre compte ; il comprend les heures effectuées et le nombre d’études de la Bible (`bible_studies`), et les heures sont de 30, 50, 100 ou 100 selon le rôle de pionnier.
- L’envoi d’un rapport crée une notification pour les secrétaires actifs de l’assemblée, avec les heures et le nombre d’études.
- `COBE_COORDINATOR` et `LOCAL_ADMIN` gèrent `member_functions`, `member_assembly_roles` et `ministry_assignments` de leur congrégation ; l’administrateur technique et les administrateurs de plateforme peuvent les gérer dans toutes les assemblées.
- Le coordinateur COBE et le responsable VCM gèrent les attributions semaine/week-end de leur assemblée ; le destinataire reçoit une notification directe et aucun accès à une autre assemblée n’est accordé.

## Isolation et rôles

- Un utilisateur de congrégation A ne lit ni ne modifie aucune donnée de congrégation B.
- Un proclamateur lit les membres de son assemblée, les publications et avis, son territoire assigné et peut envoyer son propre rapport de prédication ; il ne peut pas ajouter d’autres fiches membres.
- La création automatique de la fiche membre liée à un nouveau compte reste assurée par le trigger, sans donner à ce compte le droit d’ajouter d’autres membres.
- Un surveillant de groupe accède aux membres, rapports et tâches de son groupe, mais pas à un autre groupe.
- Un surveillant du territoire lit les membres pour attribuer les territoires et gère les territoires, mais ne modifie pas les fiches membres ou les rapports des autres.
- Le secrétaire gère les membres de son assemblée (ajout, modification, suppression), lit les rapports et ne modifie pas les tâches des autres.
- Les anciens lisent les données élargies et gèrent les tâches.
- Le coordinateur COBE gère les membres de sa congrégation (ajout, modification, suppression), les fonctions, les rôles avec adjoints et les attributions de prédication, sans accès à une autre congrégation.
- Le coordinateur COBE ne lit pas les données d’une autre congrégation et ne modifie pas un compte privilégié.
- L’administrateur local gère les profils et les données principales de sa congrégation.
- L’administrateur technique gère les utilisateurs, les assemblées de la plateforme et l’attribution de tous les rôles d’accès et de fonctions, sans congrégation, groupe ou fiche membre d’assemblée.

## Intégrité

- Changer `congregation_id` est refusé.
- Référencer un membre, un groupe, un rapport ou un utilisateur d’une autre congrégation est refusé.
- Un utilisateur non autorisé ne peut pas changer le rôle, le groupe ou le propriétaire d’un enregistrement.
- Un proclamateur ne peut pas modifier son propre rôle ni attribuer `COBE_COORDINATOR`, `LOCAL_ADMIN` ou `TECHNICAL_ADMIN`.
- Un coordinateur COBE ne peut pas modifier son propre rôle ni rétrograder un administrateur local, un coordinateur COBE ou un administrateur technique.
- Un gestionnaire de rôle non technique ne peut pas modifier l’e-mail d’un profil via la table `profiles`.
- Un membre lit le programme de sa congrégation mais ne peut pas le modifier ; il peut créer et modifier sa propre activité mensuelle.
- Un proclamateur ne peut pas insérer une fiche membre via `members_insert`, y compris pour lui-même ; seul le trigger de synchronisation du profil peut créer sa fiche liée.
- Un proclamateur lit les publications de sa congrégation mais ne peut pas les créer, les modifier ou les supprimer.
- Un proclamateur peut créer sa propre demande de publication ou son propre avis ; il lit les avis de la congrégation, mais pas les demandes de publication des autres.
- Un proclamateur ne lit que son territoire assigné ; un responsable de service peut attribuer un territoire à un membre de sa congrégation.
- Un administrateur technique ne peut pas avoir `congregation_id` ou `group_id` non nul, ni être lié à une fiche `members`.
- Un administrateur technique peut attribuer tous les rôles d’accès via `profiles.role_id` (dont `PROCLAIMER` et `COBE`), sauf `TECHNICAL_ADMIN` et `LOCAL_ADMIN` qui restent réservés à un administrateur de plateforme ; il ne peut pas modifier son propre rôle.
- Un administrateur technique peut créer, modifier ou suspendre une assemblée via `congregations`, mais ne peut pas la supprimer via l’API.
- Un membre ne peut avoir qu’une fonction dans `member_functions` et qu’une attribution de prédication dans `ministry_assignments`.
- Un membre peut avoir plusieurs rôles dans `member_assembly_roles`, chacun avec son adjoint lorsqu’il s’agit d’un rôle principal.
- Un coordinateur COBE ne peut pas attribuer `COBE_COORDINATOR`, `LOCAL_ADMIN` ou `TECHNICAL_ADMIN`, mais peut gérer les attributions de sa propre congrégation.
- Les nouvelles fonctions, rôles d’assemblée et attributions de prédication ne peuvent pas être placés dans `profiles.role_id` ; ils utilisent leurs tables dédiées.
- Une attribution de rôle d’assemblée principal sans adjoint, avec un adjoint d’une autre congrégation ou avec le même membre comme adjoint est refusée.
- Deux activités pour le même membre, la même année et le même mois sont refusées par la contrainte d’unicité.

## Gestion des utilisateurs

- L’administrateur technique lit, crée (via `manage-users`), modifie et supprime les utilisateurs de toutes les assemblées et les comptes en attente, sans jamais pouvoir se supprimer ni modifier son propre rôle, statut ou rattachement.
- Le coordinateur COBE et le secrétaire ajoutent, modifient et suppriment uniquement les membres et comptes non privilégiés de leur propre assemblée ; toute action sur une autre assemblée est refusée.
- Le coordinateur COBE peut attribuer les rôles d’accès non privilégiés dans sa congrégation, mais pas `COBE_COORDINATOR`, `LOCAL_ADMIN` ni `TECHNICAL_ADMIN`.
- Le secrétaire ne peut modifier ni le rôle d’accès, ni l’e-mail dans `profiles`, ni la congrégation d’un utilisateur, et ne peut pas modifier ou supprimer un compte privilégié.
- L’attribution du rôle `TECHNICAL_ADMIN` à un compte lié à une fiche membre ou avec une congrégation/groupe non nul est refusée.
- La création de compte avec mot de passe et la suppression définitive dans `auth.users` passent exclusivement par la fonction Edge `manage-users` (jamais via la clé `service_role` dans le navigateur).

## Audit et MFA

- toute création, modification ou suppression d’un membre, rapport, tâche, programme, activité mensuelle, publication, demande/avis, territoire, fonction, rôle d’assemblée ou attribution de prédication produit une entrée `audit_logs` ;
- `UPDATE` et `DELETE` sur `audit_logs` sont refusés pour les rôles API ;
- la migration de désactivation de la 2FA conserve `requires_mfa()` à `false` : les rôles nommés ne sont pas bloqués avec `aal1` ;
- les facteurs 2FA déjà enregistrés ne sont pas supprimés et restent disponibles si l’obligation est réactivée ensuite.
