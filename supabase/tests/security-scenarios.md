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
- L’administrateur local gère les profils et les données principales de sa congrégation.
- L’administrateur technique gère les utilisateurs et rôles sans lire les tables métier.

## Intégrité

- Changer `congregation_id` est refusé.
- Référencer un membre, un groupe, un rapport ou un utilisateur d’une autre congrégation est refusé.
- Un utilisateur non autorisé ne peut pas changer le rôle, le groupe ou le propriétaire d’un enregistrement.

## Audit et MFA

- toute création, modification ou suppression d’un membre, rapport, tâche ou profil produit une entrée `audit_logs` ;
- `UPDATE` et `DELETE` sur `audit_logs` sont refusés pour les rôles API ;
- un rôle nommé avec `aal1` ou sans facteur vérifié est bloqué sur les données sensibles ;
- un rôle nommé avec `aal2` et un facteur vérifié accède selon sa matrice ;
- un proclamateur non nommé conserve l’accès à ses propres données avec `aal1`.
