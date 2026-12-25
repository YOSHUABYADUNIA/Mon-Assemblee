# Scénarios de validation RLS

Exécuter ces scénarios sur une branche de développement Supabase avec deux congrégations isolées et des utilisateurs de test pour chaque rôle. Ne pas utiliser de données de production.

## Isolation

- Un utilisateur de congrégation A ne lit ni ne modifie aucune ligne de congrégation B.
- Un changement de `congregation_id` est refusé.
- Une référence à un groupe, proclamateur, territoire ou utilisateur de l’autre congrégation est refusée.
- Un administrateur technique ne lit aucune table métier de congrégation.

## Proclamateur

- Lecture et écriture de son propre profil, rapport, pionnier, territoire, tâche, affectation et consentement S-290 : autorisées.
- Lecture d’un autre proclamateur, de ses rapports, de son consentement ou de ses tâches : refusée.
- Attribution d’un rôle ou modification du `privilege` de son profil : refusée.

## Surveillant de groupe

- Lecture et écriture des données de son groupe : autorisées.
- Lecture des données d’un autre groupe : refusée.
- Modification du groupe ou des proclamateurs d’un autre groupe : refusée.
- Lecture des consentements et de l’audit de la congrégation : refusée.

## Surveillant du territoire

- Gestion des groupes, territoires et visites : autorisée selon les permissions.
- Lecture des profils et rapports des autres proclamateurs : refusée.
- Lecture des consentements et de l’audit : refusée.

## Secrétaire et anciens

- Secrétaire : lecture et gestion des rapports et records de pionnier de la congrégation, tâches attribuées, audit et consentements : autorisées.
- Anciens : lecture élargie, réunions et tâches : autorisées selon la matrice.
- Aucun des deux ne reçoit la gestion centralisée des utilisateurs.

## Audit

- Modification d’un rapport ou d’un proclamateur produit une ligne `audit_logs` avec ancien et nouvel état.
- `UPDATE` et `DELETE` sur `audit_logs` sont refusés pour les rôles API.
- Un proclamateur ne peut pas lire le journal d’audit de la congrégation.
- Un administrateur technique ne lit que les audits de gestion des utilisateurs.

## S-290

- Le proclamateur enregistre son propre consentement : autorisé.
- Il enregistre ou modifie le consentement d’un autre proclamateur : refusé.
- Le secrétaire enregistre le consentement d’un proclamateur de sa congrégation : autorisé.
- Une référence à un proclamateur d’une autre congrégation : refusée.

## MFA

- Un frère nommé avec `aal1` ou sans facteur vérifié est bloqué sur les données sensibles.
- Un frère nommé avec `aal2` et un facteur vérifié accède selon son rôle.
- Un proclamateur non nommé conserve son accès à ses propres données avec `aal1`.
- Un administrateur technique avec `aal1` ne peut pas modifier les utilisateurs ; avec `aal2`, il gère uniquement les utilisateurs.
