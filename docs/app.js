const RAW_BASE = "https://raw.githubusercontent.com/TMaume/Recon-Bolt-Revived/main";
const SOURCE_URL = `${RAW_BASE}/source.json`;

const i18n = {
  en: {
    nav_features: "Features",
    nav_builds: "Builds",
    nav_install: "Install",
    nav_screenshots: "Screenshots",
    nav_faq: "FAQ",
    nav_changelog: "Changelog",
    nav_home: "Home",
    cl_back: "← Back to Home",
    cl_stat_releases: "Releases",
    cl_stat_commits: "Commits",
    inst_page_title: "Installation Guide",
    inst_page_sub: "Pick the right IPA for your Apple ID, add our official source, and install Recon Bolt Revived in under 2 minutes.",
    inst_cta_title: "Ready to install in under 2 minutes?",
    inst_cta_sub: "Compare Widgets (2 App IDs) vs NoWidgets (1 App ID) and follow step-by-step guides for iloader, SideStore, AltStore, LiveContainer, TrollStore, and Sideloadly.",
    inst_cta_btn: "Open Installation Guide →",
    story_kicker: "The Revival Story",
    story_title: "Keeping an Open-Source Companion Alive",
    story_p: "When the original Recon Bolt stopped receiving updates, the project was revived in November 2026 to keep a fast, ad-free, open-source Valorant companion alive for modern iOS and sideloading. Since then, it has grown into a complete rewrite with 12 interactive widgets, Crosshair Studio, Act Wrapped, Head-to-Head, Warmup Routine, full EN/FR/ES translations, and lightweight native builds — built with respect for the original work by Julian and the ValorantClientAPI community.",
    story_cta: "Read Full Changelog →",
    story_stat_langs: "Languages",
    story_stat_ads: "Ads & Trackers",
    hero_live: "Latest Release:",
    wn_title: "What's New in the Latest Release",
    wn_more: "Full Changelog →",
    wn1_t: "Faster Cold Start",
    wn1_p: "Instant cached tabs & tailored skeletons",
    wn2_t: "Auto Scout & Name History",
    wn2_p: "Opt-in Live scouting & multi-account tracking",
    wn3_t: "Smooth Stats & Podium",
    wn3_p: "Zero-lag charts & auto-paged Leaderboard",
    wn4_t: "UI Overhaul & Studio V2",
    wn4_p: "App Icon Studio V2, zoom lightbox & party bar",
    secret_cta_text: "Looking for hidden secret-code icons? Join the community Discord to find them.",
    secret_cta_btn: "Join Discord →",
    hero_ios: "iOS 16.0+",
    hero_oss: "Open-Source",
    hero_title_1: "Your Valorant Companion,",
    hero_title_2: "Rebuilt for iPhone.",
    hero_sub: "Check your Daily Store & Night Market with local refresh notifications, track Match Stats & MMR, customize Crosshairs, and control live lobbies — free, ad-free, and 100% open-source.",
    cta_altdirect: "Add via AltDirect",
    cta_sidestore: "Add to SideStore",
    cta_altstore: "Add to AltStore",
    cta_ipa: "Download IPA",
    copy_btn: "Copy URL",
    copied_btn: "Copied!",
    meta_1: "Official Riot Web Login",
    meta_2: "12 Interactive Widgets",
    meta_3: "1 App ID & 2 App IDs Builds",
    feat_kicker: "Capabilities",
    feat_title: "Everything You Need Between Matches",
    feat_sub: "Five focused tabs — Career, Live, Store, Hub, and Settings — engineered for speed and zero clutter.",
    f1_t: "Daily Store & Notifications",
    f1_p: "View your Daily Store & Night Market, track Shop History, build a Wishlist with VP estimates, and get local refresh notifications with Quiet Hours.",
    f2_t: "Career & Match Stats",
    f2_p: "Track RR progression, full match scoreboards with ACS% & lobby ranks, 2D round maps, kill/damage breakdowns, Heat Maps, and Act Wrapped.",
    f3_t: "12 Interactive Widgets",
    f3_p: "Home & Lock Screen widgets with live Store reset countdowns, offline snapshots, Siri & Shortcuts support, and custom widget accent theming.",
    f4_t: "Live Match & Agent Select",
    f4_p: "Real-time party & pregame tracking, Landscape Desk Companion mode, server ping selector, Live Loadout Inspector, and remote Agent Pick/Lock.",
    f5_t: "Hub & Crosshair Studio",
    f5_p: "Explore a 12k+ crosshairs database with Side-by-Side comparison, Profile Studio custom cards, interactive Line-Ups Map, and Collection VP tracker.",
    f6_t: "Multi-Account & Backups",
    f6_p: "Switch Riot accounts seamlessly, merge Wrapped & Stats across accounts, and export encrypted .rbbackup archives (up to 1.5 GiB).",
    builds_kicker: "Choose Your IPA",
    builds_title: "Two Builds for Every Setup",
    builds_sub: "Pick the build that matches your sideloading method and Apple ID App ID limit.",
    b1_tag: "Recommended for Free Apple IDs",
    b1_t: "No Widgets (1 App ID)",
    b1_p: "Full Recon Bolt Revived experience without the Home & Lock Screen Widgets extension.",
    b1_l1: "Uses only 1 App ID (saves your 10/week free Apple ID limit)",
    b1_l2: "Works with Sideloadly, SideStore, AltStore, LiveContainer & iloader",
    b1_l3: "All Career, Store, Notifications, Live Match & Hub features included",
    b1_btn: "Get NoWidgets IPA",
    b2_tag: "Full Experience",
    b2_t: "With Widgets (2 App IDs)",
    b2_p: "Includes the main app plus all 12 interactive Home & Lock Screen Widgets.",
    b2_l1: "Supports ALTAppGroups remapping on SideStore, AltStore & iloader",
    b2_l2: "Fully compatible with TrollStore (iOS 16.0–17.0) & paid Apple Dev",
    b2_l3: "Sideloadly (free Apple ID): install once with iloader first, then refresh over it with Sideloadly",
    b2_btn: "Get Widgets IPA",
    inst_kicker: "Quick Setup",
    inst_title: "Install in Under 2 Minutes",
    inst_sub: "Select your sideloading tool below for step-by-step instructions.",
    inst_note: "iOS 16+ requirement: Enable Developer Mode in Settings → Privacy & Security → Developer Mode, and trust the certificate under Settings → General → VPN & Device Management.",
    req_lbl: "Requirements:",
    ss_req: "iOS 16.0+ · Free or Paid Apple ID · LocalDevVPN (App Store) · PC/Mac once for initial SideStore setup",
    ss_s1_t: "Initial SideStore & Pairing Setup",
    ss_s1_p: "Install SideStore once using iloader or AltServer from your PC/Mac, generate your pairing file, and install LocalDevVPN from the App Store.",
    ss_s1_l1: "Enable Developer Mode: Settings → Privacy & Security → Developer Mode.",
    ss_s1_l2: "Trust your Apple ID certificate in Settings → General → VPN & Device Management.",
    ss_s2_t: "Add the Official Source",
    ss_s2_p: "Turn on LocalDevVPN, then tap Add to SideStore at the top of this page (or open SideStore → Sources → + and paste source.json).",
    ss_s2_l1: "You will see two entries: Recon Bolt Revived (No Widgets) and (With Widgets).",
    ss_s3_t: "Pick Your Build & Install",
    ss_s3_p: "Choose No Widgets (1 App ID) to save App IDs, or With Widgets (2 App IDs) for all 12 Home & Lock Screen widgets.",
    ss_s3_l1: "SideStore automatically remaps App Groups via ALTAppGroups so widgets sync with the app.",
    ss_s3_l2: "Free Apple IDs allow 10 new App IDs per week and 3 active apps (including SideStore).",
    ss_s4_t: "PC-Less 7-Day Auto-Refresh",
    ss_s4_p: "Enable LocalDevVPN and refresh directly in SideStore every 7 days — or automate it with an iOS Shortcuts weekly automation.",
    ss_s4_l1: "App updates appear directly in SideStore → My Apps without losing your Shop History.",
    as_req: "iOS 16.0+ · AltServer on Windows/macOS · Same Wi-Fi network or USB cable",
    as_s1_t: "Install AltServer & AltStore",
    as_s1_p: "Run AltServer on your Mac or PC and install AltStore onto your iPhone via USB.",
    as_s1_l1: "Windows users: install iTunes and iCloud directly from Apple (not the Microsoft Store).",
    as_s2_t: "Add Recon Bolt Revived Source",
    as_s2_p: "Tap Add to AltStore above, or open AltStore → Browse → Sources → + and paste the source.json URL.",
    as_s3_t: "Install (Widgets Supported)",
    as_s3_p: "Keep AltServer running on the same Wi-Fi network, then tap Free/Install on either No Widgets (1 App ID) or With Widgets (2 App IDs).",
    as_s3_l1: "AltStore remaps ALTAppGroups automatically so Home & Lock Screen widgets work on free Apple IDs.",
    as_s4_t: "Wi-Fi Refresh & Updates",
    as_s4_p: "AltStore refreshes your apps over Wi-Fi whenever AltServer is reachable, and notifies you when a new Recon Bolt Revived version ships.",
    lc_req: "LiveContainer installed via SideStore/AltStore · Uses 0 extra active app slots",
    lc_s1_t: "Why LiveContainer?",
    lc_s1_p: "Free Apple IDs are capped at 3 signed apps. Running Recon Bolt Revived inside LiveContainer bypasses the 3-app limit.",
    lc_s2_t: "Add Source or Import IPA",
    lc_s2_p: "Add source.json inside LiveContainer's Sources tab, or download Recon_Bolt-*-NoWidgets.ipa from GitHub Releases and import it.",
    lc_s3_t: "Launch & Refresh",
    lc_s3_p: "Open Recon Bolt Revived directly from LiveContainer. Only LiveContainer itself needs to be refreshed every 7 days.",
    lc_warn: "Note: Guest apps running inside LiveContainer cannot expose standalone Home/Lock Screen widgets. Use the NoWidgets IPA inside LiveContainer, or install the Widgets IPA directly in SideStore/AltStore if you want widgets.",
    ts_req: "iOS 16.0 – 16.6.1 or 17.0 with TrollStore 2 · No Apple ID or 7-day limit",
    ts_s1_t: "Download the Widgets IPA",
    ts_s1_p: "Download Recon_Bolt-*-Widgets.ipa from the latest GitHub Release (or add our source in TrollApps / Feather).",
    ts_s2_t: "Install via TrollStore",
    ts_s2_p: "Share the .ipa file to TrollStore and tap Install. CoreTrust permanent signing applies immediately.",
    ts_s3_t: "Native Widgets & Zero Expiry",
    ts_s3_p: "All 12 Home & Lock Screen widgets work natively with zero App ID limits and zero 7-day refreshes.",
    il_req: "iOS 16.0+ · iloader on Windows, macOS, or Linux · USB cable · Widgets supported",
    il_s1_t: "Download iloader & IPA",
    il_s1_p: "Install iloader on Windows, macOS, or Linux and download Recon_Bolt-*-Widgets.ipa (or NoWidgets.ipa) from GitHub Releases.",
    il_s2_t: "Sideload with ALTAppGroups",
    il_s2_p: "Connect your iPhone via USB, sign in with your Apple ID in iloader, and install the IPA. iloader automatically remaps ALTAppGroups for Widgets.",
    il_s3_t: "Linux CLI Alternative (xtool)",
    il_s3_p: "Prefer the terminal on Linux? Run: xtool install --usb Recon_Bolt-v2.7.1-NoWidgets.ipa.",
    sl_req: "Sideloadly (Windows / macOS) · USB or Wi-Fi · Use NoWidgets on free Apple IDs",
    sl_s1_t: "Download NoWidgets IPA",
    sl_s1_p: "Download Recon_Bolt-*-NoWidgets.ipa from GitHub Releases. Want weekly refresh + Widgets with Sideloadly on a free Apple ID? Do the first install with iloader (for ALTAppGroups remapping), then install over it with Sideloadly.",
    sl_s2_t: "Sideload via Sideloadly",
    sl_s2_p: "Open Sideloadly, drag and drop the .ipa file, enter your Apple ID, and click Start.",
    sl_s3_t: "Trust & Enable Developer Mode",
    sl_s3_p: "Trust your Apple ID certificate in Settings → General → VPN & Device Management and enable Developer Mode on iOS 16+.",
    post1_t: "🔄 Updating Without Data Loss",
    post1_p: "Never uninstall before updating: install the new .ipa with the same Bundle ID & Apple ID (or tap Update in SideStore/AltStore) to keep your Shop History, Wishlist, and Saved Crosshairs.",
    post2_t: "🔒 Encrypted .rbbackup (1.5 GiB)",
    post2_p: "Go to Settings → Backups to export encrypted .rbbackup archives (including weekly/monthly match splits and batch restore) before switching devices or Apple IDs.",
    post3_t: "🔔 Widgets & Store Notifications",
    post3_p: "After logging in via Riot's isolated WKWebView, enable Store Refresh Notifications & Quiet Hours in Settings, and add the Store or Ranked widgets from your Home/Lock Screen.",
    wiz_title: "🧭 Quick Recommender — Which Tool & IPA Should I Pick?",
    wiz_q1: "1. Your Computer",
    wiz_q2: "2. iOS Version",
    wiz_q3: "3. Priority",
    wiz_none: "iPhone Only",
    wiz_p_w: "Widgets (2 App IDs)",
    wiz_p_s: "Save App IDs (1 App ID)",
    wiz_p_3: "Bypass 3-App Limit",
    wiz_jump: "Open Guide",
    inst_toggle_title: "📖 Detailed Step-by-Step Installation Guide",
    inst_show: "Show guide",
    inst_hide: "Hide guide",
    post_acc_t: "🔄 Updates, Backups (.rbbackup) & Notifications",
    icons_t: "Custom App Icon Suites",
    icons_p: "Switch between v2.7.1, v2.7, v2.6, v2.5, and v2.4 app icons in App Icon Studio V2 — plus unlockable Rank icons and hidden secret-code icons.",
    icon_default: "Default",
    icons_note: "v2.7 builds shrink IPA sizes to ~24 MiB (Widgets) and ~20 MiB (NoWidgets) — nearly 10× smaller.",
    shot_kicker: "Gallery",
    shot_title: "Inside Recon Bolt Revived",
    shot_sub: "Tap any screenshot to inspect it in full resolution.",
    sec_kicker: "Trust & Privacy",
    sec_title: "Zero Third-Party Servers",
    sec_sub: "Your Riot account never touches external servers.",
    s1_t: "Isolated Riot Login",
    s1_p: "Authentication runs directly on Riot's official web login page inside an isolated WKWebView, with full 2FA support.",
    s2_t: "Local Keychain Storage",
    s2_p: "Tokens stay encrypted in your iPhone's Keychain and refresh automatically without storing plaintext passwords.",
    s3_t: "100% Open-Source",
    s3_p: "Every line of Swift code and every GitHub Release .ipa build is public and auditable on GitHub.",
    faq_kicker: "FAQ",
    faq_title: "Frequently Asked Questions",
    q1: "Which .ipa should I pick on a free Apple ID?",
    a1: "Free Apple IDs are limited to 10 App IDs per week and 3 active apps. Pick NoWidgets (1 App ID) to save App IDs or when using Sideloadly. Pick Widgets (2 App IDs) with SideStore, AltStore, or iloader if you want Home & Lock Screen widgets.",
    q2: "Do Home & Lock Screen Widgets work on a free Apple ID?",
    a2: "Yes, with SideStore, AltStore, or iloader — they remap App Groups via ALTAppGroups. Sideloadly cannot remap ALTAppGroups on its own on free Apple IDs; if you want weekly refresh + Widgets with Sideloadly, do the first install with iloader first, then sideload over it with Sideloadly.",
    q3: "Does Recon Bolt Revived work with TrollStore?",
    a3: "Yes! Both builds (including With Widgets) work on TrollStore for iOS 16.0 – 16.6.1 / 17.0 with no 7-day refresh and no App ID limit.",
    q4: "How do I update without losing my Shop History or Wishlist?",
    a4: "Install the new .ipa using the same Bundle ID & Apple ID without uninstalling the old app first, or refresh directly from SideStore/AltStore. You can also export an encrypted .rbbackup in Settings → Backups.",
    footer_copy: "Recon Bolt Revived — MIT License · © 2025–2026 TMaume",
    footer_license: "License",
    footer_contact: "Contact",
    legal_riot: "Recon Bolt Revived isn't endorsed by Riot Games and doesn't reflect the views or opinions of Riot Games or anyone officially involved in producing or managing Riot Games properties. Riot Games, and all associated properties are trademarks or registered trademarks of Riot Games, Inc.",
    legal_notice_title: "Legal Notice:",
    legal_notice_body: "Non-commercial open-source project published by TMaume (contact via GitHub Issues). Hosted by GitHub Pages — GitHub, Inc., 88 Colin P Kelly Jr St, San Francisco, CA 94107, USA.",
    legal_privacy_title: "Privacy & Cookies:",
    legal_privacy_body: "This website uses no cookies, no analytics, and no trackers. It only fetches release metadata and assets from GitHub (api.github.com, raw.githubusercontent.com) and fonts from Google Fonts (fonts.googleapis.com, which may receive your IP address). The iOS app collects no data on external servers.",
  },
  fr: {
    nav_features: "Fonctionnalités",
    nav_builds: "Versions IPA",
    nav_install: "Installation",
    nav_screenshots: "Captures",
    nav_faq: "FAQ",
    nav_changelog: "Changelog",
    nav_home: "Home",
    cl_back: "← Back to Home",
    cl_stat_releases: "Releases",
    cl_stat_commits: "Commits",
    inst_page_title: "Installation Guide",
    inst_page_sub: "Pick the right IPA for your Apple ID, add our official source, and install Recon Bolt Revived in under 2 minutes.",
    inst_cta_title: "Ready to install in under 2 minutes?",
    inst_cta_sub: "Compare Widgets (2 App IDs) vs NoWidgets (1 App ID) and follow step-by-step guides for iloader, SideStore, AltStore, LiveContainer, TrollStore, and Sideloadly.",
    inst_cta_btn: "Open Installation Guide →",
    story_kicker: "The Revival Story",
    story_title: "Keeping an Open-Source Companion Alive",
    story_p: "When the original Recon Bolt stopped receiving updates, the project was revived in November 2026 to keep a fast, ad-free, open-source Valorant companion alive for modern iOS and sideloading. Since then, it has grown into a complete rewrite with 12 interactive widgets, Crosshair Studio, Act Wrapped, Head-to-Head, Warmup Routine, full EN/FR/ES translations, and lightweight native builds — built with respect for the original work by Julian and the ValorantClientAPI community.",
    story_cta: "Read Full Changelog →",
    story_stat_langs: "Languages",
    story_stat_ads: "Ads & Trackers",
    hero_live: "Dernière version :",
    wn_title: "Nouveautés de la dernière version",
    wn_more: "Changelog complet →",
    wn1_t: "Démarrage instantané",
    wn1_p: "Onglets en cache & squelettes adaptés",
    wn2_t: "Auto Scout & Historique noms",
    wn2_p: "Scout Live optionnel & suivi multi-comptes",
    wn3_t: "Stats fluides & Podium",
    wn3_p: "Graphiques sans lag & Classement auto-paginé",
    wn4_t: "UI Overhaul & Studio V2",
    wn4_p: "App Icon Studio V2, zoom & barre de groupe",
    secret_cta_text: "À la recherche des icônes cachées à code secret ? Rejoignez le Discord pour les trouver.",
    secret_cta_btn: "Rejoindre Discord →",
    hero_ios: "iOS 16.0+",
    hero_oss: "Open-Source",
    hero_title_1: "Votre compagnon Valorant,",
    hero_title_2: "reconstruit pour iPhone.",
    hero_sub: "Consultez votre Boutique quotidienne & Marché de Nuit avec notifications locales, suivez vos Stats & MMR, personnalisez vos viseurs et gérez vos lobbies — gratuit, sans pub et 100 % open-source.",
    cta_altdirect: "Ajouter via AltDirect",
    cta_sidestore: "Ajouter à SideStore",
    cta_altstore: "Ajouter à AltStore",
    cta_ipa: "Télécharger l'IPA",
    copy_btn: "Copier l'URL",
    copied_btn: "Copié !",
    meta_1: "Connexion officielle Riot",
    meta_2: "12 Widgets interactifs",
    meta_3: "Builds 1 App ID & 2 App IDs",
    feat_kicker: "Fonctionnalités",
    feat_title: "Tout ce qu'il faut entre deux parties",
    feat_sub: "Cinq onglets clairs — Carrière, Live, Boutique, Hub et Réglages — pensés pour la rapidité.",
    f1_t: "Boutique & Notifications",
    f1_p: "Consultez la Boutique quotidienne et le Marché de Nuit, l'historique d'apparition, votre Wishlist (estimation en VP) et recevez des notifications locales avec Heures calmes.",
    f2_t: "Carrière & Stats de Match",
    f2_p: "Suivez votre progression RR, les tableaux de scores complets (ACS%, rangs du lobby), cartes 2D, détails kills/dégâts, Heat Maps et Act Wrapped.",
    f3_t: "12 Widgets Interactifs",
    f3_p: "Widgets écran d'accueil et écran verrouillé avec compte à rebours de la Boutique, mode hors-ligne, Siri/Raccourcis et synchronisation de couleur.",
    f4_t: "Match en direct & Agent Select",
    f4_p: "Suivi en temps réel du groupe et du pregame, mode compagnon paysage, ping des serveurs, inspecteur de loadout et sélection/lock d'agent à distance.",
    f5_t: "Hub & Crosshair Studio",
    f5_p: "Base de 12 000+ viseurs avec comparateur côte à côte, Profile Studio, carte interactive des Line-Ups et valeur estimée de votre collection.",
    f6_t: "Multi-comptes & Sauvegardes",
    f6_p: "Passez d'un compte Riot à l'autre facilement, fusionnez vos stats/Wrapped et exportez des sauvegardes chiffrées .rbbackup (jusqu'à 1,5 Gio).",
    builds_kicker: "Choisir son IPA",
    builds_title: "Deux builds adaptés à chaque installation",
    builds_sub: "Choisissez la version qui correspond à votre outil de sideloading et à votre limite d'App IDs.",
    b1_tag: "Recommandé (Compte Apple gratuit)",
    b1_t: "No Widgets (1 App ID)",
    b1_p: "Toute l'application Recon Bolt Revived sans l'extension Widgets.",
    b1_l1: "N'utilise qu'1 seul App ID (préserve la limite de 10/semaine)",
    b1_l2: "Compatible Sideloadly, SideStore, AltStore, LiveContainer & iloader",
    b1_l3: "Inclut Carrière, Boutique, Notifications, Match en direct & Hub",
    b1_btn: "Télécharger NoWidgets",
    b2_tag: "Expérience complète",
    b2_t: "With Widgets (2 App IDs)",
    b2_p: "Inclut l'application principale + les 12 widgets Écran d'accueil & Verrouillé.",
    b2_l1: "Compatible ALTAppGroups sur SideStore, AltStore & iloader",
    b2_l2: "100 % compatible TrollStore (iOS 16.0–17.0) & compte Apple Dev payant",
    b2_l3: "Sideloadly (compte gratuit) : installez d'abord avec iloader, puis rafraîchissez par-dessus avec Sideloadly",
    b2_btn: "Télécharger Widgets",
    inst_kicker: "Installation rapide",
    inst_title: "Installé en moins de 2 minutes",
    inst_sub: "Sélectionnez votre méthode de sideloading ci-dessous.",
    inst_note: "Prérequis iOS 16+ : activez le Mode Développeur dans Réglages → Confidentialité et sécurité → Mode développeur, puis faites confiance au certificat dans Réglages → Général → Gestion des appareils.",
    req_lbl: "Prérequis :",
    ss_req: "iOS 16.0+ · Compte Apple gratuit ou payant · LocalDevVPN (App Store) · PC/Mac 1 seule fois pour installer SideStore",
    ss_s1_t: "Installation initiale de SideStore & Pairing",
    ss_s1_p: "Installez SideStore une première fois depuis votre PC/Mac via iloader ou AltServer, générez le fichier de pairing et installez LocalDevVPN depuis l'App Store.",
    ss_s1_l1: "Activez le Mode Développeur : Réglages → Confidentialité et sécurité → Mode développeur.",
    ss_s1_l2: "Faites confiance au certificat dans Réglages → Général → VPN et gestion de l'appareil.",
    ss_s2_t: "Ajouter la source officielle",
    ss_s2_p: "Activez LocalDevVPN puis appuyez sur Ajouter à SideStore en haut de cette page (ou SideStore → Sources → + avec l'URL source.json).",
    ss_s2_l1: "Deux fiches apparaissent : Recon Bolt Revived (No Widgets) et (With Widgets).",
    ss_s3_t: "Choisir votre build & installer",
    ss_s3_p: "Prenez No Widgets (1 App ID) pour économiser vos App IDs, ou With Widgets (2 App IDs) pour profiter des 12 widgets.",
    ss_s3_l1: "SideStore remappe automatiquement ALTAppGroups pour synchroniser les widgets avec l'app.",
    ss_s3_l2: "Un compte Apple gratuit est limité à 10 App IDs/semaine et 3 apps actives (SideStore inclus).",
    ss_s4_t: "Renouvellement sans PC tous les 7 jours",
    ss_s4_p: "Activez LocalDevVPN et rafraîchissez directement dans SideStore — ou automatisez-le via l'app Raccourcis iOS.",
    ss_s4_l1: "Les mises à jour arrivent directement dans SideStore → My Apps sans perdre votre historique.",
    as_req: "iOS 16.0+ · AltServer sur Windows/macOS · Même réseau Wi-Fi ou câble USB",
    as_s1_t: "Installer AltServer & AltStore",
    as_s1_p: "Lancez AltServer sur votre Mac ou PC et installez AltStore sur votre iPhone en USB.",
    as_s1_l1: "Sous Windows : installez iTunes et iCloud depuis le site d'Apple (pas le Microsoft Store).",
    as_s2_t: "Ajouter la source Recon Bolt Revived",
    as_s2_p: "Cliquez sur Ajouter à AltStore ci-dessus, ou allez dans AltStore → Browse → Sources → + avec l'URL source.json.",
    as_s3_t: "Installer (Widgets compatibles)",
    as_s3_p: "Laissez AltServer ouvert sur le même Wi-Fi puis installez No Widgets (1 App ID) ou With Widgets (2 App IDs).",
    as_s3_l1: "AltStore remappe automatiquement ALTAppGroups pour les widgets sur compte Apple gratuit.",
    as_s4_t: "Mises à jour & Refresh Wi-Fi",
    as_s4_p: "AltStore rafraîchit vos apps en Wi-Fi dès qu'AltServer est détecté et affiche les nouvelles versions dans l'onglet Updates.",
    lc_req: "LiveContainer installé via SideStore/AltStore · 0 slot d'app supplémentaire consommé",
    lc_s1_t: "Pourquoi LiveContainer ?",
    lc_s1_p: "Les comptes Apple gratuits sont limités à 3 apps signées. Lancer Recon Bolt Revived dans LiveContainer contourne cette limite.",
    lc_s2_t: "Ajouter la source ou importer l'IPA",
    lc_s2_p: "Ajoutez source.json dans l'onglet Sources de LiveContainer, ou importez Recon_Bolt-*-NoWidgets.ipa depuis GitHub Releases.",
    lc_s3_t: "Lancer & Rafraîchir",
    lc_s3_p: "Ouvrez Recon Bolt Revived depuis LiveContainer. Seul LiveContainer a besoin d'être rafraîchi tous les 7 jours.",
    lc_warn: "Note : les apps exécutées dans LiveContainer ne peuvent pas exposer de widgets iOS autonomes. Utilisez l'IPA NoWidgets dans LiveContainer, ou installez l'IPA Widgets directement dans SideStore/AltStore pour avoir les widgets.",
    ts_req: "iOS 16.0 – 16.6.1 ou 17.0 avec TrollStore 2 · Aucun compte Apple ni limite 7 jours",
    ts_s1_t: "Télécharger l'IPA Widgets",
    ts_s1_p: "Téléchargez Recon_Bolt-*-Widgets.ipa depuis la dernière Release GitHub (ou ajoutez la source dans TrollApps / Feather).",
    ts_s2_t: "Installer avec TrollStore",
    ts_s2_p: "Partagez le fichier .ipa vers TrollStore et appuyez sur Install. La signature CoreTrust est permanente.",
    ts_s3_t: "Widgets natifs & zéro expiration",
    ts_s3_p: "Les 12 widgets Écran d'accueil & Verrouillé fonctionnent nativement sans limite d'App ID ni renouvellement.",
    il_req: "iOS 16.0+ · iloader sur Windows, macOS ou Linux · Câble USB · Widgets compatibles",
    il_s1_t: "Télécharger iloader & l'IPA",
    il_s1_p: "Installez iloader sur Windows, macOS ou Linux et téléchargez Recon_Bolt-*-Widgets.ipa (ou NoWidgets.ipa) depuis GitHub Releases.",
    il_s2_t: "Sideloader avec ALTAppGroups",
    il_s2_p: "Branchez votre iPhone en USB, connectez votre Apple ID dans iloader et installez l'IPA. iloader remappe automatiquement ALTAppGroups pour les Widgets.",
    il_s3_t: "Alternative CLI Linux (xtool)",
    il_s3_p: "Vous préférez le terminal sous Linux ? Lancez : xtool install --usb Recon_Bolt-v2.7.1-NoWidgets.ipa.",
    sl_req: "Sideloadly (Windows / macOS) · USB ou Wi-Fi · Utilisez NoWidgets sur compte gratuit",
    sl_s1_t: "Télécharger l'IPA NoWidgets",
    sl_s1_p: "Téléchargez Recon_Bolt-*-NoWidgets.ipa depuis GitHub Releases. Pour le refresh hebdo + Widgets avec Sideloadly sur compte gratuit, faites la première installation avec iloader (remapping ALTAppGroups), puis installez par-dessus avec Sideloadly.",
    sl_s2_t: "Sideloader via Sideloadly",
    sl_s2_p: "Ouvrez Sideloadly, glissez-déposez le fichier .ipa, entrez votre Apple ID et cliquez sur Start.",
    sl_s3_t: "Faire confiance & Mode Développeur",
    sl_s3_p: "Faites confiance au certificat dans Réglages → Général → VPN et gestion de l'appareil et activez le Mode Développeur sur iOS 16+.",
    post1_t: "🔄 Mettre à jour sans rien perdre",
    post1_p: "Ne désinstallez jamais l'ancienne version : réinstallez le nouvel .ipa avec le même Bundle ID et Apple ID (ou cliquez sur Update dans SideStore/AltStore) pour conserver votre Shop History, Wishlist et viseurs.",
    post2_t: "🔒 Sauvegardes chiffrées .rbbackup (1,5 Gio)",
    post2_p: "Allez dans Réglages → Sauvegardes pour exporter une archive chiffrée .rbbackup (découpage hebdo/mensuel et import groupé) avant de changer d'appareil ou d'Apple ID.",
    post3_t: "🔔 Widgets & Notifications Boutique",
    post3_p: "Après connexion via la page Riot isolée, activez les notifications de rafraîchissement Boutique & Heures calmes dans les Réglages, puis ajoutez vos widgets depuis l'écran d'accueil ou verrouillé.",
    wiz_title: "🧭 Assistant rapide — Quel outil & quel IPA choisir ?",
    wiz_q1: "1. Votre ordinateur",
    wiz_q2: "2. Version d'iOS",
    wiz_q3: "3. Priorité",
    wiz_none: "iPhone seul",
    wiz_p_w: "Widgets (2 App IDs)",
    wiz_p_s: "Économiser les App IDs (1)",
    wiz_p_3: "Contourner la limite 3 apps",
    wiz_jump: "Voir le guide",
    inst_toggle_title: "📖 Guide d'installation détaillé étape par étape",
    inst_show: "Afficher le guide",
    inst_hide: "Masquer le guide",
    post_acc_t: "🔄 Mises à jour, Sauvegardes (.rbbackup) & Notifications",
    icons_t: "Suites d'icônes personnalisées",
    icons_p: "Changez d'icône (v2.7.1, v2.7, v2.6, v2.5, v2.4) dans App Icon Studio V2 — plus des icônes de rang et des icônes secrètes à débloquer par code.",
    icon_default: "Défaut",
    icons_note: "Les builds v2.7 réduisent la taille des IPA à ~24 MiB (Widgets) et ~20 MiB (NoWidgets) — près de 10× plus légers.",
    shot_kicker: "Galerie",
    shot_title: "Aperçu de Recon Bolt Revived",
    shot_sub: "Cliquez sur n'importe quelle capture pour l'agrandir.",
    sec_kicker: "Sécurité & Confidentialité",
    sec_title: "Zéro serveur tiers",
    sec_sub: "Votre compte Riot ne transite jamais par un serveur intermédiaire.",
    s1_t: "Connexion Riot isolée",
    s1_p: "L'authentification passe directement par la page web officielle de Riot dans une WKWebView isolée, avec support 2FA complet.",
    s2_t: "Stockage Keychain local",
    s2_p: "Les jetons restent chiffrés dans le Trousseau iOS (Keychain) et se rafraîchissent automatiquement sans stocker votre mot de passe.",
    s3_t: "100 % Open-Source",
    s3_p: "Tout le code Swift et chaque release .ipa sont publics et vérifiables sur GitHub.",
    faq_kicker: "FAQ",
    faq_title: "Questions fréquentes",
    q1: "Quel .ipa choisir avec un compte Apple gratuit ?",
    a1: "Les comptes Apple gratuits sont limités à 10 App IDs par semaine et 3 apps actives. Choisissez NoWidgets (1 App ID) pour économiser des App IDs ou si vous utilisez Sideloadly. Choisissez Widgets (2 App IDs) avec SideStore, AltStore ou iloader pour profiter des widgets.",
    q2: "Les widgets fonctionnent-ils avec un compte Apple gratuit ?",
    a2: "Oui, via SideStore, AltStore ou iloader grâce au remapping ALTAppGroups. Sideloadly ne fait pas ce remapping seul sur compte gratuit : pour le refresh hebdo + Widgets avec Sideloadly, faites la première installation avec iloader puis rafraîchissez par-dessus avec Sideloadly.",
    q3: "Recon Bolt Revived fonctionne-t-il avec TrollStore ?",
    a3: "Oui ! Les deux builds (y compris With Widgets) fonctionnent sous TrollStore sur iOS 16.0 – 16.6.1 / 17.0 sans limite d'App ID ni renouvellement tous les 7 jours.",
    q4: "Comment mettre à jour sans perdre mon historique de boutique ou ma Wishlist ?",
    a4: "Mettez à jour directement via SideStore/AltStore ou réinstallez le nouvel .ipa avec le même Bundle ID sans désinstaller l'ancienne version. Vous pouvez aussi exporter une sauvegarde chiffrée .rbbackup dans Réglages → Sauvegardes.",
    footer_copy: "Recon Bolt Revived — Licence MIT · © 2025–2026 TMaume",
    footer_license: "Licence",
    footer_contact: "Contact",
    legal_riot: "Recon Bolt Revived n'est pas approuvé par Riot Games et ne reflète pas les opinions de Riot Games ou de toute personne impliquée officiellement dans la production ou la gestion des propriétés de Riot Games. Riot Games et toutes les propriétés associées sont des marques commerciales ou déposées de Riot Games, Inc.",
    legal_notice_title: "Mentions légales :",
    legal_notice_body: "Projet open-source non commercial édité par TMaume (contact via GitHub Issues). Hébergé par GitHub Pages — GitHub, Inc., 88 Colin P Kelly Jr St, San Francisco, CA 94107, États-Unis.",
    legal_privacy_title: "Confidentialité & cookies :",
    legal_privacy_body: "Ce site n'utilise aucun cookie, aucun outil d'analyse et aucun traceur. Il charge uniquement les informations et ressources depuis GitHub (api.github.com, raw.githubusercontent.com) et les polices depuis Google Fonts (fonts.googleapis.com, susceptible de recevoir votre adresse IP). L'application iOS ne collecte aucune donnée sur des serveurs externes.",
    nav_home: "Accueil",
    cl_back: "← Retour à l'accueil",
    cl_stat_releases: "Versions",
    cl_stat_commits: "Commits",
    inst_page_title: "Guide d'installation",
    inst_page_sub: "Choisissez le bon IPA pour votre compte Apple, ajoutez notre source officielle et installez Recon Bolt Revived en moins de 2 minutes.",
    inst_cta_title: "Prêt à installer en moins de 2 minutes ?",
    inst_cta_sub: "Comparez Widgets (2 App IDs) vs NoWidgets (1 App ID) et suivez les guides étape par étape pour iloader, SideStore, AltStore, LiveContainer, TrollStore et Sideloadly.",
    inst_cta_btn: "Ouvrir le guide d'installation →",
    story_kicker: "L'histoire de la reprise",
    story_title: "Faire vivre un compagnon open-source",
    story_p: "Lorsque Recon Bolt a cessé d'être mis à jour, le projet a été repris en novembre 2026 pour offrir un compagnon Valorant rapide, sans pub et open-source adapté à iOS moderne et au sideloading. Depuis, l'app s'est transformée avec 12 widgets interactifs, Crosshair Studio, Act Wrapped, Head-to-Head, Warmup Routine, traductions complètes EN/FR/ES et des builds natifs légers — dans le respect du travail original de Julian et de la communauté ValorantClientAPI.",
    story_cta: "Voir le changelog complet →",
    story_stat_langs: "Langues",
    story_stat_ads: "Pubs & traceurs",
  }
};

let currentLang = "en";

function setLang(lang) {
  currentLang = lang;
  document.documentElement.lang = lang;
  document.querySelectorAll(".lang-btn").forEach(btn => {
    btn.classList.toggle("active", btn.dataset.lang === lang);
  });
  document.querySelectorAll("[data-i18n]").forEach(el => {
    const key = el.dataset.i18n;
    if (i18n[lang][key]) {
      el.textContent = i18n[lang][key];
    }
  });
}

document.querySelectorAll(".lang-btn").forEach(btn => {
  btn.addEventListener("click", () => setLang(btn.dataset.lang));
});

// Phone screenshot switcher
const phoneImg = document.getElementById("phone-preview-img");
document.querySelectorAll(".phone-tab").forEach(tab => {
  tab.addEventListener("click", () => {
    document.querySelectorAll(".phone-tab").forEach(t => t.classList.remove("active"));
    tab.classList.add("active");
    phoneImg.src = `./assets/shot-${tab.dataset.shot}.webp`;
    phoneImg.alt = tab.textContent;
  });
});

// Install tabs
document.querySelectorAll(".tab-btn").forEach(btn => {
  btn.addEventListener("click", () => {
    document.querySelectorAll(".tab-btn").forEach(b => b.classList.remove("active"));
    document.querySelectorAll(".tab-panel").forEach(p => p.classList.remove("active"));
    btn.classList.add("active");
    document.getElementById(`panel-${btn.dataset.tab}`).classList.add("active");
  });
});

// Copy Source URL
const copyBtn = document.getElementById("copy-source-btn");
if (copyBtn) {
  copyBtn.addEventListener("click", async () => {
    try {
      await navigator.clipboard.writeText(SOURCE_URL);
    } catch {
      const inp = document.createElement("input");
      inp.value = SOURCE_URL;
      document.body.appendChild(inp);
      inp.select();
      document.execCommand("copy");
      inp.remove();
    }
    copyBtn.textContent = i18n[currentLang].copied_btn;
    setTimeout(() => {
      copyBtn.textContent = i18n[currentLang].copy_btn;
    }, 1800);
  });
}

// FAQ Accordion
document.querySelectorAll(".faq-q").forEach(q => {
  q.addEventListener("click", () => {
    q.parentElement.classList.toggle("open");
  });
});

// Lightbox
const lightbox = document.getElementById("lightbox");
const lightboxImg = document.getElementById("lightbox-img");
if (lightbox && lightboxImg) {
  document.querySelectorAll(".shot-card").forEach(card => {
    card.addEventListener("click", () => {
      lightboxImg.src = card.querySelector("img").src;
      lightbox.classList.add("open");
    });
  });
  lightbox.addEventListener("click", () => lightbox.classList.remove("open"));
  document.addEventListener("keydown", e => {
    if (e.key === "Escape") lightbox.classList.remove("open");
  });
}

// Fetch latest release tag, direct IPA links, sizes, and repo stars
Promise.all([
  fetch("https://api.github.com/repos/TMaume/Recon-Bolt-Revived/releases/latest").then(r => (r.ok ? r.json() : null)),
  fetch("https://api.github.com/repos/TMaume/Recon-Bolt-Revived").then(r => (r.ok ? r.json() : null))
])
  .then(([rel, repo]) => {
    if (rel && rel.tag_name) {
      const vb = document.getElementById("version-badge");
      if (vb) vb.textContent = rel.tag_name;
      const assets = rel.assets || [];
      const nw = assets.find(a => a.name.endsWith("-NoWidgets.ipa"));
      const w = assets.find(a => a.name.endsWith("-Widgets.ipa"));
      const btnNw = document.getElementById("btn-nowidgets");
      const sizeNw = document.getElementById("size-nowidgets");
      if (nw && btnNw && sizeNw) {
        btnNw.href = nw.browser_download_url;
        sizeNw.textContent = `(${(nw.size / 1048576).toFixed(0)} MB)`;
      }
      const btnW = document.getElementById("btn-widgets");
      const sizeW = document.getElementById("size-widgets");
      if (w && btnW && sizeW) {
        btnW.href = w.browser_download_url;
        sizeW.textContent = `(${(w.size / 1048576).toFixed(0)} MB)`;
      }
      const totalDl = assets.reduce((sum, a) => sum + (a.download_count || 0), 0);
      const starsBadge = document.getElementById("stars-badge");
      const dlBadge = document.getElementById("dl-badge");
      const statsPill = document.getElementById("stats-pill");
      if (repo && typeof repo.stargazers_count === "number" && starsBadge && dlBadge && statsPill) {
        starsBadge.textContent = repo.stargazers_count;
        dlBadge.textContent = `${totalDl} (${rel.tag_name})`;
        statsPill.style.display = "inline-flex";
      }
    }
  })
  .catch(() => {});

// Mobile hamburger menu
const menuToggle = document.getElementById("menu-toggle");
const mobileDrawer = document.getElementById("mobile-drawer");
if (menuToggle && mobileDrawer) {
  menuToggle.addEventListener("click", () => mobileDrawer.classList.toggle("open"));
  mobileDrawer.querySelectorAll("a").forEach(a => {
    a.addEventListener("click", () => mobileDrawer.classList.remove("open"));
  });
}

// Setup Wizard
const wizState = { os: "win", ios: "17plus", prio: "widgets" };
let wizTargetTab = "iloader";

function updateWizard() {
  const { ios, prio } = wizState;
  let tool = "iloader", tab = "iloader", build = "Widgets (2 App IDs)";
  if (ios === "ts") {
    tool = "TrollStore 2";
    tab = "trollstore";
    build = "Widgets IPA (Permanent)";
  } else if (prio === "slots") {
    tool = "LiveContainer";
    tab = "livecontainer";
    build = "NoWidgets IPA";
  } else if (wizState.os === "none") {
    tool = "SideStore + LocalDevVPN";
    tab = "sidestore";
    build = prio === "widgets" ? "Widgets (2 App IDs)" : "NoWidgets (1 App ID)";
  } else {
    tool = "iloader";
    tab = "iloader";
    build = prio === "widgets" ? "Widgets (2 App IDs)" : "NoWidgets (1 App ID)";
  }
  wizTargetTab = tab;
  const out = document.getElementById("wizard-output");
  if (out) {
    out.innerHTML = currentLang === "fr"
      ? `Recommandé : <strong>${tool}</strong> avec <strong>${build}</strong>`
      : `Recommended: <strong>${tool}</strong> with <strong>${build}</strong>`;
  }
}

document.querySelectorAll(".wizard-opts").forEach(group => {
  const key = group.dataset.wkey;
  group.querySelectorAll(".wizard-opt").forEach(btn => {
    btn.addEventListener("click", () => {
      group.querySelectorAll(".wizard-opt").forEach(b => b.classList.remove("active"));
      btn.classList.add("active");
      wizState[key] = btn.dataset.wval;
      updateWizard();
    });
  });
});

// Collapsible install guide
const installBox = document.getElementById("install-box");
const installToggle = document.getElementById("install-toggle");
const installToggleLabel = document.getElementById("install-toggle-label");

function setInstallOpen(open) {
  if (!installBox || !installToggle || !installToggleLabel) return;
  installBox.classList.toggle("open", open);
  installToggle.setAttribute("aria-expanded", String(open));
  installToggleLabel.textContent = open ? i18n[currentLang].inst_hide : i18n[currentLang].inst_show;
}

if (installToggle) {
  installToggle.addEventListener("click", () => {
    setInstallOpen(!installBox.classList.contains("open"));
  });
}

const wizJump = document.getElementById("wizard-jump");
if (wizJump) {
  wizJump.addEventListener("click", () => {
    setInstallOpen(true);
    const tabBtn = document.querySelector(`.tab-btn[data-tab="${wizTargetTab}"]`);
    if (tabBtn) tabBtn.click();
    installBox?.scrollIntoView({ behavior: "smooth", block: "start" });
  });
}

// Auto-detect browser language
if ((navigator.language || "").toLowerCase().startsWith("fr")) {
  setLang("fr");
}
updateWizard();
if (installToggle) setInstallOpen(false);

// Re-render wizard & toggle text on language change
document.querySelectorAll(".lang-btn").forEach(btn => {
  btn.addEventListener("click", () => {
    updateWizard();
    setInstallOpen(installBox?.classList.contains("open") || false);
  });
});

// Interactive step checklist & sub-accordion
document.querySelectorAll(".step-card").forEach(card => {
  card.addEventListener("click", () => card.classList.toggle("done"));
});

document.querySelectorAll(".sub-accordion-btn").forEach(btn => {
  btn.addEventListener("click", () => btn.parentElement.classList.toggle("open"));
});
