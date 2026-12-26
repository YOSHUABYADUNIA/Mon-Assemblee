# Scénarios de validation — Mon Assemblée

Exécuter ces scénarios sur un projet Supabase de test avec deux congrégations et des comptes de test. Ne pas utiliser de données de production.

## Inscription et profil

- Le premier compte avec le code `setup_secrets` crée la congrégation et reçoit `LOCAL_ADMIN`.
- Un compte suivant avec le code de congrégation reçoit `PROCLAIMER`.
- Un code de congrégation inconnu ou absent laisse le profil `pending`.
- Un utilisateur ne peut pas choisir `LOCAL_ADMIN`, `TECHNICAL_ADMIN` ou une autre congrégation dans les métadonnées de son compte.

## Isolation et rôles

- Un utilisateur de congrégation A ne lit ni ne modifie aucune donnée de congrégation B.
- Un proclamateur lit et modifie uniquement son membre, ses rapports et ses tâches.
- Un surveillant de groupe accède aux membres, rapports et tâches de son groupe, mais pas à un autre groupe.
- Un surveillant du territoire gère les groupes mais ne lit pas les membres ou rapports des autres.
- Le secrétaire lit tous les membres et rapports, gère les rapports et ne modifie pas les tâches des autres.
- Les anciens lisent les données élargies et gèrent les tâches.
- Le coordinateur COBE lit les membres et tâches nécessaires à ses réunions et attribue les rôles non privilégiés de sa congrégation.
- Le coordinateur COBE ne lit pas les données d’une autre congrégation et ne modifie pas un compte privilégié.
- L’administrateur local gère les profils et les données principales de sa congrégation.
- L’administrateur technique gère les utilisateurs et rôles sans lire les tables métier.

## Intégrité

- Changer `congregation_id` est refusé.
- Référencer un membre, un groupe, un rapport ou un utilisateur d’une autre congrégation est refusé.
- Un utilisateur non autorisé ne peut pas changer le rôle, le groupe ou le propriétaire d’un enregistrement.
- Un proclamateur ne peut pas modifier son propre rôle ni attribuer `COBE_COORDINATOR`, `LOCAL_ADMIN` ou `TECHNICAL_ADMIN`.
- Un coordinateur COBE ne peut pas modifier son propre rôle ni rétrograder un administrateur local, un coordinateur COBE ou un administrateur technique.
- Un gestionnaire de rôle non technique ne peut pas modifier l’e-mail d’un profil via la table `profiles`.
- Un membre lit le programme de sa congrégation mais ne peut pas le modifier ; il peut créer et modifier sa propre activité mensuelle.
- Deux activités pour le même membre, la même année et le même mois sont refusées par la contrainte d’unicité.

## Audit et MFA

- toute création, modification ou suppression d’un membre, rapport, tâche, programme ou activité mensuelle produit une entrée `audit_logs` ;
- `UPDATE` et `DELETE` sur `audit_logs` sont refusés pour les rôles API ;
- la migration de désactivation de la 2FA conserve `requires_mfa()` à `false` : les rôles nommés ne sont pas bloqués avec `aal1` ;
- les facteurs 2FA déjà enregistrés ne sont pas supprimés et restent disponibles si l’obligation est réactivée ensuite.
