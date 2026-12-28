# Modernisation de Mon Assemblée — identité et feuille de route

État de référence : branche main, audit du 28 décembre 2026.
Objectif : rendre le produit reconnaissable, cohérent, fiable et utile au quotidien, sans sacrifier les fonctions déjà développées.

## 1. Diagnostic du dépôt

### Points solides à préserver

- Application PWA installable, service worker et icônes dédiées.
- Supabase Auth et architecture multi-assemblées.
- Migrations définissant rôles, fonctions, attributions, intégrité et politiques RLS.
- Espaces fonctionnels pour COBE, VCM, secrétariat, service, programmes, territoires, rapports et communication.
- Déploiement statique prévu pour Vercel et GitHub Pages.

### Limites constatées

1. Identité générique : plusieurs libellés visibles utilisent « Gestion de l'Assemblée Locale » ou « Assemblée Locale », alors que le dépôt et l'authentification utilisent « Mon Assemblée ». Le nom, le vocabulaire, les icônes et les métadonnées ne sont pas unifiés.
2. Interface monolithique : l'essentiel de l'interface est dans un grand fichier index.html d'environ 241 Ko. Cela ralentit les évolutions et augmente le risque de régression.
3. Synchronisation partielle : docs/security-roles.md indique que onze ensembles de données sont synchronisés avec Supabase, tandis que d'autres modules restent dans localStorage.
4. Configuration du déploiement : supabase-config.js contient des marqueurs de remplacement. scripts/prepare-static.mjs exige les variables Supabase au build ; une variable absente fait échouer celui-ci.
5. Service worker : le cache porte actuellement le nom assemblee-locale-v1.5.0. Chaque livraison qui change l'app shell doit provoquer une nouvelle version du cache et un test de mise à jour.
6. MFA désactivée : la migration 2026-12-26_disable_mfa.sql fait retourner false à requires_mfa(). Ce choix doit être réévalué pour les comptes privilégiés.
7. Tests principalement documentaires : les scénarios RLS existent sous forme de document, mais aucune suite automatisée couvrant les rôles, l'isolation inter-assemblées, l'inscription et la synchronisation n'apparaît dans l'arborescence auditée.

## 2. Identité originale proposée

### Nom
Mon Assemblée

### Signature
Une assemblée organisée, une coordination sereine.

### Positionnement
Un espace numérique de coordination locale qui aide chaque responsable à préparer, suivre et partager les activités dont il a la charge, tout en donnant à chaque membre un accès simple aux informations qui le concernent.

### Piliers différenciants

- Tableau de bord par responsabilité : les priorités d'un coordinateur, d'un secrétaire, d'un responsable VCM, d'un responsable de service et d'un proclamateur sont différentes.
- Coordination hebdomadaire : relier programme, affectations, rappels et historique.
- Gestion multi-assemblées cloisonnée : chaque assemblée ne voit que ses propres données.
- Continuité mobile : PWA installable, consultation hors ligne des contenus disponibles et synchronisation explicite.
- Communication encadrée : publications et demandes avec auteur, statut et droits clairement définis.

### Direction visuelle

- Bleu nuit profond pour la confiance, bleu clair pour l'action, fond ivoire/gris très clair pour le confort, vert doux pour les confirmations.
- Logo original évoquant un lieu de réunion et des personnes réunies, sans reprendre un logo, emblème ou symbole officiel appartenant à un tiers.
- Typographie sans-serif lisible, hiérarchie simple, titres courts et chiffres bien visibles.
- Cartes sobres, navigation mobile limitée aux destinations essentielles, états vides utiles, boutons cohérents et contraste accessible.
- Ton rédactionnel calme, respectueux, fonctionnel et non institutionnel.

## 3. Feuille de route priorisée

### Phase 0 — Sécuriser le socle (critique)

- Sauvegarder Supabase et vérifier la possibilité de restauration.
- Vérifier les variables d'environnement Vercel et GitHub Actions sans exposer leurs valeurs.
- Vérifier que seules les clés publishable/anon sont accessibles côté navigateur.
- Exécuter les scénarios RLS sur deux assemblées de test et les rôles représentatifs.
- Documenter le statut MFA et décider si elle est requise pour les rôles privilégiés.

Critère de sortie : inscription, connexion, accès multi-rôles, cloisonnement inter-assemblées et déploiement vérifiés sur un environnement de test.

### Phase 1 — Identité de marque (haute)

- Unifier « Mon Assemblée » dans le titre, le manifeste, les écrans, les messages, les icônes et les métadonnées.
- Créer un logo original et ses déclinaisons PWA standard et maskable.
- Définir couleurs, espacements, boutons, cartes, formulaires et états dans des variables CSS communes.
- Revoir l'écran d'accueil et le tableau de bord pour rendre les actions prioritaires visibles.
- Ajouter une page À propos présentant le périmètre et le caractère indépendant du produit.

Critère de sortie : identité homogène sur mobile, ordinateur, écran d'installation et écran de connexion.

### Phase 2 — Expérience utilisateur et accessibilité

- Simplifier la navigation par rôle.
- Améliorer validation des formulaires, messages d'erreur et confirmation des actions destructrices.
- Ajouter recherche, filtres et vues adaptées aux grands registres.
- Vérifier contraste, zones tactiles, navigation clavier et libellés accessibles.
- Tester sur petits écrans Android et connexions lentes.

### Phase 3 — Offline et synchronisation

- Établir une matrice par module : local, distant, synchronisé, disponible hors ligne.
- Ajouter une file d'attente avec états en attente, synchronisé et échec.
- Détecter les conflits au lieu d'écraser silencieusement les données.
- Afficher la dernière synchronisation et l'état réseau.
- Versionner le cache du service worker à chaque livraison et prévoir une migration locale.

### Phase 4 — Architecture et qualité

- Extraire progressivement CSS, composants et logique métier de index.html vers des fichiers dédiés, sans changer tout le comportement d'un seul coup.
- Ajouter des tests automatisés pour les fonctions critiques et les parcours d'authentification.
- Ajouter build et vérifications statiques dans GitHub Actions.
- Maintenir les migrations SQL versionnées, relues et testées avant déploiement.
- Documenter installation, administration et récupération.

### Phase 5 — Fonctions différenciantes

- Tableau de bord hebdomadaire avec échéances et affectations à confirmer.
- Historique des affectations pour répartir les responsabilités de façon équilibrée.
- Export PDF/Excel des vues autorisées.
- Notifications configurables, sans divulguer de données privées.
- Internationalisation structurée : français d'abord, puis anglais et kiswahili si le besoin est confirmé.

## 4. Règles de conduite

- Travailler sur une branche dédiée et ouvrir une Pull Request vers main.
- Ne jamais remplacer l'application par un prototype.
- Ne jamais supprimer ou renommer une table, colonne, clé locale ou fonction sans plan de migration et compatibilité.
- Ne jamais ajouter une clé Supabase secrète au code client.
- Ne jamais lancer une migration de production sans sauvegarde et test préalable.
- Pour chaque étape : documenter fichiers modifiés, tests, risques et retour arrière.

## 5. Première tranche réalisée sur la branche de modernisation

La première tranche de code a été appliquée sur la branche `modernisation/identite-produit`, sans modification des tables, migrations SQL, données Supabase ni logique métier.

- Harmonisation du titre HTML, du nom de l'application, des libellés de marque et du titre de la page d'accueil.
- Nouvelle couche visuelle premium : bleu nuit, accent champagne, surfaces plus douces, cartes et navigation affinées, focus clavier visible.
- Création de deux icônes SVG originales, standard et maskable.
- Mise à jour du manifeste PWA et de la couleur de thème.
- Versionnement du cache service worker et limitation du nettoyage, de la lecture et de l'écriture du cache au périmètre de cette application, afin d'éviter d'interférer avec d'autres applications hébergées sur le même domaine.
- Ajout d'un workflow GitHub Actions de validation du JavaScript, du build statique avec configuration Supabase fictive et des ressources PWA générées.

### Première amélioration UX — état du réseau

Une indication accessible de l'état de la connexion Internet est désormais affichée dans l'en-tête :
- « Réseau disponible » lorsque le navigateur signale une connexion ;
- « Hors ligne » lorsque l'événement offline est détecté ;
- mise à jour automatique au retour de la connexion ;
- libellé accessible via `role="status"` et `aria-live="polite"`.

Cette indication décrit uniquement l'état réseau du navigateur. Elle ne prétend pas que les données sont synchronisées avec Supabase : la synchronisation doit être vérifiée séparément.

### Deuxième amélioration UX — authentification et transparence hors ligne

L'écran d'authentification fournit maintenant un retour d'état plus clair :
- les boutons de connexion et de création de compte passent en état occupé pendant la requête ;
- les soumissions répétées sont bloquées tant que la requête est en cours ;
- les erreurs réseau inattendues sont affichées sans laisser l'utilisateur sans retour ;
- les messages sont annoncés aux technologies d'assistance via les attributs ARIA.

Le pied de navigation latéral ne revendique plus un fonctionnement « 100 % hors ligne ». Il indique désormais que les données locales sont disponibles. Cette formulation est volontairement plus prudente : plusieurs opérations restent dépendantes de Supabase et les modules locaux ne sont pas tous synchronisés.

Aucune table, migration, donnée Supabase, clé ou donnée de stockage local n'a été modifiée.

### Validation restant à effectuer

Le workflow doit s'exécuter sur la Pull Request. Il faut ensuite vérifier le rendu réel sur Vercel Preview et Android, notamment l'installation PWA, l'écran de connexion, le mode sombre et les parcours des différents rôles. Aucun test visuel sur appareil ni test de bout en bout connecté à Supabase n'est déclaré comme réalisé à ce stade.

La refonte des modules, l'amélioration des parcours métier et la migration des données locales restent des étapes distinctes, à réaliser après validation de cette tranche.

## 6. Tranche UX — espaces fonctionnels et navigation

Branche : `modernisation/espaces-fonctionnels-v1`.

- La page d'accueil présente les espaces fonctionnels comme des destinations de travail, avec un libellé plus explicite.
- Les cartes d'espace disposent d'une hauteur minimale et d'une meilleure hiérarchie pour faciliter l'activation tactile sur téléphone.
- Les styles de focus clavier sont renforcés pour les cartes et les commandes de navigation.
- La navigation expose désormais la page active avec `aria-current="page"`, en complément de l'état visuel.
- Les espacements et badges des cartes sont adaptés aux très petits écrans.
- Le tableau de bord ne prétend plus que l'application est « hors ligne actif » ni que toutes les données restent sur l'appareil. Le texte décrit désormais une vue d'ensemble de coordination. La disponibilité réelle des fonctions dépend toujours du module et de la synchronisation.

Cette tranche ne modifie ni les règles métier, ni les structures de données, ni les tables/migrations Supabase, ni les clés de stockage local.

### Contrôles à effectuer

- Vérifier visuellement les espaces Accueil, Mon espace, Vie chrétienne, COBE, Secrétariat et Service sur Android et ordinateur.
- Vérifier l'accès aux cartes par clavier et la présence de `aria-current` sur la destination active.
- Exécuter le workflow GitHub Actions et contrôler le résultat avant toute fusion.
- Tester les parcours de chaque rôle avec des comptes de test ; aucune validation réelle des droits métier n'est revendiquée par cette tranche.

## 7. Tranche fonctionnelle — suivi des échéances

Branche : `modernisation/suivi-echeances-v2`.

- Ajout d'un indicateur « En retard » pour les tâches du COBE dont l'échéance est dépassée et qui ne sont pas terminées.
- Ajout du repère « À faire aujourd'hui » lorsque l'échéance correspond à la date locale du jour.
- Application du même repère aux suivis administratifs du Secrétariat et aux retours de territoires du Responsable de Service.
- Les éléments terminés ne sont pas signalés comme en retard.
- La comparaison se fait sur les dates locales, sans conversion UTC, afin d'éviter un décalage de jour selon le fuseau horaire.

Aucune donnée, date, règle de statut, table Supabase, migration ou clé de stockage n'est modifiée. Les indicateurs sont calculés à l'affichage à partir des échéances déjà enregistrées.

### Contrôles à effectuer

- Vérifier les échéances passées, du jour et futures sur un appareil Android.
- Vérifier qu'un élément terminé ne porte plus de badge d'alerte.
- Vérifier les données historiques contenant une date vide ou non standard.
- Exécuter le workflow de validation avant fusion.

## 8. Tranche fonctionnelle — historique des attributions VCM

Branche : `modernisation/historique-attributions-vcm`.

- Dans l'espace Vie chrétienne et ministère, chaque attribution affiche un repère lorsqu'un même membre a déjà reçu une partie de la même catégorie dans une autre semaine programmée.
- Le repère indique le nombre d'autres semaines concernées.
- L'information est indicative et non bloquante : le coordinateur conserve la décision finale.
- Le calcul utilise les programmes hebdomadaires déjà présents en mémoire ; aucune nouvelle table, colonne, clé locale ou donnée historique n'est créée.
- Les semaines sans attribution correspondante ne produisent pas de message supplémentaire, afin de garder l'interface lisible.

### Contrôles à effectuer

- Vérifier un membre attribué dans une autre semaine et un membre sans antécédent.
- Vérifier plusieurs semaines, plusieurs catégories et les semaines sans parties.
- Vérifier le rendu sur Android et ordinateur.
- Exécuter les validations automatiques avant fusion.

## 9. Tranche fonctionnelle — suivi VCM et calendrier des discours publics

- Ajout d’une synthèse VCM par membre : total des parties attribuées, parties confirmées, en attente, catégories et semaines récentes. La synthèse est calculée à l’affichage depuis les programmes hebdomadaires existants.
- Remplacement du filtre mois/année du programme des discours publics par un calendrier mensuel réel, avec navigation mois précédent/suivant, grille du lundi au dimanche, repérage de la date du jour et ajout depuis une date.
- Les programmes historiques sans date précise restent visibles dans une zone dédiée pour permettre leur complétion ; aucune entrée n’est supprimée.
- Les champs date, année, mois et week-end du formulaire existant ainsi que la structure des enregistrements sont conservés. Aucune table, migration, clé localStorage ou règle de permission n’est modifiée.

### Contrôles à effectuer

- Vérifier les membres avec plusieurs attributions, les membres sans attribution, les statuts confirmés/en attente et les semaines sans parties.
- Vérifier le calendrier sur des mois de 28, 29, 30 et 31 jours, les changements d’année, l’ajout depuis une date et la modification des programmes.
- Vérifier les programmes historiques sans date, l’affichage Android et le thème sombre.
- Les validations automatisées doivent réussir ; une vérification visuelle sur Android reste nécessaire avant fusion.

## 10. Passage à une application Android native avec Capacitor

### Audit de l'installation web/PWA

- Le projet disposait déjà d'un manifeste, d'un service worker et d'un bouton utilisant `beforeinstallprompt`.
- Le bouton ne proposait aucune instruction de secours lorsque le navigateur ne déclenchait pas `beforeinstallprompt`.
- La détection d'une application déjà installée était absente.
- Le manifeste et le service worker ne généraient pas, à eux seuls, de paquet Android natif.

### Fondation Android ajoutée

- Capacitor 9 enveloppe les ressources web compilées localement dans une application Android installable.
- L'interface existante reste la source de vérité ; aucun remplacement des écrans, du modèle de données ou de Supabase.
- Pont natif préparé pour la barre d'état et l'écran de démarrage Android.
- Les ressources web sont copiées dans `www/` et synchronisées dans le projet Android généré au build.
- Le workflow GitHub Actions produit un APK debug téléchargeable comme artefact.
- La PWA demeure disponible sur le web ; son service worker ne s'enregistre pas dans l'APK natif.

### Installation et limites

Le bouton PWA détecte maintenant le mode installé, traite l'événement d'installation et affiche des instructions adaptées sur Android/iOS lorsque le navigateur ne propose pas de dialogue automatique. L'installation native Android se fait à partir de l'APK généré par GitHub Actions, et non depuis le bouton PWA.

L'APK debug n'est pas une version Play Store signée. La publication publique exige une clé de signature Android privée, des tests sur appareils réels, une politique de confidentialité et les déclarations Google Play appropriées. Les données locales existantes et les modules non synchronisés ne deviennent pas automatiquement multi-appareils par le seul passage à Capacitor.

### Contrôles avant diffusion

- Générer et installer l'APK sur Android 8+ ; tester connexion, inscription, MFA, navigation, formulaires, clavier et liens externes.
- Vérifier que Supabase Auth conserve la session après fermeture/réouverture et que RLS continue d'isoler les assemblées.
- Vérifier les fonctions hors ligne ; ne pas présenter les opérations Supabase comme disponibles sans réseau.
- Contrôler la barre d'état, l'écran de démarrage, le bouton Retour Android et les tailles d'écran.
- Produire ensuite un APK/AAB release signé via secrets dédiés, après validation fonctionnelle.
