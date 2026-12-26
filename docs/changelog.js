const REPO_URL = "https://github.com/TMaume/Recon-Bolt-Revived";

const UI_STRINGS = {
  en: {
    nav_home: "Home",
    nav_features: "Features",
    nav_builds: "Builds",
    nav_install: "Install",
    nav_screenshots: "Screenshots",
    nav_faq: "FAQ",
    nav_changelog: "Changelog",
    cl_back: "← Back to Home",
    cl_kicker: "Release History",
    cl_title: "Full Changelog",
    cl_subtitle: "Every update since the revival of Recon Bolt for iOS — audited from all commits across 14 releases and organized by category.",
    cl_stat_releases: "Releases",
    cl_stat_commits: "Commits",
    cl_stat_changes: "Categorized Changes",
    cl_stat_span: "Active Revival",
    cl_search_placeholder: "Search changes (e.g. widgets, icons, warmup, XMPP, Spanish)...",
    cl_collapse_all: "Collapse All",
    cl_expand_all: "Expand All",
    cl_all: "All",
    cl_latest: "Latest",
    cl_launch: "Revival Launch",
    cl_commits_suffix: "commits",
    cl_changes_suffix: "changes",
    cl_view_release: "GitHub Release",
    cl_empty: "No changelog entries match your current filter.",
    cl_reset: "Reset Filters",
    cl_showing: (shownChanges, shownReleases) => `Showing ${shownChanges} changes across ${shownReleases} release${shownReleases === 1 ? "" : "s"}`,
    footer_copy: "Recon Bolt Revived — MIT License · © 2025–2026 TMaume",
    footer_license: "License",
    footer_contact: "Contact",
    legal_riot: "Recon Bolt Revived is not endorsed by Riot Games and does not reflect the views or opinions of Riot Games or anyone officially involved in producing or managing Riot Games properties. Riot Games and all associated properties are trademarks or registered trademarks of Riot Games, Inc.",
    legal_notice_title: "Legal Notice:",
    legal_notice_body: "Non-commercial open-source project published by TMaume (contact via GitHub Issues). Hosted by GitHub Pages — GitHub, Inc., 88 Colin P Kelly Jr St, San Francisco, CA 94107, USA.",
    legal_privacy_title: "Privacy & Cookies:",
    legal_privacy_body: "This website uses zero cookies, zero analytics, and zero trackers. It only fetches release data and assets from GitHub (api.github.com, raw.githubusercontent.com) and loads fonts from Google Fonts (fonts.googleapis.com, which may receive your IP address). The iOS app collects no data on external servers."
  },
  fr: {
    nav_home: "Accueil",
    nav_features: "Fonctionnalités",
    nav_builds: "Versions",
    nav_install: "Installation",
    nav_screenshots: "Captures",
    nav_faq: "FAQ",
    nav_changelog: "Changelog",
    cl_back: "← Retour à l'accueil",
    cl_kicker: "Historique des versions",
    cl_title: "Changelog complet",
    cl_subtitle: "Chaque mise à jour depuis la reprise de Recon Bolt sur iOS — audité depuis l'ensemble des commits sur 14 versions et classé par catégorie.",
    cl_stat_releases: "Versions",
    cl_stat_commits: "Commits",
    cl_stat_changes: "Changements classés",
    cl_stat_span: "Reprise active",
    cl_search_placeholder: "Rechercher un changement (ex. widgets, icônes, warmup, XMPP, espagnol)...",
    cl_collapse_all: "Tout réduire",
    cl_expand_all: "Tout déplier",
    cl_all: "Tout",
    cl_latest: "Dernière",
    cl_launch: "Lancement Revived",
    cl_commits_suffix: "commits",
    cl_changes_suffix: "changements",
    cl_view_release: "Release GitHub",
    cl_empty: "Aucune entrée du changelog ne correspond à votre filtre.",
    cl_reset: "Réinitialiser les filtres",
    cl_showing: (shownChanges, shownReleases) => `${shownChanges} changement${shownChanges > 1 ? "s" : ""} affiché${shownChanges > 1 ? "s" : ""} sur ${shownReleases} version${shownReleases > 1 ? "s" : ""}`,
    footer_copy: "Recon Bolt Revived — Licence MIT · © 2025–2026 TMaume",
    footer_license: "Licence",
    footer_contact: "Contact",
    legal_riot: "Recon Bolt Revived n'est pas approuvé par Riot Games et ne reflète pas les opinions de Riot Games ou de toute personne impliquée officiellement dans la production ou la gestion des propriétés de Riot Games. Riot Games et toutes les propriétés associées sont des marques commerciales ou déposées de Riot Games, Inc.",
    legal_notice_title: "Mentions légales :",
    legal_notice_body: "Projet open-source non commercial édité par TMaume (contact via GitHub Issues). Hébergé par GitHub Pages — GitHub, Inc., 88 Colin P Kelly Jr St, San Francisco, CA 94107, États-Unis.",
    legal_privacy_title: "Confidentialité & cookies :",
    legal_privacy_body: "Ce site n'utilise aucun cookie, aucun outil d'analyse et aucun traceur. Il charge uniquement les informations et ressources depuis GitHub (api.github.com, raw.githubusercontent.com) et les polices depuis Google Fonts (fonts.googleapis.com, susceptible de recevoir votre adresse IP). L'application iOS ne collecte aucune donnée sur des serveurs externes."
  }
};

const CATEGORIES = [
  { id: "feat", en: "New Features", fr: "Nouveautés", badgeEn: "NEW", badgeFr: "NOUVEAU" },
  { id: "ui", en: "UI & Icons", fr: "Interface & Icônes", badgeEn: "UI", badgeFr: "UI" },
  { id: "perf", en: "Performance & Size", fr: "Performance & Taille", badgeEn: "PERF", badgeFr: "PERF" },
  { id: "l10n", en: "Localization", fr: "Traductions", badgeEn: "L10N", badgeFr: "LANGUES" },
  { id: "fix", en: "Fixes & Stability", fr: "Correctifs & Stabilité", badgeEn: "FIX", badgeFr: "FIX" },
  { id: "docs", en: "Website & Ecosystem", fr: "Site & Écosystème", badgeEn: "WEB", badgeFr: "WEB" }
];

const RELEASES = [
  {
    version: "v2.7.1",
    dateEn: "Dec 26, 2026",
    dateFr: "26 déc. 2026",
    commits: 76,
    badge: "latest",
    title: {
      en: "Faster Cold Start, Auto Scout, Name History, Studio V2 & Zero-Lag Stats",
      fr: "Démarrage rapide, Auto Scout, Historique noms, Studio V2 & Stats fluides"
    },
    summary: {
      en: "Major performance, UI Overhaul, and reliability update introducing instant cold-start skeletons, opt-in Auto Scout for Live Matches, multi-account Name History, App Icon Studio V2, a Top-3 Radiant podium, and zero-lag Stats & Leaderboard scrolling.",
      fr: "Mise à jour majeure de performance, d'interface et de fiabilité : squelettes de démarrage instantanés, Auto Scout Live optionnel, historique des noms multi-comptes, App Icon Studio V2, podium Top 3 Radiant et défilement fluide des Stats & du Classement."
    },
    groups: {
      feat: [
        { en: "Added opt-in Auto Scout for Live Matches (enabled in Settings) with per-match session caching.", fr: "Ajout de l'Auto Scout optionnel en match Live (activable dans les Réglages) avec cache par session." },
        { en: "Expanded Name History to track friends and party members across all connected accounts.", fr: "Extension de l'historique des noms pour suivre les amis et membres du groupe sur tous vos comptes connectés." },
        { en: "Added Top-3 Radiant podium to Leaderboard and direct Queue switcher & Party Code controls at the top of the Party card.", fr: "Ajout du podium Top 3 Radiant dans le Classement et accès direct à la File et au Code de groupe en haut de la carte." },
        { en: "Hoisted incoming Friend Requests above the roster with quick status filters (In Game / Online / Requests).", fr: "Remontée des demandes d'amis reçues au-dessus de la liste avec filtres rapides (En jeu / En ligne / Demandes)." },
        { en: "Added tap-to-zoom skin previews, compact Map Ranks picker sheet, and native Liquid Glass support prompt.", fr: "Ajout du zoom sur les aperçus de skins, sélecteur compact des rangs par carte et fenêtre de soutien GitHub/Discord." },
        { en: "Added new hidden secret app icons (no spoilers!) and the v2.7.1 Release Share Card.", fr: "Ajout de nouvelles icônes secrètes cachées (sans spoilers !) et de la carte de release v2.7.1." }
      ],
      ui: [
        { en: "Redesigned the app icon picker into App Icon Studio V2 with lazy rendering and instant search.", fr: "Refonte du sélecteur d'icônes en App Icon Studio V2 avec chargement paresseux et recherche instantanée." },
        { en: "Unified Match Economy diverging bars and round selector into a single synchronized horizontal timeline.", fr: "Synchronisation des barres d'économie de match et du sélecteur de manche dans une seule ligne de temps horizontale." },
        { en: "Grouped Notification Settings toggles into two compact cards for half the vertical scrolling.", fr: "Regroupement des réglages de Notifications en deux cartes compactes pour diviser la hauteur par deux." },
        { en: "Aligned Career Summary, Ranked Analysis, Stats charts, and Shared Matches with the design system.", fr: "Harmonisation du Résumé de carrière, de l'Analyse classée, des graphiques Stats et des Matchs partagés." }
      ],
      perf: [
        { en: "Much faster cold start with scoped initial-tab hydration, idle preload cache, binary plist asset storage, and tailored screen skeletons with smooth crossfades.", fr: "Démarrage à froid accéléré (hydratation ciblée du premier onglet, cache de préchargement, stockage binaire des assets et squelettes avec fondu enchaîné)." },
        { en: "Eliminated scroll lag across Leaderboard, K/D Ratio, Win Rate, Playtime, Hit Distribution, Ranked Analysis, Economy, and Heatmaps with flattened grouped rows.", fr: "Élimination du lag de défilement dans le Classement, K/D, Taux de victoire, Temps de jeu, Zones de tir, Analyse classée, Économie et Heatmaps." },
        { en: "Fixed Leaderboard infinite scroll pagination so the next 100 players load automatically without stutter.", fr: "Correction de la pagination infinie du Classement : les 100 joueurs suivants se chargent automatiquement sans saccade." },
        { en: "API optimizations: bisected SUBJECT_FETCH_ERROR batches with unfetchable caching, off-main Name History search, and split Loadout/Inventory caches.", fr: "Optimisations API : bissection des lots SUBJECT_FETCH_ERROR avec mise en cache, recherche d'historique hors thread principal et caches Loadout/Inventaire séparés." }
      ],
      l10n: [
        { en: "Added complete French (fr), Spanish (es), and Latin American Spanish (es-419) translations for all new UI overhaul and feature strings.", fr: "Ajout des traductions complètes en français (fr), espagnol (es) et espagnol latino-américain (es-419) pour toutes les nouveautés." }
      ],
      fix: [
        { en: "Fixed accent color change bug so theme accents apply live without reloading the root view.", fr: "Correction du changement de couleur d'accentuation : s'applique désormais en direct sans recharger la vue racine." },
        { en: "Added pan support to zoomed image lightboxes and moved the video player to a non-colliding full-screen cover.", fr: "Ajout du déplacement (pan) dans la visionneuse d'images zoomées et lecteur vidéo plein écran sans chevauchement des contrôles." },
        { en: "Required confirmation before deleting folders in Storage Management and fixed total match storage calculation.", fr: "Confirmation requise avant la suppression de dossiers dans le Stockage et correction du calcul total des matchs." },
        { en: "Guarded Riot Cloud crosshair writes while VALORANT is running, fixed Wrapped tab-switch crashes, and prevented extra row spacing on Stats grouped sections.", fr: "Protection des écritures de viseurs Riot Cloud quand VALORANT tourne, correction des crashs Wrapped et espacement corrigé dans les sections Stats." }
      ]
    }
  },
  {
    version: "v2.7",
    dateEn: "Dec 23, 2026",
    dateFr: "23 déc. 2026",
    commits: 63,
    title: {
      en: "Head-to-Head, Warmup Routine, Full FR/ES & 10× Smaller IPAs",
      fr: "Head-to-Head, Warmup Routine, FR/ES complets & IPA 10× plus légers"
    },
    summary: {
      en: "Major feature, localization, icon, and optimization release cutting IPA sizes by nearly 10× while adding opponent comparison, warmup tracking, full French & Spanish parity, peak Rank icons, and Secret Codes.",
      fr: "Mise à jour majeure alliant nouvelles fonctionnalités, traductions complètes, nouvelles icônes et optimisation massive réduisant la taille des IPA de près de 10×."
    },
    groups: {
      feat: [
        { en: "Head-to-Head comparator with selectable match count, Career button, and opponent picker sheet.", fr: "Comparateur Head-to-Head avec sélecteur du nombre de matchs, bouton dans Carrière et sélection d'adversaire." },
        { en: "Warmup Routine checklist with pre-game session coach correlation.", fr: "Checklist Warmup Routine avec corrélation de performance pré-match." },
        { en: "Secret Codes system in Settings to unlock hidden app icons via remote verification, with an unlock popup and a re-lock option in System Settings.", fr: "Système de codes secrets dans les Réglages pour débloquer des icônes cachées (vérification à distance), avec popup de déblocage et option de reverrouillage." },
        { en: "Peak Rank app icons (Iron to Radiant) automatically unlocked from any connected account's peak rank.", fr: "Icônes d'app de Rang (Fer à Radiant) débloquées automatiquement selon le rang max de vos comptes connectés." },
        { en: "Added v2.7 Release Share Card with Reveal & Damascus icon showcase.", fr: "Ajout de la carte de partage de release v2.7 avec vitrine des icônes Reveal et Damascus." }
      ],
      ui: [
        { en: "Made Reveal the new default app icon and introduced the Damascus app icon alongside collapsible versioned icon picker sections.", fr: "Reveal devient l'icône par défaut, arrivée de l'icône Damascus et sections pliables par version dans le sélecteur d'icônes." },
        { en: "Harmonized Light & Dark card surfaces across views for cleaner visual consistency.", fr: "Harmonisation des surfaces de cartes en modes Clair et Sombre pour plus de cohérence." },
        { en: "Adopted Dynamic Type text scaling across dense views and section headers, and modernized legacy navigation containers to iOS 16+ APIs.", fr: "Prise en charge de la mise à l'échelle du texte dans les vues denses et modernisation des vues de navigation iOS 16+." }
      ],
      perf: [
        { en: "Reduced IPA size nearly 10×: Widgets build down from ~232 MiB to 24.1 MiB, NoWidgets down from ~115 MiB to 20.1 MiB via split widget core, deduplicated assets, stripped release binaries, and DEFLATE-9 packaging.", fr: "Taille des IPA divisée par près de 10 : Widgets passe de ~232 MiB à 24,1 MiB et NoWidgets de ~115 MiB à 20,1 MiB (séparation du cœur widgets, déduplication des assets, binaires strippés et compression DEFLATE-9)." },
        { en: "Resized app icon previews, optimized bundled PNGs, and removed duplicate SpringBoard icons and orphan asset files.", fr: "Redimensionnement des aperçus d'icônes, optimisation des PNG embarqués et suppression des icônes dupliquées et fichiers orphelins." },
        { en: "Faster cold start with parallel disk I/O, preserved match cache, deferred boot work, and instant cached Store & Live tabs.", fr: "Démarrage à froid accéléré (I/O disque parallèle, cache de matchs préservé) et affichage instantané en cache des onglets Boutique et Live." },
        { en: "Smoother 120 Hz scrolling by isolating view invalidations, optimizing GPU cell passes, offloading heavy analytics & share card builds, and caching Career/Leaderboard/Store Radar data.", fr: "Défilement 120 Hz plus fluide grâce à l'isolation des rafraîchissements, au déchargement des calculs lourds et à la mise en cache Carrière/Classement/Radar." }
      ],
      l10n: [
        { en: "Completed full French (fr), Spanish (es), and Latin American Spanish (es-419) translations using official Valorant terminology.", fr: "Traductions complètes en français (fr), espagnol (es) et espagnol latino-américain (es-419) avec la terminologie officielle Valorant." },
        { en: "Extracted all missing base English strings and made models, widget core, Live, Match Details, Stats, Reference, Settings, and Bookmarks views localizable.", fr: "Extraction de toutes les chaînes anglaises manquantes et localisation complète des modèles, widgets, Live, Détails de match, Stats, Référence, Réglages et Favoris." },
        { en: "Bundled all 24 .lproj localization tables at the app root and inside the widget extension for xtool builds, and repaired format specifiers.", fr: "Intégration des 24 dossiers de langue (.lproj) à la racine de l'app et dans les widgets pour les builds xtool, et correction des formats de chaînes." }
      ],
      fix: [
        { en: "Enforced <30 MB widget memory budget and coordinated App Group shared storage.", fr: "Respect du budget mémoire <30 Mo pour les widgets et coordination du stockage App Group." },
        { en: "Hardened live XMPP connection with keep-alive pings, network reachability monitoring, and account-switch isolation.", fr: "Fiabilisation de la connexion live XMPP (pings keep-alive, suivi réseau et isolation lors du changement de compte)." },
        { en: "Unified client registry, purged Keychain credentials on account removal, hardened 2FA/Keychain handling, and fixed login cancel/loading states.", fr: "Unification du registre client, purge du Trousseau à la suppression d'un compte, durcissement 2FA et correction de l'annulation de connexion." },
        { en: "Hardened background notification refresh cancellation and per-account state, set network timeouts, and clamped widget retry delays.", fr: "Sécurisation des notifications en arrière-plan par compte, timeouts réseau et limitation des délais de réessai des widgets." },
        { en: "Eliminated remaining concurrency warnings and refined v2.7 release card layout to fit Instagram Story safe zones cleanly.", fr: "Élimination des warnings de concurrence et ajustement de la carte de release v2.7 aux zones sûres Instagram Story." }
      ],
      docs: [
        { en: "Bundled local WebP assets on the official website, added social OpenGraph metadata, Reveal Default badge, updated GitHub banner & badges, and marked v2.7 as officially released.", fr: "Assets WebP locaux sur le site officiel, métadonnées sociales OpenGraph, badge Reveal par défaut, bannière GitHub mise à jour et passage officiel en v2.7." }
      ]
    }
  },
  {
    version: "v2.6.1",
    dateEn: "Dec 21, 2026",
    dateFr: "21 déc. 2026",
    commits: 59,
    title: {
      en: "Hub Overhaul, Pregame Enemies, Website & Stability",
      fr: "Refonte du Hub, ennemis en pré-game, site web & stabilité"
    },
    summary: {
      en: "Major polish, reliability, and performance release adding pregame enemy loadouts, Night Market in Multi-Account Store Radar, a redesigned Hub, smooth agent gradients, skeleton loaders, and the official GitHub Pages website.",
      fr: "Mise à jour majeure de finition, stabilité et performances avec les ennemis en pré-game, le Marché Nocturne dans le Radar multi-comptes, un Hub repensé, des dégradés d'agents fluides et le site officiel."
    },
    groups: {
      feat: [
        { en: "Pregame enemy loadouts in Live Agent Select with Incognito badges for players hiding their names.", fr: "Affichage des loadouts ennemis en Sélection d'agent avec badges Incognito pour les noms masqués." },
        { en: "Included Night Market offers inside Multi-Account Store Radar.", fr: "Intégration des offres du Marché Nocturne dans le Radar Boutique multi-comptes." },
        { en: "Added direct Website and Star on GitHub buttons inside Settings, plus the v2.6.1 Release Share Card.", fr: "Ajout des liens Site web et Star sur GitHub dans les Réglages, ainsi que la carte de release v2.6.1." }
      ],
      ui: [
        { en: "Reorganized Hub into clearer sections (Encyclopedia, Stats & Career, Store & Collection, Tools, and collapsible Archives) with crisp high-contrast semantic tints.", fr: "Réorganisation du Hub en sections claires (Encyclopédie, Stats & Carrière, Boutique & Collection, Outils, Archives) avec contrastes renforcés." },
        { en: "Smooth OKLCH agent gradient interpolation with eased color stops.", fr: "Interpolation fluide des dégradés d'agents en espace couleur OKLCH." },
        { en: "Added redacted skeleton loading placeholders across Live Match, Line-Ups, Crosshairs, Leaderboard, and Multi-Account Store Radar.", fr: "Ajout de squelettes de chargement dans Live Match, Line-Ups, Réticules, Classement et Radar multi-comptes." },
        { en: "Moved Act Wrapped tile to the end of Career and cleaned up its badge.", fr: "Déplacement de la tuile Act Wrapped en fin de Carrière et nettoyage de son badge." }
      ],
      perf: [
        { en: "Added search debouncing across heavy searchable lists and weapon skin search.", fr: "Ajout du debounce de recherche dans les listes longues et la recherche de skins d'armes." },
        { en: "Parallelized missing match detail fetches for widgets and replaced nested lazy grids in Hub with clip-free gradients.", fr: "Parallélisation des chargements de matchs pour les widgets et optimisation des grilles du Hub." }
      ],
      l10n: [
        { en: "Synced English Crowdin source and French localization keys to achieve full 512/512 FR & EN parity.", fr: "Synchronisation des clés EN/FR pour atteindre une parité complète 512/512." }
      ],
      fix: [
        { en: "Isolated tab state and guarded stale client reloads when switching accounts.", fr: "Isolation de l'état des onglets et protection contre les rechargements obsolètes lors du changement de compte." },
        { en: "Eliminated production crash paths, tightened concurrency safety, unified logging, and added unit tests for backup, shop history, clustering, veto, and analytics.", fr: "Suppression des points de crash potentiels, durcissement de la concurrence, journalisation unifiée et ajout de tests unitaires." },
        { en: "Fixed duplicate Kingdom Credits balance in the accessory store footer and teammate name resolution in the Squad Synergy widget.", fr: "Correction du double affichage des Crédits Kingdom en boutique et de la résolution des pseudos dans le widget Synergie d'escouade." }
      ],
      docs: [
        { en: "Launched the interactive GitHub Pages landing page with setup recommender wizard, iloader/SideStore/LiveContainer/TrollStore/Sideloadly guides, icon showcase, legal notices, and privacy policy.", fr: "Lancement du site officiel GitHub Pages avec assistant de choix d'IPA, guides d'installation complets, vitrine d'icônes, mentions légales et politique de confidentialité." },
        { en: "Added Contributor Covenant Code of Conduct and upgraded AltStore/SideStore source.json metadata.", fr: "Ajout du Code de conduite et enrichissement des métadonnées source.json pour AltStore/SideStore." }
      ]
    }
  },
  {
    version: "v2.6",
    dateEn: "Dec 15, 2026",
    dateFr: "15 déc. 2026",
    commits: 49,
    title: {
      en: "Act Wrapped, Heat Maps, Interactive Line-Ups & Desk Mode",
      fr: "Act Wrapped, Cartes de chaleur, Line-Ups interactifs & Mode Bureau"
    },
    summary: {
      en: "Massive feature milestone introducing the 9-chapter Act Wrapped, per-map Kill/Death Heat Maps, Interactive Line-Ups Map, Landscape Desk Companion, Tactical Coach, Draft Coach, Team Comp Builder, and Tactical app icons.",
      fr: "Mise à jour majeure ajoutant Act Wrapped en 9 chapitres, les Cartes de chaleur par carte, la carte interactive des Line-Ups, le Mode Bureau paysage, les coachs tactiques et les icônes Tactiques."
    },
    groups: {
      feat: [
        { en: "Overhauled Act Wrapped into 9 interactive chapters (chronotype, stamina, gunplay & body map, spatial heatmaps, economy & clutches, RR timeline, squad/nemesis, Recon Archive, quizzes) with Hype/Roast tones, multi-account merge, and 9:16 share cards.", fr: "Refonte d'Act Wrapped en 9 chapitres interactifs (chronotype, mécanique, cartes de chaleur, économie, clutchs, courbe RR, escouade, quiz) avec modes Hype/Roast, fusion multi-comptes et cartes 9:16." },
        { en: "Per-map Kill & Death Heat Maps inside the Stats tab and Act Wrapped showing hotspot and cemetery callout zones.", fr: "Cartes de chaleur Kills & Morts par carte dans l'onglet Stats et Act Wrapped." },
        { en: "Interactive Line-Ups Map powered by tricks.gg with zoomable tactical minimaps, dynamic spot clustering, and direct video previews.", fr: "Carte interactive des Line-Ups (tricks.gg) avec minimaps zoomables, regroupement dynamique des spots et aperçus vidéo." },
        { en: "Landscape Desk Companion 2nd-screen mode for Agent Select & Live Match with team scout switcher, quick agent lock, live lineups access, and screen-awake lock.", fr: "Mode Compagnon Bureau paysage (2e écran) pour Sélection d'agent et Live Match avec scout d'équipe, verrouillage rapide et maintien d'écran allumé." },
        { en: "Pre-game Draft Coach, automated lobby scouting, post-match Tactical Coach, session fatigue/tilt detector, Team Comp Builder, and Map Veto assistant.", fr: "Draft Coach pré-match, scouting automatique du lobby, Coach Tactique post-match, détecteur de fatigue/tilt, créateur de compositions et assistant de veto de cartes." },
        { en: "Unified multi-account Career analytics, Multi-Account Store Radar, gun buddies & player cards in Collection, missing currency shortfall indicators in Store, and cloud crosshair slot deletion.", fr: "Analytiques Carrière multi-comptes unifiées, Radar Boutique multi-comptes, porte-bonheurs et cartes joueur dans Collection, calcul du manque de VP/KC et suppression de slots réticule." }
      ],
      ui: [
        { en: "Added the Tactical app icon suite: Tactical Heatmap (default), Wrapped Gold, and Radar Emerald, plus the v2.6 Release Share Card.", fr: "Ajout de la série d'icônes Tactiques : Tactical Heatmap (par défaut), Wrapped Gold et Radar Emerald, plus la carte de release v2.6." },
        { en: "Displayed live match scores directly in Live Match view and refined Desk Companion roster readability.", fr: "Affichage du score en direct dans Live Match et amélioration de la lisibilité du roster en Mode Bureau." }
      ],
      perf: [
        { en: "Preloaded Stats cache for instant tab loading and excluded Skirmish matches from Stats and Heat Maps.", fr: "Préchargement du cache Stats pour un affichage instantané et exclusion des matchs Skirmish des Stats et Cartes de chaleur." }
      ],
      fix: [
        { en: "Calibrated crosshair firing/movement error preview spacing and preserved wire format on in-game import.", fr: "Calibration de l'aperçu d'erreur de tir/mouvement des réticules et préservation du format d'import en jeu." },
        { en: "Fixed Debug stack overflow in Career hero, restored instant live phase transitions, kept party members visible during active matches, and scoped merged Act Wrapped matches accurately.", fr: "Correction d'un dépassement de pile dans Carrière, transitions Live instantanées, visibilité du groupe en match et filtrage précis d'Act Wrapped multi-comptes." }
      ]
    }
  },
  {
    version: "v2.5.2",
    dateEn: "Dec 14, 2026",
    dateFr: "14 déc. 2026",
    commits: 23,
    title: {
      en: "Collection Locker, Crosshair Compare, Smart Notifications & SQLite Search",
      fr: "Casier Collection, Comparateur de réticules, Notifications & recherche SQLite"
    },
    summary: {
      en: "Added the 120 fps Collection locker, Crosshair Comparator, smart notification controls, Lock Screen Store countdown, Siri AppIntents, GitHub update checker, and indexed SQLite crosshair search.",
      fr: "Ajout du casier Collection 120 fps, du comparateur de réticules, des notifications intelligentes, du compteur Boutique sur écran verrouillé, d'actions Siri, du vérificateur de mises à jour et de la recherche SQLite."
    },
    groups: {
      feat: [
        { en: "120 fps Hub Collection locker view showing owned skins with estimated VP value.", fr: "Vue Collection 120 fps dans le Hub affichant les skins possédés et leur valeur VP estimée." },
        { en: "Crosshair Comparator with side-by-side & overlay comparison and image export.", fr: "Comparateur de réticules côte à côte et superposé avec export d'image." },
        { en: "Smart Notifications: Quiet Hours, Battle Pass reminders, accessory store toggle, and friend online notifications.", fr: "Notifications intelligentes : Heures silencieuses, rappels Passe de combat, option accessoires et notifications d'amis." },
        { en: "Lock Screen Store reset countdown/pager widget and Rank, Shop & Crosshair Siri shortcuts.", fr: "Widget écran verrouillé de réinitialisation de la Boutique et raccourcis Siri Rang, Boutique et Réticules." },
        { en: "Store appearance badges, discreet VP budget display, wishlist sorting & total estimate, key round highlights filter bar in Match Details, and in-app GitHub release update checker.", fr: "Badges d'apparition en boutique, budget VP discret, tri/total de la liste de souhaits, filtre des rounds clés et vérificateur de mise à jour GitHub intégré." },
        { en: "Dynamic Island & Lock Screen Live Match tracking support.", fr: "Support du suivi de match en direct sur Dynamic Island et écran verrouillé." }
      ],
      perf: [
        { en: "Migrated 12k+ VCRDB crosshairs to indexed SQLite FTS5 with instant trait filters.", fr: "Migration de la base de 12 000+ réticules VCRDB vers SQLite FTS5 indexé avec filtres par caractéristiques." },
        { en: "Optimized Shop History pagination, match cell metrics caching, and loadout/contract list rendering.", fr: "Optimisation de la pagination de l'historique boutique, du cache des cellules de match et du rendu des listes." }
      ],
      l10n: [
        { en: "Added French localization for the new Collection locker and updated v2.5.2 strings.", fr: "Ajout de la traduction française pour la nouvelle vue Collection et les chaînes v2.5.2." }
      ],
      fix: [
        { en: "Handled pending purchases & remote image metadata in Store, animated round timeline interpolation, and collapsed lookup history in Bookmarks.", fr: "Gestion des achats en attente dans la Boutique, animation de la timeline de rounds et repli de l'historique de recherche." }
      ],
      docs: [
        { en: "Added GitHub Actions CI with SwiftLint & unit tests, plus automated source.json release workflow for AltStore/SideStore.", fr: "Ajout de la CI GitHub Actions (SwiftLint & tests) et mise à jour automatique de source.json à chaque release." }
      ]
    }
  },
  {
    version: "v2.5.1",
    dateEn: "Dec 9, 2026",
    dateFr: "9 déc. 2026",
    commits: 27,
    title: {
      en: "Profile Studio, Upgraded Share Cards & Split .rbbackup",
      fr: "Profile Studio, Cartes de partage améliorées & sauvegardes découpées"
    },
    summary: {
      en: "Introduced the custom Profile Studio card builder, upgraded Loadout & Profile share cards, split/batch encrypted .rbbackup support up to 1.5 GiB, and Discord link in Settings.",
      fr: "Lancement de Profile Studio, amélioration des cartes de partage, sauvegardes .rbbackup découpées jusqu'à 1,5 Go avec import par lot et ajout du lien Discord."
    },
    groups: {
      feat: [
        { en: "Profile Studio card builder (5 layouts, 7 themes, up to 16 saved cards, custom badges, agent portraits, skins & 9:16 Story export).", fr: "Créateur de cartes Profile Studio (5 mises en page, 7 thèmes, jusqu'à 16 cartes sauvegardées, badges personnalisés et export Story 9:16)." },
        { en: "Upgraded Loadout, Profile, Match, and Ranked share cards with default accent glow toggle.", fr: "Amélioration des cartes de partage Loadout, Profil, Match et Classé avec option d'éclat d'accentuation." },
        { en: "Raised encrypted .rbbackup limit to 1.5 GiB, added weekly/monthly split export, batch multi-file import, and included Profile Studio cards & saved crosshairs in backups.", fr: "Limite des sauvegardes .rbbackup portée à 1,5 Go, export découpé par semaine/mois, import multi-fichiers et inclusion des cartes Profile Studio et réticules." },
        { en: "Added Discord server link in Settings and the v2.5.1 Release Share Card.", fr: "Ajout du lien vers le serveur Discord dans les Réglages et de la carte de release v2.5.1." }
      ],
      ui: [
        { en: "Made Blueprint Blue the primary app icon and populated complete app icon sets without alpha channels.", fr: "Blueprint Blue devient l'icône principale et complétion des jeux d'icônes sans canal alpha." }
      ],
      perf: [
        { en: "Optimized backup export lists with lazy loading and preformatted period subtitles.", fr: "Optimisation des listes d'export de sauvegarde avec chargement paresseux et sous-titres préformatés." }
      ],
      fix: [
        { en: "Compacted Battle Pass & Missions Lock Screen widget countdowns to prevent clipping, fixed multi-file picker selection in Storage, and updated support email.", fr: "Compactage des comptes à rebours Passe de combat & Missions sur l'écran verrouillé, correction du sélecteur multi-fichiers et mise à jour de l'email de support." }
      ]
    }
  },
  {
    version: "v2.5",
    dateEn: "Dec 8, 2026",
    dateFr: "8 déc. 2026",
    commits: 46,
    title: {
      en: "6 New Widgets, 12k+ Crosshair Studio & Stats Overhaul",
      fr: "6 nouveaux widgets, Studio Réticules 12k+ & refonte des Stats"
    },
    summary: {
      en: "Major release introducing 6 interactive Home & Lock Screen widgets, Crosshair Studio with 12,000+ VCRDB crosshairs, Player Settings Inspector, Shop History Calendar, Live Loadout Inspector, Blueprint icons, and dual Widgets/NoWidgets IPA builds.",
      fr: "Version majeure avec 6 nouveaux widgets interactifs, le Studio Réticules (12 000+ réticules VCRDB), l'Inspecteur de paramètres joueur, le calendrier Boutique, l'inspecteur de loadout en direct et les deux variantes d'IPA."
    },
    groups: {
      feat: [
        { en: "6 new Home & Lock Screen widgets with interactive actions, offline snapshot store, deep links, iOS 18 accented rendering, and custom/synced widget accent colors.", fr: "6 nouveaux widgets Écran d'accueil & Verrouillé avec actions interactives, cache hors-ligne, liens profonds, mode accentué iOS 18 et couleur d'accentuation synchronisée." },
        { en: "Crosshair Studio with 12,000+ pro & community VCRDB crosshairs, real map background previews, per-account cache, and Player Settings Inspector.", fr: "Studio Réticules avec 12 000+ réticules pro/communauté VCRDB, aperçus sur cartes réelles et Inspecteur de paramètres joueur." },
        { en: "Live Loadout Inspector during Agent Select, Shop History Calendar & recorded bundles support, and round kill/damage breakdowns in Match Details.", fr: "Inspecteur de Loadout en Sélection d'agent, calendrier d'historique Boutique, support des packs enregistrés et détail des kills/dégâts par round." },
        { en: "Tabbed Win Rate & K/D views, grouped Hit Distribution, collapsible Playtime, Mission XP pace verdict, expanded Season Goal trajectories, and across-accounts overview card.", fr: "Vues à onglets Win Rate & K/D, répartition des tirs groupée, rythme d'XP des missions, trajectoires d'objectifs de saison et synthèse multi-comptes." },
        { en: "Concurrent disk backup loading with overhauled export/import and player picker, plus Blueprint Dark & Blueprint Blue app icons.", fr: "Chargement concurrent des sauvegardes avec refonte de l'export/import et nouvelles icônes Blueprint Dark & Blueprint Blue." }
      ],
      ui: [
        { en: "Split Hub Tools and Archives, reordered Stats breakdown cards below the Rank Rating chart, and extracted a dedicated Friend List Changes view.", fr: "Séparation Outils et Archives dans le Hub, réorganisation des cartes Stats et vue dédiée aux changements de liste d'amis." }
      ],
      perf: [
        { en: "Pinned Contracts category bar, precomputed contract caches, and disabled heavy scroll animations.", fr: "Épinglage de la barre des contrats, précalcul des caches et allègement des animations de défilement." }
      ],
      fix: [
        { en: "Polished Lock Screen widget layouts, fixed Session Recap truncation, prevented self-inviting to party by Riot ID, and fixed SMG weapon category matching.", fr: "Finition des widgets sur écran verrouillé, correction de la troncature du récap de session, blocage de l'auto-invitation en groupe et correction de la catégorie SMG." }
      ],
      docs: [
        { en: "Configured dual 1-App-ID (NoWidgets) and 2-App-ID (Widgets) IPA builds, added MIT LICENSE, AltStore/SideStore source.json, SECURITY.md, CONTRIBUTING.md, and FAQ.", fr: "Mise en place des deux builds IPA (1 App ID NoWidgets / 2 App IDs Widgets), licence MIT, source.json AltStore/SideStore, SECURITY.md, CONTRIBUTING.md et FAQ." }
      ]
    }
  },
  {
    version: "v2.4.1",
    dateEn: "Dec 3, 2026",
    dateFr: "3 déc. 2026",
    commits: 29,
    title: {
      en: "Gauntlet Ability Catalog, TDM/FFA Upgrades & Release Share Cards",
      fr: "Catalogue Gauntlet, TDM/FFA améliorés & Cartes de release"
    },
    summary: {
      en: "Added the 51-ability Gauntlet catalog, redesigned TDM & FFA Deathmatch scoreboards, live party detection & on-demand player stats, modular GitHub Release share cards, and lineup media fixes.",
      fr: "Ajout du catalogue de 51 capacités Gauntlet, refonte des tableaux TDM & FFA, détection de groupes en direct, cartes de partage de release et correctifs média pour les lineups."
    },
    groups: {
      feat: [
        { en: "51-ability Gauntlet catalog with per-round HP tracking and dedicated Gauntlet match UI.", fr: "Catalogue de 51 capacités Gauntlet avec suivi des PV par round et interface dédiée." },
        { en: "Redesigned Team Deathmatch (TDM) and Free-For-All (FFA) Deathmatch match details, performance tabs, and share cards.", fr: "Refonte des détails de match, performances et cartes de partage pour Team Deathmatch et FFA Deathmatch." },
        { en: "Live party detection badges and on-demand player stats overview in Live Match.", fr: "Badges de détection de groupes et aperçu des stats joueur à la demande en Live Match." },
        { en: "Modular GitHub Release Share Card generator with 9:16 Instagram Story format.", fr: "Générateur modulaire de cartes de partage de release GitHub au format Story Instagram 9:16." },
        { en: "On-demand featured bundle fetching, buddy sort/filter & inspector, long-press multi-format Player Card previews, Weapon Detail link in Gun Customizer, and active privacy indicators.", fr: "Chargement à la demande des packs à la une, tri/filtre des porte-bonheurs, aperçu multi-formats des cartes joueur par appui long et indicateurs de confidentialité." }
      ],
      ui: [
        { en: "Reused inventory detail views for store banners, buddies, and sprays; swapped Agents and New Agent tab order; unified terminology to Stats.", fr: "Réutilisation des vues de détail d'inventaire en boutique, inversion des onglets Agents/Nouvel Agent et harmonisation du terme Stats." }
      ],
      fix: [
        { en: "Fixed Line-Up YouTube embeds, MP4 redirects, URL encoding, and added pinch-to-zoom lineup images.", fr: "Correction des vidéos YouTube, redirections MP4 et encodage URL des Line-Ups avec zoom pincé sur les images." },
        { en: "Recorded friend name changes with scoped filtering, disabled Team MVP in solo FFA Deathmatch, fixed Gauntlet label truncation, and forced dark opaque rendering for Session Recap share cards.", fr: "Enregistrement de l'historique des pseudos d'amis, désactivation du Team MVP en FFA solo, correction de troncatures et rendu sombre opaque pour Session Recap." }
      ]
    }
  },
  {
    version: "v2.4",
    dateEn: "Dec 1, 2026",
    dateFr: "1er déc. 2026",
    commits: 33,
    title: {
      en: "UI Overhaul, Store Notifications, Ranked MMR & Group Stats",
      fr: "UI Overhaul, Notifications Boutique, MMR Classé & Stats de groupe"
    },
    summary: {
      en: "Complete app-wide UI Overhaul across all 5 tabs and subviews, plus Store & Night Market notifications, Group Performance analytics, Ranked & MMR analysis, redesigned Duel History, and Stealth Crimson default icon.",
      fr: "Refonte visuelle complète (UI Overhaul) sur l'ensemble des 5 onglets, notifications Boutique & Marché Nocturne, analytiques de groupe, analyse MMR, historique des duels repensé et icône Stealth Crimson."
    },
    groups: {
      feat: [
        { en: "Store & Night Market notifications with built-in diagnostics.", fr: "Notifications Boutique quotidienne et Marché Nocturne avec diagnostics intégrés." },
        { en: "Group Performance analytics with local caching and backup support.", fr: "Analytiques de performance en groupe avec cache local et prise en charge dans les sauvegardes." },
        { en: "Ranked & MMR Analysis, lobby overview stats, Rank & RR Impact card, lobby rank/ACS% badges in Match Details, and Win Rate agent sorting.", fr: "Analyse Classé & MMR, stats globales du lobby, carte d'impact Rang & RR, badges de rang/ACS% et tri des agents par Win Rate." },
        { en: "Redesigned Duel History screen with hit zones, engagement range, and shield badges.", fr: "Refonte de l'historique des duels avec zones d'impact, distance et badges de bouclier." },
        { en: "Collapsible friend sections, XMPP friend notes editor, and Stats + Session Recap added to Hub Progress.", fr: "Sections d'amis pliables, éditeur de notes d'amis XMPP et accès Stats + Session Recap dans le Hub." }
      ],
      ui: [
        { en: "Complete UI Overhaul across the 5-tab navigation, Career hero & broadcast match cards, Match Hero & Bento Stats, Visual Bento Hub, artwork-first encyclopedia, Store showcase, Live Mission Control, Loadout grid, Gun Customizer, and Visual Settings Hub.", fr: "UI Overhaul complet sur les 5 onglets : Carrière, cartes de match, Stats Bento, Hub visuel, encyclopédie illustrée, Boutique, Live, Loadout, personnalisation d'armes et Réglages." },
        { en: "Set Stealth Crimson as default app icon, added the Overhaul icon section, and unified design tokens & light mode contrast.", fr: "Stealth Crimson devient l'icône par défaut, ajout de la section Overhaul et unification des tokens visuels et du contraste en mode clair." }
      ],
      perf: [
        { en: "Eliminated frame stutter when switching to the Live tab.", fr: "Suppression des saccades lors du passage vers l'onglet Live." }
      ],
      fix: [
        { en: "Parsed Valorant rich-text markup in agent & item descriptions and improved detail contrast.", fr: "Interprétation du formatage riche Valorant dans les descriptions et amélioration du contraste." },
        { en: "Fixed weapon skin favorite chroma ID handling & ownership checks, resolved custom game 404 asset error, allowed direct queue switching, and fixed MatchCell/header layout bugs.", fr: "Correction des favoris de skins par chroma, erreur 404 en partie personnalisée, changement direct de file et correctifs de mise en page." }
      ]
    }
  },
  {
    version: "v2.3",
    dateEn: "Nov 26, 2026",
    dateFr: "26 nov. 2026",
    commits: 7,
    title: {
      en: "Map Ranks, 1:1 Party Menu Redesign & Custom Game Polish",
      fr: "Rangs de carte, Menu de groupe 1:1 & Parties personnalisées"
    },
    summary: {
      en: "Introduced Map Ranks analytics, a 1:1 redesigned Party Menu with server selection, party codes & practice range agent picker, and fixed custom game map selection and shop history UTC windows.",
      fr: "Ajout des Rangs de carte, refonte 1:1 du menu de groupe (serveurs, codes, champ de tir) et corrections des parties personnalisées et de l'historique Boutique."
    },
    groups: {
      feat: [
        { en: "Map Ranks analytics and dedicated UI.", fr: "Analytiques Rangs de carte et interface dédiée." },
        { en: "1:1 redesigned Party Menu with party settings, server selector, join codes, invites, and Practice Range agent selector.", fr: "Refonte 1:1 du menu de groupe avec paramètres, sélection de serveurs, codes d'invitation et choix d'agent en champ de tir." },
        { en: "Reworked Custom Game and Live Party box visuals.", fr: "Refonte visuelle des parties personnalisées et du bloc groupe en direct." }
      ],
      perf: [
        { en: "General app performance optimizations.", fr: "Optimisations générales des performances de l'application." }
      ],
      fix: [
        { en: "Fixed custom game map selector, custom game management, and toolbar styling.", fr: "Correction du sélecteur de carte en partie personnalisée et du style des barres d'outils." },
        { en: "Keyed Shop History by UTC rotation window to deduplicate overlapping daily entries, and removed blocked in-game/party XMPP chat endpoints.", fr: "Indexation de l'historique Boutique sur la fenêtre UTC pour éviter les doublons et retrait du chat en jeu bloqué par Riot." }
      ]
    }
  },
  {
    version: "v2.2",
    dateEn: "Nov 24, 2026",
    dateFr: "24 nov. 2026",
    commits: 17,
    title: {
      en: "Encrypted .rbbackup, Progress Timelines & Major Screen Redesigns",
      fr: "Sauvegardes .rbbackup, Timelines de progression & refontes majeures"
    },
    summary: {
      en: "Introduced tamper-verified .rbbackup export/import, Progress Timelines, Profile & Match share cards, friend pinning, and sweeping redesigns across Career Summary, Account Selector, Loadout Presets, Wishlist, Shop History, and Agent Mastery.",
      fr: "Arrivée des sauvegardes .rbbackup vérifiées, des Timelines de progression, des cartes de partage Profil/Match, de l'épinglage d'amis et de larges refontes d'écrans."
    },
    groups: {
      feat: [
        { en: "Modular tamper-verified .rbbackup export/import system and local accolades disk cache.", fr: "Système modulaire d'export/import .rbbackup vérifié et cache disque des distinctions." },
        { en: "Progress Timelines in Hub with persistent tracking and backup support.", fr: "Timelines de progression dans le Hub avec suivi persistant et sauvegarde." },
        { en: "Profile Share Card and redesigned opaque Match Share Card.", fr: "Carte de partage de Profil et carte de partage de Match repensée avec export opaque." },
        { en: "Friend pinning in Friends list & Chat menu (included in backups) and Account Overview screen.", fr: "Épinglage d'amis dans la liste et le chat (sauvegardé) et nouvel écran Aperçu des comptes." },
        { en: "Accolade emblems, Recent Matches list, and match summary accolades.", fr: "Emblèmes de distinctions, liste des matchs récents et distinctions dans le résumé de match." }
      ],
      ui: [
        { en: "Redesigned Career Summary (queue tabs, Total Ranks Earned, expanded rank timeline chart) and Account Selector with player cards & ranks.", fr: "Refonte du résumé de Carrière (onglets de file, rangs gagnés, graphique de rang) et du sélecteur de compte avec cartes joueur." },
        { en: "Redesigned Loadout & Favorites Presets (optional banners, pinning, Riot sync), Wishlist & Shop History (accessory tracking), skin/expression pickers, and Agent Mastery.", fr: "Refonte des préréglages de Loadout (bannières, sync Riot), Liste de souhaits & Historique Boutique, sélecteurs de skins et Maîtrise d'agents." },
        { en: "Pinned Match Details tab bar and showed map banner cleanly on Summary.", fr: "Épinglage de la barre d'onglets des Détails de match et affichage épuré de la bannière de carte." }
      ],
      fix: [
        { en: "Fixed preset banner selection (with filter/sort menu), restored team name in Agent Select, and used bundled handshake icon for Assists accolade.", fr: "Correction de la sélection de bannière de préréglage, restauration du nom d'équipe en Sélection d'agent et icône dédiée pour la distinction Assists." }
      ]
    }
  },
  {
    version: "v2.1",
    dateEn: "Nov 24, 2026",
    dateFr: "24 nov. 2026",
    commits: 10,
    title: {
      en: "Architecture, Caching & Performance Overhaul",
      fr: "Refonte architecture, cache & performances"
    },
    summary: {
      en: "Deep under-the-hood engineering pass overhauling image decoding, async JSON persistence, XMPP presence batching, fast-navigation concurrency, and native Riot player search.",
      fr: "Refonte technique en profondeur du décodage d'images, de la persistance JSON asynchrone, du regroupement XMPP, de la concurrence et de la recherche native Riot."
    },
    groups: {
      perf: [
        { en: "Overhauled ImageManager with off-main-thread decoding, 2-tier memory cache, background revalidation, and disk cache fixes.", fr: "Refonte d'ImageManager avec décodage hors thread principal, cache mémoire 2 niveaux et revalidation en arrière-plan." },
        { en: "Moved AssetCollection out of UserDefaults into async JSON persistence.", fr: "Déplacement d'AssetCollection hors de UserDefaults vers une persistance JSON asynchrone." },
        { en: "Optimized app launch, Career tab rendering, and parallel preloading of player card, level, and rank during Career search.", fr: "Optimisation du lancement, de l'onglet Carrière et préchargement parallèle carte/niveau/rang lors des recherches." }
      ],
      fix: [
        { en: "Switched Career player search to Riot's native alias lookup instead of third-party HenrikDev API.", fr: "Passage de la recherche de joueur Carrière sur l'API native Riot au lieu de HenrikDev." },
        { en: "Stabilized XMPP/Social lifecycle with presence batching, hardened fast-navigation concurrency, bounded fetching, and fixed MatchHistoryEntry decoding.", fr: "Stabilisation du cycle de vie XMPP/Social, durcissement de la navigation rapide et correction du décodage d'historique de matchs." }
      ]
    }
  },
  {
    version: "v2.0",
    dateEn: "Nov 23, 2026",
    dateFr: "23 nov. 2026",
    commits: 15,
    title: {
      en: "Advanced Stats, Agent Mastery, Accent Colors & Friends Overhaul",
      fr: "Stats avancées, Maîtrise d'agents, Couleurs d'accentuation & Amis"
    },
    summary: {
      en: "First major 2.0 milestone adding Advanced Statistics, Session Recap, Agent Mastery, Accolades, custom accent colors, Level Border picker, Loadout/Collection share cards, and major Friends/XMPP & login fixes.",
      fr: "Première étape majeure 2.0 : Stats avancées, Session Recap, Maîtrise d'agents, Distinctions, couleurs d'accentuation personnalisées, bordures de niveau et refonte Amis/XMPP."
    },
    groups: {
      feat: [
        { en: "Added Advanced Statistics, Session Recap, Match Performance sections, Scoreboard menu & expanded stats, and Friend List Changes.", fr: "Ajout des Stats avancées, Session Recap, sections de performance de match, menu Scoreboard et changements de liste d'amis." },
        { en: "Added Agent Mastery with dual Contracts dropdowns, Accolades, Hub tools, and Level Border picker.", fr: "Ajout de la Maîtrise d'agents avec double menu Contrats, Distinctions, outils Hub et sélecteur de bordure de niveau." },
        { en: "Added custom accent color picker & reset, Loadout & Collection share cards, and Friends sort & profile toggle menu.", fr: "Ajout du sélecteur de couleur d'accentuation personnalisé, cartes de partage Loadout/Collection et menu de tri des amis." }
      ],
      ui: [
        { en: "Redesigned Match Details, Settings, and Storage screens; cached loaded profile banners as friend avatars; added clickable chat header profile links.", fr: "Refonte des écrans Détails de match, Réglages et Stockage, mise en cache des bannières en avatars d'amis et liens profil cliquables dans le chat." }
      ],
      fix: [
        { en: "Fixed Riot OAuth scopes & added JWT fallback for login, fixed 2FA reload, Player Settings 403, and Career tab crashes.", fr: "Correction des scopes OAuth Riot avec fallback JWT, rechargement 2FA, erreur 403 Paramètres joueur et crashs de l'onglet Carrière." },
        { en: "Fixed Friends XMPP namespaces, offline presence & multi-resource resolution, chat history archive, Purchase History, Season Goals, share crashes, and Flex expression wheel.", fr: "Corrections XMPP Amis (présence hors-ligne, historique de chat), Historique d'achats, Objectifs de saison, crashs de partage et roue d'expressions Flex." },
        { en: "Switched Line-Ups source to tricks.gg to restore working lineup guides.", fr: "Basculement des Line-Ups vers tricks.gg pour rétablir l'accès aux guides." }
      ]
    }
  },
  {
    version: "v1.4",
    dateEn: "Nov 22, 2026",
    dateFr: "22 nov. 2026",
    commits: 28,
    title: {
      en: "Recon Bolt Revived — Launch Release",
      fr: "Recon Bolt Revived — Lancement de la reprise"
    },
    summary: {
      en: "The revival of Recon Bolt for modern iOS & sideloading: SwiftPM/xtool build pipeline, persistent Riot 2FA WebView login, Recon Bolt Pro unlocked for everyone, Agent Select Dodge button, Gauntlet mode support, and Revived app icon.",
      fr: "La renaissance de Recon Bolt pour iOS moderne et le sideloading : build SwiftPM/xtool, connexion Riot WebView 2FA persistante, Recon Bolt Pro débloqué gratuitement, bouton Dodge, support Gauntlet et icône Revived."
    },
    groups: {
      feat: [
        { en: "Added SwiftPM & xtool build configuration with App Group fallbacks and pointed dependency to ValorantAPI-Revived.", fr: "Configuration SwiftPM & xtool avec fallbacks App Group et migration vers ValorantAPI-Revived." },
        { en: "Added persistent Riot WebView login supporting 2FA, unlocked Recon Bolt Pro features by default, and removed player name anonymization.", fr: "Connexion Riot WebView persistante avec 2FA, déblocage de Recon Bolt Pro par défaut et suppression de l'anonymisation des pseudos." },
        { en: "Added Dodge button in Agent Select and full Gauntlet mode support (Robo-Agent O/X portraits, team mascots, placements, and vibrant colors).", fr: "Ajout du bouton Dodge en Sélection d'agent et support complet du mode Gauntlet (portraits Robo-Agent O/X, mascottes et classements)." }
      ],
      ui: [
        { en: "Bundled Revived app icon (default) alongside OG icon, UI assets, and Valorant colors; enabled expanded iOS 26 Liquid Glass tab bar.", fr: "Ajout de l'icône Revived (par défaut) avec l'icône OG, assets UI, couleurs Valorant et barre d'onglets Liquid Glass iOS 26." },
        { en: "Updated About screen, Settings links, app name, and removed obsolete auto-sign-in toggle.", fr: "Mise à jour de l'écran À propos, des liens Réglages, du nom de l'app et retrait d'une option obsolète." }
      ],
      perf: [
        { en: "Optimized Match Details image caching.", fr: "Optimisation du cache d'images dans les Détails de match." }
      ],
      fix: [
        { en: "Resolved empty Match Details player names via Name Service API, fixed unranked icon alignment, guarded optional weapons & large player card art, cleared User-Agent on stored sessions, and fixed iOS 26 search cell layout.", fr: "Résolution des noms vides via Name Service API, alignement de l'icône non classé, sécurisation des armes/cartes optionnelles et correctifs de mise en page iOS 26." }
      ]
    }
  }
];

let currentLang = (navigator.language || "").toLowerCase().startsWith("fr") ? "fr" : "en";
let activeCategory = "all";
let searchQuery = "";
const collapsedVersions = new Set();

const timelineEl = document.getElementById("cl-timeline");
const filtersEl = document.getElementById("cl-category-filters");
const versionNavEl = document.getElementById("cl-version-nav");
const resultsMetaEl = document.getElementById("cl-results-meta");
const emptyEl = document.getElementById("cl-empty");
const searchInput = document.getElementById("cl-search");
const searchClearBtn = document.getElementById("cl-search-clear");
const toggleAllBtn = document.getElementById("cl-toggle-all");
const resetBtn = document.getElementById("cl-reset-filters");

function getTotalChangesCount() {
  let count = 0;
  for (const rel of RELEASES) {
    for (const items of Object.values(rel.groups)) {
      count += items.length;
    }
  }
  return count;
}

function getCategoryCounts() {
  const counts = { all: 0 };
  for (const cat of CATEGORIES) counts[cat.id] = 0;
  for (const rel of RELEASES) {
    for (const [catId, items] of Object.entries(rel.groups)) {
      counts[catId] = (counts[catId] || 0) + items.length;
      counts.all += items.length;
    }
  }
  return counts;
}

function escapeHtml(text) {
  return text
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;");
}

function renderStaticText() {
  const t = UI_STRINGS[currentLang];
  document.documentElement.lang = currentLang;
  document.querySelectorAll(".lang-btn").forEach(btn => {
    btn.classList.toggle("active", btn.dataset.lang === currentLang);
  });
  document.querySelectorAll("[data-i18n]").forEach(el => {
    const key = el.dataset.i18n;
    if (typeof t[key] === "string") {
      el.textContent = t[key];
    }
  });
  searchInput.placeholder = t.cl_search_placeholder;
  document.getElementById("stat-releases").textContent = String(RELEASES.length);
  document.getElementById("stat-commits").textContent = String(RELEASES.reduce((s, r) => s + r.commits, 0));
  document.getElementById("stat-changes").textContent = String(getTotalChangesCount());
  updateToggleAllLabel();
}

function updateToggleAllLabel() {
  const t = UI_STRINGS[currentLang];
  const allCollapsed = RELEASES.every(r => collapsedVersions.has(r.version));
  toggleAllBtn.textContent = allCollapsed ? t.cl_expand_all : t.cl_collapse_all;
}

function renderCategoryFilters() {
  const t = UI_STRINGS[currentLang];
  const counts = getCategoryCounts();
  const chips = [
    `<button class="cl-chip ${activeCategory === "all" ? "active" : ""}" type="button" data-cat="all">${escapeHtml(t.cl_all)} <span class="cl-chip-count">${counts.all}</span></button>`
  ];
  for (const cat of CATEGORIES) {
    const label = currentLang === "fr" ? cat.fr : cat.en;
    chips.push(
      `<button class="cl-chip cl-chip-${cat.id} ${activeCategory === cat.id ? "active" : ""}" type="button" data-cat="${cat.id}">${escapeHtml(label)} <span class="cl-chip-count">${counts[cat.id]}</span></button>`
    );
  }
  filtersEl.innerHTML = chips.join("");
  filtersEl.querySelectorAll(".cl-chip").forEach(btn => {
    btn.addEventListener("click", () => {
      activeCategory = btn.dataset.cat;
      renderCategoryFilters();
      renderTimeline();
    });
  });
}

function renderVersionNav(visibleVersions) {
  const visibleSet = new Set(visibleVersions);
  versionNavEl.innerHTML = RELEASES.map(rel => {
    const disabled = !visibleSet.has(rel.version);
    return `<a class="cl-ver-pill ${rel.badge === "latest" ? "is-latest" : ""} ${disabled ? "is-dim" : ""}" href="#release-${rel.version}">${escapeHtml(rel.version)}</a>`;
  }).join("");
}

function renderTimeline() {
  const t = UI_STRINGS[currentLang];
  const q = searchQuery.trim().toLowerCase();
  const cards = [];
  const visibleVersions = [];
  let shownChanges = 0;

  for (const rel of RELEASES) {
    const title = rel.title[currentLang];
    const summary = rel.summary[currentLang];
    const date = currentLang === "fr" ? rel.dateFr : rel.dateEn;
    const versionMatchesQuery = q && (
      rel.version.toLowerCase().includes(q) ||
      title.toLowerCase().includes(q) ||
      summary.toLowerCase().includes(q)
    );

    const renderedGroups = [];
    let relItemCount = 0;

    for (const cat of CATEGORIES) {
      if (activeCategory !== "all" && activeCategory !== cat.id) continue;
      const rawItems = rel.groups[cat.id];
      if (!rawItems || rawItems.length === 0) continue;

      const filtered = rawItems.filter(item => {
        if (!q || versionMatchesQuery) return true;
        return item[currentLang].toLowerCase().includes(q) || item.en.toLowerCase().includes(q);
      });

      if (filtered.length === 0) continue;

      relItemCount += filtered.length;
      const badgeLabel = currentLang === "fr" ? cat.badgeFr : cat.badgeEn;
      const groupTitle = currentLang === "fr" ? cat.fr : cat.en;

      renderedGroups.push(`
        <div class="cl-group">
          <div class="cl-group-head">
            <span class="cl-cat-badge cl-cat-${cat.id}">${escapeHtml(badgeLabel)}</span>
            <h4>${escapeHtml(groupTitle)}</h4>
          </div>
          <ul class="cl-list">
            ${filtered.map(item => `<li>${escapeHtml(item[currentLang])}</li>`).join("")}
          </ul>
        </div>
      `);
    }

    if (relItemCount === 0) continue;

    shownChanges += relItemCount;
    visibleVersions.push(rel.version);
    const isCollapsed = !q && collapsedVersions.has(rel.version);

    let tagBadge = "";
    if (rel.badge === "latest") {
      tagBadge = `<span class="cl-status-pill is-latest">${escapeHtml(t.cl_latest)}</span>`;
    } else if (rel.badge === "launch") {
      tagBadge = `<span class="cl-status-pill is-launch">${escapeHtml(t.cl_launch)}</span>`;
    }

    cards.push(`
      <article class="cl-release ${isCollapsed ? "is-collapsed" : ""}" id="release-${rel.version}">
        <div class="cl-rail-dot ${rel.badge === "latest" ? "is-latest" : ""}" aria-hidden="true"></div>
        <div class="cl-card">
          <header class="cl-card-head">
            <div class="cl-head-left">
              <div class="cl-ver-row">
                <span class="cl-version-tag">${escapeHtml(rel.version)}</span>
                ${tagBadge}
                <span class="cl-date">${escapeHtml(date)}</span>
                <span class="cl-meta-dot">&middot;</span>
                <span class="cl-commits">${rel.commits} ${escapeHtml(t.cl_commits_suffix)}</span>
              </div>
              <h3>${escapeHtml(title)}</h3>
              <p class="cl-summary">${escapeHtml(summary)}</p>
            </div>
            <div class="cl-head-actions">
              <a class="btn btn-ghost btn-sm" href="${REPO_URL}/releases/tag/${rel.version}" target="_blank" rel="noopener">${escapeHtml(t.cl_view_release)} &#8599;</a>
              <button class="cl-collapse-btn" type="button" data-version="${rel.version}" aria-expanded="${!isCollapsed}" aria-label="Toggle ${rel.version}">
                <span class="cl-chevron">&#9662;</span>
              </button>
            </div>
          </header>
          <div class="cl-card-body">
            ${renderedGroups.join("")}
          </div>
        </div>
      </article>
    `);
  }

  renderVersionNav(visibleVersions);

  if (cards.length === 0) {
    timelineEl.innerHTML = "";
    resultsMetaEl.textContent = "";
    emptyEl.hidden = false;
  } else {
    emptyEl.hidden = true;
    resultsMetaEl.textContent = t.cl_showing(shownChanges, cards.length);
    timelineEl.innerHTML = cards.join("");
    timelineEl.querySelectorAll(".cl-collapse-btn").forEach(btn => {
      btn.addEventListener("click", () => {
        const ver = btn.dataset.version;
        if (collapsedVersions.has(ver)) {
          collapsedVersions.delete(ver);
        } else {
          collapsedVersions.add(ver);
        }
        updateToggleAllLabel();
        renderTimeline();
      });
    });
  }
}

// Language toggle
document.querySelectorAll(".lang-btn").forEach(btn => {
  btn.addEventListener("click", () => {
    currentLang = btn.dataset.lang;
    renderStaticText();
    renderCategoryFilters();
    renderTimeline();
  });
});

// Search
searchInput.addEventListener("input", () => {
  searchQuery = searchInput.value;
  searchClearBtn.hidden = !searchQuery;
  renderTimeline();
});

searchClearBtn.addEventListener("click", () => {
  searchInput.value = "";
  searchQuery = "";
  searchClearBtn.hidden = true;
  renderTimeline();
  searchInput.focus();
});

// Collapse / Expand all
toggleAllBtn.addEventListener("click", () => {
  const allCollapsed = RELEASES.every(r => collapsedVersions.has(r.version));
  if (allCollapsed) {
    collapsedVersions.clear();
  } else {
    RELEASES.forEach(r => collapsedVersions.add(r.version));
  }
  updateToggleAllLabel();
  renderTimeline();
});

// Reset filters
resetBtn.addEventListener("click", () => {
  activeCategory = "all";
  searchQuery = "";
  searchInput.value = "";
  searchClearBtn.hidden = true;
  collapsedVersions.clear();
  renderCategoryFilters();
  updateToggleAllLabel();
  renderTimeline();
});

// Mobile menu toggle
const menuToggle = document.getElementById("menu-toggle");
const mobileDrawer = document.getElementById("mobile-drawer");
if (menuToggle && mobileDrawer) {
  menuToggle.addEventListener("click", () => mobileDrawer.classList.toggle("open"));
  mobileDrawer.querySelectorAll("a").forEach(link => {
    link.addEventListener("click", () => mobileDrawer.classList.remove("open"));
  });
}

// Mark v1.4 as launch badge
const launchRelease = RELEASES.find(r => r.version === "v1.4");
if (launchRelease) launchRelease.badge = "launch";

// Initial render
renderStaticText();
renderCategoryFilters();
renderTimeline();
