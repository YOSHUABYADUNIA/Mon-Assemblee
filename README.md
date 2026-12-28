# Mon Assemblée

**Une assemblée organisée, une coordination sereine.**

Identité premium : bleu nuit, nuances ivoire et accent champagne, avec un emblème original représentant une communauté réunie.

Mon Assemblée est une application web progressive (PWA) indépendante destinée à faciliter la coordination quotidienne d'une assemblée locale : organisation des réunions, suivi des responsabilités, activité de prédication, communication interne et gestion des informations selon les droits de chaque utilisateur.

> Projet indépendant : il ne constitue pas une application officielle. Les marques, publications et contenus de tiers restent la propriété de leurs détenteurs.

## Principes

- Clarté opérationnelle : chaque responsable retrouve les tâches relevant de sa responsabilité.
- Confidentialité : séparation des assemblées et contrôle d'accès par rôle avec Supabase RLS.
- Continuité : application installable et consultation hors ligne des ressources déjà mises en cache.
- Simplicité mobile : interface tactile adaptée aux petits écrans.
- Traçabilité : journalisation des opérations sensibles.
- Évolution progressive : préserver les modules existants et migrer les données locales par étapes.

## Modules

L'application comprend notamment les membres, programmes de réunions, activité de prédication, territoires, publications et avis, demandes, fonctions et rôles, ainsi que des espaces de responsables.

Le périmètre réellement synchronisé avec Supabase est décrit dans docs/security-roles.md. Certains modules restent locaux dans le navigateur : l'application ne doit donc pas être présentée comme entièrement synchronisée avant leur migration et leur validation.

## Architecture actuelle

- Interface : HTML, CSS et JavaScript.
- Backend : Supabase Auth, PostgreSQL et RLS.
- Mode installable : PWA, manifest et service worker.
- Hébergement : build statique pour Vercel et GitHub Pages.
- Configuration : variables d'environnement injectées au build.

Variables attendues :
- SUPABASE_URL
- SUPABASE_PUBLISHABLE_KEY (ou la clé anon historique)

La clé publishable/anon est destinée au client public et doit toujours être protégée par des politiques RLS correctes. Ne jamais placer une clé service_role, un mot de passe ou un secret privé dans le dépôt ou le navigateur.

## Build local

Le build nécessite Node.js et les deux variables Supabase :

    SUPABASE_URL="https://<project-ref>.supabase.co" \
    SUPABASE_PUBLISHABLE_KEY="<publishable-key>" \
    node scripts/prepare-static.mjs

Le résultat est généré dans public/ par défaut. Le workflow GitHub Pages utilise _site/.

## Sécurité et qualité

Avant toute migration SQL sur un environnement contenant des données réelles : effectuer une sauvegarde vérifiée, tester sur un projet Supabase de test, valider les politiques RLS avec deux assemblées et plusieurs rôles, puis contrôler inscription, connexion, récupération de compte et synchronisation.

Les scénarios manuels sont documentés dans supabase/tests/security-scenarios.md. Ils ne remplacent pas encore une suite de tests automatisés.

## Feuille de route

Consulter docs/modernisation-identite-produit.md pour l'audit de départ, la direction de marque et les étapes de modernisation sans rupture.
