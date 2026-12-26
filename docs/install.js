const SOURCE_URL = "https://raw.githubusercontent.com/TMaume/Recon-Bolt-Revived/main/source.json";

const STRINGS = {
  en: {
    nav_home: "Home",
    nav_features: "Features",
    nav_screenshots: "Screenshots",
    nav_faq: "FAQ",
    nav_install: "Install",
    nav_changelog: "Changelog",
    back_home: "← Back to Home",
    hero_live: "Latest Release:",
    hero_free: "Free & Open-Source",
    hero_title: "Installation Guide",
    hero_sub: "Everything you need to install, refresh, and update Recon Bolt Revived on your iPhone or iPad — including Widgets support on free Apple IDs.",
    cta_altdirect: "Add via AltDirect",
    cta_sidestore: "Add to SideStore",
    cta_altstore: "Add to AltStore",
    cta_ipa: "Download IPA",
    source_label: "Source URL",
    copy_btn: "Copy",
    copied_btn: "Copied!",
    toc_title: "On this page",
    toc_1: "Choose Your IPA",
    toc_2: "Quick Recommender",
    toc_3: "Step-by-Step Guides",
    toc_4: "Post-Install & Backups",
    toc_5: "Troubleshooting",
    builds_kicker: "Choose Your IPA",
    builds_title: "Two Builds — Same Core App",
    builds_sub: "Pick the build that matches your sideloading tool and weekly free Apple ID App ID quota.",
    b1_tag: "Saves App IDs",
    b1_t: "No Widgets (1 App ID)",
    b1_p: "Complete Recon Bolt Revived app without the WidgetKit extension — ideal for strict App ID limits or LiveContainer.",
    b1_l1: "Uses only 1 App ID out of your 10/week free Apple ID limit",
    b1_l2: "Best choice for standalone Sideloadly (free Apple ID) & LiveContainer",
    b1_l3: "All Career, Store, Notifications, Live Match, Studio & Hub features included",
    b1_btn: "Download NoWidgets IPA",
    b2_tag: "Full Experience",
    b2_t: "With Widgets (2 App IDs)",
    b2_p: "Main app + all 12 interactive Home & Lock Screen Widgets (Store, Rank, Battle Pass, Session Recap & more).",
    b2_l1: "Works natively with TrollStore & paid Apple Developer accounts",
    b2_l2: "Supports ALTAppGroups remapping on SideStore, AltStore & iloader",
    b2_l3: "Pro trick: install once with iloader, then auto-refresh weekly with Sideloadly",
    b2_btn: "Download Widgets IPA",
    tbl_method: "Method",
    tbl_os: "Platform",
    tbl_widgets: "Widgets",
    tbl_refresh: "Refresh",
    tbl_ids: "App IDs",
    badge_pro: "Best Auto-Refresh",
    badge_pcless: "No PC",
    ref_auto_wifi: "Auto Wi-Fi (7 days)",
    ref_usb: "USB (7 days)",
    ref_vpn: "LocalDevVPN (7 days)",
    ref_wifi_alt: "Wi-Fi AltServer (7 days)",
    ref_perm: "Permanent (Never)",
    ref_lc: "Host only (7 days)",
    wiz_kicker: "Not Sure?",
    wiz_title: "Quick Recommender",
    wiz_sub: "Answer 3 quick questions and we will jump you straight to the best guide.",
    wiz_q1: "1. Your Computer",
    wiz_q2: "2. iOS Version",
    wiz_q3: "3. What Matters Most?",
    wiz_none: "iPhone Only",
    wiz_p_auto: "Widgets + Auto-Refresh",
    wiz_p_w: "Widgets (Simple)",
    wiz_p_s: "Save App IDs",
    wiz_p_3: "Bypass 3-App Limit",
    wiz_jump: "Jump to Guide ↓",
    meth_kicker: "Step-by-Step Guides",
    meth_title: "Pick Your Installation Method",
    meth_sub: "Click any step card as you complete it to track your progress.",
    tab_combo_sub: "Widgets + Auto-Refresh",
    tab_ss_sub: "PC-Less Refresh",
    tab_ts_sub: "Permanent",
    tab_lc_sub: "0 Extra Slots",
    post_kicker: "After Installing",
    post_title: "First Launch, Updates & Backups",
    post_sub: "Four quick essentials to get the most out of Recon Bolt Revived and never lose your data.",
    p1_t: "Developer Mode & Trust",
    p1_p: "On iOS 16+, enable Settings → Privacy & Security → Developer Mode (reboot once), then trust your Apple ID certificate in Settings → General → VPN & Device Management.",
    p2_t: "Login & Store Notifications",
    p2_p: "Sign in via Riot's isolated WKWebView (supports 2FA). Then open Settings → Notifications to enable Daily Store & Night Market reminders and Quiet Hours.",
    p3_t: "Updating Without Data Loss",
    p3_p: "Never uninstall before updating. Install the new .ipa using the exact same Bundle ID & Apple ID (or tap Update in SideStore/AltStore) to keep your Shop History, Wishlist, and Crosshairs.",
    p4_t: "Encrypted .rbbackup Archives",
    p4_p: "Use Settings → Backups to export encrypted .rbbackup files (up to 1.5 GiB, weekly/monthly splits, batch import) before changing Apple IDs or switching devices.",
    tr_kicker: "Need Help?",
    tr_title: "Common Questions & Troubleshooting",
    tr_sub: "Still stuck? Join our Discord server and we'll help you get up and running.",
    help_t: "Still need help?",
    help_p: "Ask in our community Discord or open an issue on GitHub.",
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
    nav_screenshots: "Captures",
    nav_faq: "FAQ",
    nav_install: "Installation",
    nav_changelog: "Changelog",
    back_home: "← Retour à l'accueil",
    hero_live: "Dernière version :",
    hero_free: "Gratuit & Open-Source",
    hero_title: "Guide d'installation",
    hero_sub: "Tout ce qu'il faut pour installer, rafraîchir et mettre à jour Recon Bolt Revived sur iPhone ou iPad — y compris les Widgets avec un compte Apple gratuit.",
    cta_altdirect: "Ajouter via AltDirect",
    cta_sidestore: "Ajouter à SideStore",
    cta_altstore: "Ajouter à AltStore",
    cta_ipa: "Télécharger l'IPA",
    source_label: "URL de la source",
    copy_btn: "Copier",
    copied_btn: "Copié !",
    toc_title: "Sur cette page",
    toc_1: "Choisir son IPA",
    toc_2: "Recommandation rapide",
    toc_3: "Guides étape par étape",
    toc_4: "Après l'installation",
    toc_5: "Dépannage",
    builds_kicker: "Choisir votre IPA",
    builds_title: "Deux versions — La même app complète",
    builds_sub: "Sélectionnez la variante adaptée à votre outil de sideloading et à votre quota hebdomadaire d'App IDs.",
    b1_tag: "Économise les App IDs",
    b1_t: "No Widgets (1 App ID)",
    b1_p: "L'application Recon Bolt Revived complète sans l'extension WidgetKit — idéal pour économiser vos App IDs ou LiveContainer.",
    b1_l1: "Utilise seulement 1 App ID sur votre limite de 10/semaine (compte gratuit)",
    b1_l2: "Meilleur choix pour Sideloadly seul (compte gratuit) et LiveContainer",
    b1_l3: "Toutes les fonctions Carrière, Boutique, Notifications, Live, Studio et Hub incluses",
    b1_btn: "Télécharger NoWidgets IPA",
    b2_tag: "Expérience complète",
    b2_t: "With Widgets (2 App IDs)",
    b2_p: "App principale + les 12 widgets interactifs Écran d'accueil & Verrouillé (Boutique, Rang, Passe, Récap…).",
    b2_l1: "Fonctionne nativement avec TrollStore et comptes Apple Developer payants",
    b2_l2: "Compatible remapping ALTAppGroups sur SideStore, AltStore et iloader",
    b2_l3: "Astuce pro : 1re install avec iloader, puis refresh auto chaque semaine via Sideloadly",
    b2_btn: "Télécharger Widgets IPA",
    tbl_method: "Méthode",
    tbl_os: "Plateforme",
    tbl_widgets: "Widgets",
    tbl_refresh: "Refresh",
    tbl_ids: "App IDs",
    badge_pro: "Meilleur auto-refresh",
    badge_pcless: "Sans PC",
    ref_auto_wifi: "Auto Wi-Fi (7 jours)",
    ref_usb: "USB (7 jours)",
    ref_vpn: "LocalDevVPN (7 jours)",
    ref_wifi_alt: "Wi-Fi AltServer (7 jours)",
    ref_perm: "Permanent (Jamais)",
    ref_lc: "Hôte seul (7 jours)",
    wiz_kicker: "Un doute ?",
    wiz_title: "Assistant rapide",
    wiz_sub: "Répondez à 3 questions pour ouvrir directement le guide le plus adapté.",
    wiz_q1: "1. Votre ordinateur",
    wiz_q2: "2. Version iOS",
    wiz_q3: "3. Votre priorité",
    wiz_none: "iPhone uniquement",
    wiz_p_auto: "Widgets + Auto-Refresh",
    wiz_p_w: "Widgets (Simple)",
    wiz_p_s: "Économiser les App IDs",
    wiz_p_3: "Contourner la limite de 3 apps",
    wiz_jump: "Ouvrir le guide ↓",
    meth_kicker: "Guides étape par étape",
    meth_title: "Choisissez votre méthode d'installation",
    meth_sub: "Cliquez sur une étape une fois terminée pour suivre votre progression.",
    tab_combo_sub: "Widgets + Auto-Refresh",
    tab_ss_sub: "Refresh sans PC",
    tab_ts_sub: "Permanent",
    tab_lc_sub: "0 slot en plus",
    post_kicker: "Après l'installation",
    post_title: "Premier lancement, mises à jour & sauvegardes",
    post_sub: "Les 4 réflexes essentiels pour profiter à fond de l'app et ne jamais perdre vos données.",
    p1_t: "Mode développeur & certificat",
    p1_p: "Sur iOS 16+, activez Réglages → Confidentialité et sécurité → Mode développeur (1 redémarrage), puis faites confiance au certificat dans Réglages → Général → VPN et gestion de l'appareil.",
    p2_t: "Connexion & notifications Boutique",
    p2_p: "Connectez-vous via la WKWebView isolée de Riot (compatible 2FA). Activez ensuite les rappels Boutique & Marché Nocturne et les Heures silencieuses dans les Réglages.",
    p3_t: "Mettre à jour sans rien perdre",
    p3_p: "Ne désinstallez jamais l'app avant de mettre à jour : installez le nouvel .ipa avec le même Bundle ID et compte Apple (ou appuyez sur Mettre à jour dans SideStore/AltStore).",
    p4_t: "Sauvegardes .rbbackup chiffrées",
    p4_p: "Allez dans Réglages → Sauvegardes pour exporter des archives .rbbackup chiffrées (jusqu'à 1,5 Go, découpage semaine/mois, import par lot) avant de changer d'appareil ou d'Apple ID.",
    tr_kicker: "Besoin d'aide ?",
    tr_title: "Questions fréquentes & dépannage",
    tr_sub: "Toujours bloqué ? Rejoignez notre Discord pour obtenir de l'aide rapidement.",
    help_t: "Encore besoin d'aide ?",
    help_p: "Posez votre question sur notre serveur Discord ou ouvrez une issue GitHub.",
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

const GUIDES = {
  "iloader-sideloadly": {
    ipa: "Widgets IPA",
    time: "~4 min",
    levelEn: "Recommended Combo",
    levelFr: "Combo recommandé",
    titleEn: "iloader → Sideloadly (Widgets + Automatic Wi-Fi Refresh)",
    titleFr: "iloader → Sideloadly (Widgets + Refresh auto Wi-Fi)",
    descEn: "Sideloadly alone cannot remap ALTAppGroups on a free Apple ID, which breaks widgets. Doing the very first install with iloader sets up the App Group properly — then installing over it with Sideloadly keeps widgets working and gives you automatic background Wi-Fi refreshes every 7 days.",
    descFr: "Sideloadly seul ne sait pas remapper ALTAppGroups sur un compte Apple gratuit, ce qui empêche les widgets de fonctionner. En faisant la toute première installation via iloader, l'App Group est correctement créé : il suffit ensuite de réinstaller par-dessus avec Sideloadly pour garder les widgets et profiter du refresh Wi-Fi automatique chaque semaine.",
    reqEn: "Windows or macOS · Free Apple ID · USB cable (once) · Recon_Bolt-*-Widgets.ipa · 2 App IDs",
    reqFr: "Windows ou macOS · Compte Apple gratuit · Câble USB (1 fois) · Recon_Bolt-*-Widgets.ipa · 2 App IDs",
    steps: [
      {
        time: "~1 min",
        tEn: "Download both tools and the Widgets IPA",
        tFr: "Téléchargez les deux outils et l'IPA Widgets",
        pEn: "Install iloader and Sideloadly on your Windows PC or Mac, then download the latest Recon_Bolt-v2.7.1-Widgets.ipa from the button above.",
        pFr: "Installez iloader et Sideloadly sur votre PC Windows ou Mac, puis téléchargez le dernier Recon_Bolt-v2.7.1-Widgets.ipa via le bouton ci-dessus."
      },
      {
        time: "~1 min",
        tEn: "First install with iloader (creates ALTAppGroups)",
        tFr: "Première installation via iloader (crée ALTAppGroups)",
        pEn: "Connect your iPhone via USB, sign in with your Apple ID in iloader, and install Recon_Bolt-v2.7.1-Widgets.ipa. Open the app once, log in to Riot, and verify your widgets appear in the iOS widget gallery.",
        pFr: "Branchez votre iPhone en USB, connectez votre compte Apple dans iloader et installez Recon_Bolt-v2.7.1-Widgets.ipa. Ouvrez l'app une fois, connectez-vous à Riot et vérifiez que vos widgets s'affichent."
      },
      {
        time: "~1 min",
        tEn: "Install over it in Sideloadly (same Apple ID & Bundle ID)",
        tFr: "Réinstallez par-dessus avec Sideloadly (même compte & Bundle ID)",
        pEn: "Do NOT uninstall the app. Open Sideloadly, drop the exact same Widgets IPA, use the exact same Apple ID, keep the default Bundle ID (do not change or randomize it), and click Start.",
        pFr: "Ne désinstallez SURTOUT PAS l'app. Ouvrez Sideloadly, glissez le même IPA Widgets, utilisez le même compte Apple, laissez le Bundle ID intact (ne le modifiez pas) et cliquez sur Start."
      },
      {
        time: "~30 sec",
        tEn: "Enable Automatic Wi-Fi Refresh",
        tFr: "Activez le refresh Wi-Fi automatique",
        pEn: "In Sideloadly, keep your iPhone enrolled for Wi-Fi sideloading and leave Auto Refresh enabled. Every time your phone and computer share the same Wi-Fi, Sideloadly renews Recon Bolt Revived silently before the 7-day expiry — with all 12 widgets still working.",
        pFr: "Dans Sideloadly, laissez votre iPhone activé en Wi-Fi et l'option Auto Refresh cochée. Dès que votre iPhone et votre ordinateur sont sur le même Wi-Fi, l'app se renouvelle automatiquement avant les 7 jours — avec tous les widgets actifs."
      }
    ],
    noteType: "tip",
    noteEn: "Important: If you ever delete the app or change your Apple ID, simply repeat Step 2 once with iloader to recreate the ALTAppGroups container before resuming Sideloadly auto-refresh.",
    noteFr: "Important : si vous supprimez l'app ou changez d'Apple ID, refaites simplement l'étape 2 une fois avec iloader pour recréer le conteneur ALTAppGroups avant de reprendre le refresh Sideloadly."
  },
  iloader: {
    ipa: "Widgets / NoWidgets",
    time: "~2 min",
    levelEn: "Easiest USB Method",
    levelFr: "Méthode USB la plus simple",
    titleEn: "iloader (Windows, macOS & Linux)",
    titleFr: "iloader (Windows, macOS & Linux)",
    descEn: "Fast, open-source cross-platform sideloader with automatic ALTAppGroups remapping — works cleanly with both Widgets and NoWidgets IPAs on all three desktop OSes.",
    descFr: "Outil open-source rapide et multiplateforme avec remapping automatique ALTAppGroups — fonctionne aussi bien avec la version Widgets que NoWidgets sur Windows, macOS et Linux.",
    reqEn: "iOS 16.0+ · Windows, macOS, or Linux · USB cable · Free or Paid Apple ID",
    reqFr: "iOS 16.0+ · Windows, macOS ou Linux · Câble USB · Compte Apple gratuit ou payant",
    steps: [
      {
        time: "~1 min",
        tEn: "Install iloader & download your IPA",
        tFr: "Installez iloader et téléchargez l'IPA",
        pEn: "Download iloader from GitHub (nab138/iloader) and grab Recon_Bolt-v2.7.1-Widgets.ipa (2 App IDs) or NoWidgets.ipa (1 App ID) above.",
        pFr: "Téléchargez iloader depuis GitHub (nab138/iloader) ainsi que Recon_Bolt-v2.7.1-Widgets.ipa (2 App IDs) ou NoWidgets.ipa (1 App ID)."
      },
      {
        time: "~1 min",
        tEn: "Connect iPhone & sideload",
        tFr: "Branchez l'iPhone et installez",
        pEn: "Unlock your iPhone, tap Trust This Computer, sign in to your Apple ID inside iloader, select the .ipa file, and click Install. ALTAppGroups is remapped automatically for widgets.",
        pFr: "Déverrouillez l'iPhone, acceptez Faire confiance à cet ordinateur, connectez votre compte Apple dans iloader, choisissez le fichier .ipa et lancez l'installation."
      },
      {
        time: "~30 sec",
        tEn: "Enable Developer Mode & trust certificate",
        tFr: "Activez le Mode développeur et validez le certificat",
        pEn: "Go to Settings → Privacy & Security → Developer Mode (enable & reboot), then Settings → General → VPN & Device Management to trust your Apple ID.",
        pFr: "Allez dans Réglages → Confidentialité et sécurité → Mode développeur (redémarrage), puis Réglages → Général → VPN et gestion de l'appareil pour approuver votre compte."
      }
    ],
    code: "xtool install --usb Recon_Bolt-v2.7.1-Widgets.ipa",
    codeLabelEn: "Linux terminal alternative (xtool):",
    codeLabelFr: "Alternative terminal sous Linux (xtool) :",
    noteType: "info",
    noteEn: "Want automatic weekly Wi-Fi refreshes with Widgets? Switch to the iloader → Sideloadly tab right above.",
    noteFr: "Envie du refresh Wi-Fi automatique chaque semaine avec les widgets ? Consultez l'onglet iloader → Sideloadly juste au-dessus."
  },
  sidestore: {
    ipa: "Widgets / NoWidgets",
    time: "~4 min",
    levelEn: "No PC After Setup",
    levelFr: "Sans PC après setup",
    titleEn: "SideStore + LocalDevVPN (PC-Less Refresh)",
    titleFr: "SideStore + LocalDevVPN (Refresh sans PC)",
    descEn: "Best option if you want to refresh Recon Bolt Revived directly on your iPhone every 7 days over Wi-Fi without turning on a computer.",
    descFr: "La meilleure solution pour renouveler Recon Bolt Revived directement depuis votre iPhone tous les 7 jours sans avoir besoin d'allumer un ordinateur.",
    reqEn: "iOS 16.0+ · SideStore + LocalDevVPN (App Store) · Pairing file (PC/Mac once)",
    reqFr: "iOS 16.0+ · SideStore + LocalDevVPN (App Store) · Fichier de pairing (PC/Mac 1 fois)",
    steps: [
      {
        time: "~2 min",
        tEn: "Set up SideStore & LocalDevVPN once",
        tFr: "Configurez SideStore et LocalDevVPN (1 fois)",
        pEn: "Install SideStore using iloader or AltServer, import your pairing file, and install LocalDevVPN from the App Store.",
        pFr: "Installez SideStore avec iloader ou AltServer, importez votre fichier de pairing et installez LocalDevVPN depuis l'App Store."
      },
      {
        time: "~30 sec",
        tEn: "Add the Recon Bolt Revived source",
        tFr: "Ajoutez la source officielle",
        pEn: "Turn on LocalDevVPN, then tap Add to SideStore at the top of this page (or open SideStore → Sources → + and paste our source.json URL).",
        pFr: "Activez LocalDevVPN puis touchez Ajouter à SideStore en haut de la page (ou SideStore → Sources → + en collant l'URL source.json)."
      },
      {
        time: "~1 min",
        tEn: "Pick your build and install",
        tFr: "Choisissez votre build et installez",
        pEn: "In SideStore, select either With Widgets (2 App IDs) for all 12 widgets or No Widgets (1 App ID) to save App IDs, and tap Free / Install.",
        pFr: "Dans SideStore, sélectionnez With Widgets (2 App IDs) ou No Widgets (1 App ID) puis appuyez sur Installer."
      },
      {
        time: "~20 sec",
        tEn: "Refresh weekly (or automate with Shortcuts)",
        tFr: "Renouvelez chaque semaine (ou via Raccourcis)",
        pEn: "Turn on LocalDevVPN and tap Refresh All in SideStore every 7 days. Tip: create a weekly iOS Shortcuts automation to open LocalDevVPN and refresh automatically.",
        pFr: "Activez LocalDevVPN et appuyez sur Refresh All tous les 7 jours — ou créez une automatisation hebdomadaire dans l'app Raccourcis d'iOS."
      }
    ],
    noteType: "tip",
    noteEn: "Keep an eye on notifications: adding our source gives you 1-tap updates inside SideStore whenever a new version drops.",
    noteFr: "En ajoutant notre source, les nouvelles versions s'affichent directement dans SideStore pour une mise à jour en 1 clic."
  },
  altstore: {
    ipa: "Widgets / NoWidgets",
    time: "~3 min",
    levelEn: "Classic Wi-Fi Setup",
    levelFr: "Installation Wi-Fi classique",
    titleEn: "AltStore Classic (Windows & macOS)",
    titleFr: "AltStore Classic (Windows & macOS)",
    descEn: "Reliable official AltStore experience with automatic background Wi-Fi refresh whenever AltServer is running on your home network.",
    descFr: "L'expérience officielle AltStore avec renouvellement automatique en Wi-Fi dès qu'AltServer tourne sur votre réseau local.",
    reqEn: "iOS 16.0+ · AltServer on Windows/macOS · Same Wi-Fi network or USB",
    reqFr: "iOS 16.0+ · AltServer sur Windows/macOS · Même réseau Wi-Fi ou câble USB",
    steps: [
      {
        time: "~2 min",
        tEn: "Install AltServer & AltStore",
        tFr: "Installez AltServer et AltStore",
        pEn: "Download AltServer on your Mac or Windows PC (with iTunes/iCloud non-Store version on Windows), connect via USB, and install AltStore on your iPhone.",
        pFr: "Installez AltServer sur Mac ou PC (avec iTunes/iCloud version classique sur Windows), branchez l'iPhone en USB et installez AltStore."
      },
      {
        time: "~30 sec",
        tEn: "Add Recon Bolt Revived source",
        tFr: "Ajoutez la source Recon Bolt Revived",
        pEn: "Tap Add to AltStore above, or open AltStore → Browse → Sources → + and paste our source.json URL.",
        pFr: "Touchez Ajouter à AltStore ci-dessus, ou ouvrez AltStore → Parcourir → Sources → + et collez l'URL source.json."
      },
      {
        time: "~1 min",
        tEn: "Install with Widgets support",
        tFr: "Installez (Widgets supportés)",
        pEn: "Keep AltServer running on the same Wi-Fi, choose With Widgets (2 App IDs) or No Widgets (1 App ID), and tap Install. AltStore remaps ALTAppGroups properly.",
        pFr: "Laissez AltServer ouvert sur le même Wi-Fi, choisissez With Widgets (2 App IDs) ou No Widgets (1 App ID) et lancez l'installation."
      },
      {
        time: "Auto",
        tEn: "Automatic Wi-Fi refresh & updates",
        tFr: "Refresh Wi-Fi et mises à jour automatiques",
        pEn: "AltStore refreshes Recon Bolt Revived silently whenever your computer is awake on the same Wi-Fi network.",
        pFr: "AltStore renouvelle automatiquement l'application dès que votre ordinateur est allumé sur le même Wi-Fi."
      }
    ],
    noteType: "info",
    noteEn: "Remember: AltStore itself occupies 1 of your 3 active app slots on a free Apple ID.",
    noteFr: "Rappel : AltStore lui-même occupe 1 de vos 3 slots d'applications actives sur un compte Apple gratuit."
  },
  trollstore: {
    ipa: "Widgets IPA",
    time: "~1 min",
    levelEn: "Best Overall (iOS 16–17.0)",
    levelFr: "Idéal (iOS 16–17.0)",
    titleEn: "TrollStore 2 (Permanent Signing, Zero Limits)",
    titleFr: "TrollStore 2 (Signature permanente, zéro limite)",
    descEn: "If your device is on a TrollStore-compatible iOS version, this is the absolute best experience: permanent signing, native widgets, no Apple ID, and no 7-day refreshes ever.",
    descFr: "Si votre appareil est compatible TrollStore, c'est la meilleure expérience possible : signature permanente, widgets natifs, aucun compte Apple et aucun refresh tous les 7 jours.",
    reqEn: "iOS 16.0 – 16.6.1 or iOS 17.0 with TrollStore 2 installed",
    reqFr: "iOS 16.0 – 16.6.1 ou iOS 17.0 avec TrollStore 2 installé",
    steps: [
      {
        time: "~30 sec",
        tEn: "Download the Widgets IPA",
        tFr: "Téléchargez l'IPA Widgets",
        pEn: "Download Recon_Bolt-v2.7.1-Widgets.ipa directly from this page (or add our source inside TrollApps / Feather).",
        pFr: "Téléchargez Recon_Bolt-v2.7.1-Widgets.ipa depuis cette page (ou ajoutez notre source dans TrollApps / Feather)."
      },
      {
        time: "~20 sec",
        tEn: "Open & install with TrollStore",
        tFr: "Ouvrez et installez dans TrollStore",
        pEn: "Tap Share → TrollStore on the downloaded .ipa file and confirm Install. CoreTrust permanent signing applies immediately.",
        pFr: "Appuyez sur Partager → TrollStore sur le fichier .ipa téléchargé puis confirmez l'installation."
      },
      {
        time: "Done",
        tEn: "Enjoy zero expiry & native widgets",
        tFr: "Profitez sans expiration ni limite",
        pEn: "All 12 Home & Lock Screen widgets work natively with zero App ID limits and zero weekly refreshes.",
        pFr: "Les 12 widgets Écran d'accueil & Verrouillé fonctionnent nativement sans limite d'App ID ni renouvellement."
      }
    ],
    noteType: "tip",
    noteEn: "TrollStore does not count toward Apple's 3-app or 10 App ID limits.",
    noteFr: "TrollStore ne compte ni dans la limite de 3 apps actives ni dans celle des 10 App IDs hebdomadaires."
  },
  livecontainer: {
    ipa: "NoWidgets IPA",
    time: "~2 min",
    levelEn: "Bypass 3-App Limit",
    levelFr: "Contourne la limite de 3 apps",
    titleEn: "LiveContainer (Run Without Spending an App Slot)",
    titleFr: "LiveContainer (Exécuter sans utiliser de slot d'app)",
    descEn: "Already hit Apple's 3-active-app limit on a free Apple ID? Run Recon Bolt Revived as a guest app inside LiveContainer — only LiveContainer itself needs to be signed.",
    descFr: "Vous avez déjà atteint la limite de 3 apps actives d'Apple ? Lancez Recon Bolt Revived en tant qu'app invitée dans LiveContainer — seul LiveContainer a besoin d'être signé.",
    reqEn: "LiveContainer installed via SideStore or AltStore · Recon_Bolt-*-NoWidgets.ipa",
    reqFr: "LiveContainer installé via SideStore ou AltStore · Recon_Bolt-*-NoWidgets.ipa",
    steps: [
      {
        time: "~30 sec",
        tEn: "Add source or download NoWidgets IPA",
        tFr: "Ajoutez la source ou téléchargez NoWidgets",
        pEn: "Add our source.json inside LiveContainer's Sources tab, or download Recon_Bolt-v2.7.1-NoWidgets.ipa from the button above.",
        pFr: "Ajoutez source.json dans l'onglet Sources de LiveContainer, ou téléchargez Recon_Bolt-v2.7.1-NoWidgets.ipa."
      },
      {
        time: "~1 min",
        tEn: "Import into LiveContainer",
        tFr: "Importez dans LiveContainer",
        pEn: "Tap the + button in LiveContainer, pick the NoWidgets IPA, and wait a few seconds for import to complete.",
        pFr: "Appuyez sur + dans LiveContainer, sélectionnez le fichier NoWidgets IPA et patientez quelques secondes."
      },
      {
        time: "~10 sec",
        tEn: "Launch & refresh only LiveContainer",
        tFr: "Lancez et rafraîchissez uniquement LiveContainer",
        pEn: "Tap Recon Bolt Revived inside LiveContainer to open it. Only LiveContainer needs to be refreshed every 7 days.",
        pFr: "Touchez Recon Bolt Revived dans LiveContainer pour l'ouvrir. Seul LiveContainer doit être rafraîchi tous les 7 jours."
      }
    ],
    noteType: "warn",
    noteEn: "Limitation: Guest apps inside LiveContainer cannot expose standalone Home or Lock Screen widgets. Always use the NoWidgets IPA here, or install the Widgets build directly if you want widgets.",
    noteFr: "Limitation : les apps lancées dans LiveContainer ne peuvent pas exposer de widgets sur l'écran d'accueil ou verrouillé. Utilisez toujours l'IPA NoWidgets dans LiveContainer."
  },
  sideloadly: {
    ipa: "NoWidgets IPA",
    time: "~2 min",
    levelEn: "Simple 1-App-ID",
    levelFr: "Simple (1 App ID)",
    titleEn: "Sideloadly Standalone (NoWidgets)",
    titleFr: "Sideloadly seul (NoWidgets)",
    descEn: "Quickest Windows/macOS install if you don't need Home or Lock Screen widgets and want to save App IDs on a free Apple ID.",
    descFr: "L'installation Windows/macOS la plus rapide si vous n'avez pas besoin des widgets et souhaitez économiser vos App IDs sur un compte Apple gratuit.",
    reqEn: "Windows or macOS · Sideloadly · USB or Wi-Fi · Recon_Bolt-*-NoWidgets.ipa",
    reqFr: "Windows ou macOS · Sideloadly · USB ou Wi-Fi · Recon_Bolt-*-NoWidgets.ipa",
    steps: [
      {
        time: "~30 sec",
        tEn: "Download the NoWidgets IPA",
        tFr: "Téléchargez l'IPA NoWidgets",
        pEn: "Grab Recon_Bolt-v2.7.1-NoWidgets.ipa from the button above so you only use 1 App ID.",
        pFr: "Téléchargez Recon_Bolt-v2.7.1-NoWidgets.ipa via le bouton ci-dessus pour n'utiliser qu'un seul App ID."
      },
      {
        time: "~1 min",
        tEn: "Drag, drop & click Start",
        tFr: "Glissez-déposez puis cliquez sur Start",
        pEn: "Open Sideloadly, connect your iPhone, drop the .ipa file into the window, enter your Apple ID, and click Start.",
        pFr: "Ouvrez Sideloadly, branchez votre iPhone, déposez le fichier .ipa, saisissez votre Apple ID et cliquez sur Start."
      },
      {
        time: "~30 sec",
        tEn: "Trust certificate & enable Wi-Fi refresh",
        tFr: "Approuvez le certificat & activez le Wi-Fi",
        pEn: "On iPhone, enable Developer Mode and trust your Apple ID in Settings → General → VPN & Device Management. Keep Wi-Fi Refresh enabled in Sideloadly.",
        pFr: "Sur iPhone, activez le Mode développeur et approuvez votre compte dans Réglages → Général → VPN et gestion de l'appareil."
      }
    ],
    noteType: "warn",
    noteEn: "Want Widgets + Sideloadly Auto-Refresh on a free Apple ID? Do NOT use standalone Sideloadly for the first install — use the iloader → Sideloadly tab instead.",
    noteFr: "Envie des Widgets + Auto-Refresh Sideloadly sur compte gratuit ? N'utilisez pas Sideloadly seul pour la 1re installation — suivez l'onglet iloader → Sideloadly."
  }
};

const FAQS = [
  {
    qEn: "My widgets stay blank or show \"Log in\" after installing with Sideloadly.",
    qFr: "Mes widgets restent vides ou affichent « Connectez-vous » après Sideloadly.",
    aEn: "Sideloadly cannot remap ALTAppGroups on free Apple IDs. Install the Widgets IPA once using iloader (or SideStore / AltStore), open the app once, and then install over it with Sideloadly (same Apple ID & Bundle ID) to keep widgets working with auto-refresh.",
    aFr: "Sideloadly ne remappe pas ALTAppGroups sur les comptes Apple gratuits. Installez l'IPA Widgets une première fois avec iloader (ou SideStore/AltStore), ouvrez l'app une fois, puis réinstallez par-dessus avec Sideloadly (même Apple ID & Bundle ID)."
  },
  {
    qEn: "I get \"Maximum number of App IDs reached\" (10 App IDs limit).",
    qFr: "J'ai l'erreur « Nombre maximum d'App IDs atteint » (limite de 10).",
    aEn: "Free Apple IDs are limited to 10 new App IDs every rolling 7 days. Use the NoWidgets IPA (uses only 1 App ID instead of 2) or wait until older App IDs expire in your sideloader.",
    aFr: "Les comptes Apple gratuits sont limités à 10 nouveaux App IDs sur 7 jours glissants. Utilisez l'IPA NoWidgets (1 seul App ID au lieu de 2) ou attendez l'expiration d'anciens App IDs."
  },
  {
    qEn: "Developer Mode does not appear in Privacy & Security.",
    qFr: "Le Mode développeur n'apparaît pas dans Confidentialité et sécurité.",
    aEn: "The toggle only appears after you sideload your first app onto the iPhone. Install Recon Bolt Revived first, then reopen Settings → Privacy & Security → Developer Mode.",
    aFr: "L'option n'apparaît qu'après avoir sideloadé au moins une application sur l'iPhone. Installez d'abord Recon Bolt Revived puis revenez dans Réglages → Confidentialité et sécurité → Mode développeur."
  },
  {
    qEn: "Will I lose my Shop History, Wishlist, or Crosshairs when updating?",
    qFr: "Est-ce que je vais perdre mon historique Boutique, Wishlist ou réticules en mettant à jour ?",
    aEn: "No — as long as you do NOT uninstall the app first and keep the same Bundle ID & Apple ID. Export an encrypted .rbbackup file in Settings → Backups beforehand if you want extra peace of mind.",
    aFr: "Non, tant que vous ne désinstallez pas l'app et conservez le même Bundle ID et Apple ID. Vous pouvez aussi exporter une sauvegarde .rbbackup chiffrée dans Réglages → Sauvegardes."
  },
  {
    qEn: "Can I use a burner Apple ID for sideloading?",
    qFr: "Puis-je utiliser un compte Apple secondaire pour sideloader ?",
    aEn: "Yes, many users prefer using a dedicated free Apple ID for sideloading. Just keep using the same Apple ID for updates so your app data stays intact.",
    aFr: "Oui, c'est même courant. Utilisez simplement toujours le même Apple ID secondaire pour les mises à jour afin de préserver vos données."
  }
];

let currentLang = (navigator.language || "").toLowerCase().startsWith("fr") ? "fr" : "en";
let activeTab = "iloader-sideloadly";
let wizTargetTab = "iloader-sideloadly";
const wizState = { os: "win", ios: "17plus", prio: "auto" };

function esc(str) {
  return String(str)
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;");
}

function renderStaticText() {
  const t = STRINGS[currentLang];
  document.documentElement.lang = currentLang;
  document.querySelectorAll(".lang-btn").forEach(btn => {
    btn.classList.toggle("active", btn.dataset.lang === currentLang);
  });
  document.querySelectorAll("[data-i18n]").forEach(el => {
    const key = el.dataset.i18n;
    if (t[key]) el.textContent = t[key];
  });
}

function renderPanel() {
  const host = document.getElementById("ig-panel-host");
  const g = GUIDES[activeTab];
  if (!host || !g) return;

  const isFr = currentLang === "fr";
  const level = isFr ? g.levelFr : g.levelEn;
  const title = isFr ? g.titleFr : g.titleEn;
  const desc = isFr ? g.descFr : g.descEn;
  const req = isFr ? g.reqFr : g.reqEn;
  const note = isFr ? g.noteFr : g.noteEn;
  const reqLabel = isFr ? "Prérequis :" : "Requirements:";
  const ipaLabel = isFr ? "Build :" : "Build:";

  const stepsHtml = g.steps.map((s, idx) => `
    <div class="ig-step-item" role="button" tabindex="0">
      <div class="ig-step-marker">
        <span class="ig-step-num">${idx + 1}</span>
        <span class="ig-step-check">&#10003;</span>
      </div>
      <div class="ig-step-body">
        <div class="ig-step-top">
          <h4>${esc(isFr ? s.tFr : s.tEn)}</h4>
          <span class="step-time">${esc(s.time)}</span>
        </div>
        <p>${esc(isFr ? s.pFr : s.pEn)}</p>
      </div>
    </div>
  `).join("");

  const codeHtml = g.code ? `
    <div class="ig-code-box">
      <div class="ig-code-meta">
        <span>${esc(isFr ? g.codeLabelFr : g.codeLabelEn)}</span>
        <button class="btn btn-ghost btn-sm ig-copy-code" type="button" data-code="${esc(g.code)}">${esc(STRINGS[currentLang].copy_btn)}</button>
      </div>
      <code>${esc(g.code)}</code>
    </div>
  ` : "";

  host.innerHTML = `
    <div class="ig-panel-head">
      <div>
        <div class="ig-panel-badges">
          <span class="ig-mini-badge pro">${esc(level)}</span>
          <span class="ig-meta-pill">${esc(ipaLabel)} <strong>${esc(g.ipa)}</strong></span>
          <span class="ig-meta-pill">${esc(g.time)}</span>
        </div>
        <h3>${esc(title)}</h3>
        <p>${esc(desc)}</p>
      </div>
    </div>
    <div class="prereq-bar ig-prereq">
      <strong>${esc(reqLabel)}</strong> ${esc(req)}
    </div>
    <div class="ig-steps-list">${stepsHtml}</div>
    ${codeHtml}
    <div class="ig-note ig-note-${esc(g.noteType)}">${esc(note)}</div>
  `;

  host.querySelectorAll(".ig-step-item").forEach(item => {
    const toggle = () => item.classList.toggle("done");
    item.addEventListener("click", toggle);
    item.addEventListener("keydown", e => {
      if (e.key === "Enter" || e.key === " ") {
        e.preventDefault();
        toggle();
      }
    });
  });

  const copyCodeBtn = host.querySelector(".ig-copy-code");
  if (copyCodeBtn) {
    copyCodeBtn.addEventListener("click", async () => {
      const code = copyCodeBtn.dataset.code;
      try {
        await navigator.clipboard.writeText(code);
      } catch {
        const inp = document.createElement("input");
        inp.value = code;
        document.body.appendChild(inp);
        inp.select();
        document.execCommand("copy");
        inp.remove();
      }
      copyCodeBtn.textContent = STRINGS[currentLang].copied_btn;
      setTimeout(() => {
        copyCodeBtn.textContent = STRINGS[currentLang].copy_btn;
      }, 1600);
    });
  }
}

function renderFaq() {
  const list = document.getElementById("ig-faq-list");
  if (!list) return;
  const isFr = currentLang === "fr";
  list.innerHTML = FAQS.map(f => `
    <div class="faq-item">
      <button class="faq-q" type="button">
        <span>${esc(isFr ? f.qFr : f.qEn)}</span>
        <span class="faq-icon">+</span>
      </button>
      <div class="faq-a">${esc(isFr ? f.aFr : f.aEn)}</div>
    </div>
  `).join("");
  list.querySelectorAll(".faq-q").forEach(btn => {
    btn.addEventListener("click", () => btn.parentElement.classList.toggle("open"));
  });
}

function selectTab(tabId) {
  activeTab = tabId;
  document.querySelectorAll(".ig-tab").forEach(t => {
    t.classList.toggle("active", t.dataset.tab === tabId);
  });
  renderPanel();
}

function updateWizard() {
  const { os, ios, prio } = wizState;
  let tool = "iloader → Sideloadly";
  let tab = "iloader-sideloadly";
  let build = "Widgets IPA (2 App IDs)";

  if (ios === "ts") {
    tool = "TrollStore 2";
    tab = "trollstore";
    build = "Widgets IPA (Permanent)";
  } else if (prio === "slots") {
    tool = "LiveContainer";
    tab = "livecontainer";
    build = "NoWidgets IPA (0 extra slots)";
  } else if (os === "none") {
    tool = "SideStore + LocalDevVPN";
    tab = "sidestore";
    build = prio === "save" ? "NoWidgets IPA (1 App ID)" : "Widgets IPA (2 App IDs)";
  } else if (prio === "auto" && (os === "win" || os === "mac")) {
    tool = "iloader → Sideloadly";
    tab = "iloader-sideloadly";
    build = "Widgets IPA (2 App IDs)";
  } else if (prio === "save" && (os === "win" || os === "mac")) {
    tool = "Sideloadly";
    tab = "sideloadly";
    build = "NoWidgets IPA (1 App ID)";
  } else {
    tool = "iloader";
    tab = "iloader";
    build = prio === "save" ? "NoWidgets IPA (1 App ID)" : "Widgets IPA (2 App IDs)";
  }

  wizTargetTab = tab;
  const out = document.getElementById("wizard-output");
  if (out) {
    out.innerHTML = currentLang === "fr"
      ? `Recommandé : <strong>${esc(tool)}</strong> avec <strong>${esc(build)}</strong>`
      : `Recommended: <strong>${esc(tool)}</strong> with <strong>${esc(build)}</strong>`;
  }
}

// Language toggle
document.querySelectorAll(".lang-btn").forEach(btn => {
  btn.addEventListener("click", () => {
    currentLang = btn.dataset.lang;
    renderStaticText();
    updateWizard();
    renderPanel();
    renderFaq();
  });
});

// Tabs
document.querySelectorAll(".ig-tab").forEach(btn => {
  btn.addEventListener("click", () => selectTab(btn.dataset.tab));
});

// Wizard options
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

const wizJump = document.getElementById("wizard-jump");
if (wizJump) {
  wizJump.addEventListener("click", () => {
    selectTab(wizTargetTab);
    document.getElementById("methods")?.scrollIntoView({ behavior: "smooth", block: "start" });
  });
}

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
    copyBtn.textContent = STRINGS[currentLang].copied_btn;
    setTimeout(() => {
      copyBtn.textContent = STRINGS[currentLang].copy_btn;
    }, 1800);
  });
}

// Mobile drawer
const menuToggle = document.getElementById("menu-toggle");
const mobileDrawer = document.getElementById("mobile-drawer");
if (menuToggle && mobileDrawer) {
  menuToggle.addEventListener("click", () => mobileDrawer.classList.toggle("open"));
  mobileDrawer.querySelectorAll("a").forEach(a => {
    a.addEventListener("click", () => mobileDrawer.classList.remove("open"));
  });
}

// Fetch live release assets & sizes
fetch("https://api.github.com/repos/TMaume/Recon-Bolt-Revived/releases/latest")
  .then(r => (r.ok ? r.json() : null))
  .then(rel => {
    if (!rel || !rel.tag_name) return;
    const vb = document.getElementById("version-badge");
    if (vb) vb.textContent = rel.tag_name;
    const assets = rel.assets || [];
    const w = assets.find(a => a.name.endsWith("-Widgets.ipa"));
    const nw = assets.find(a => a.name.endsWith("-NoWidgets.ipa"));
    if (w) {
      const btnW = document.getElementById("btn-widgets");
      const pillW = document.getElementById("size-widgets-pill");
      if (btnW) btnW.href = w.browser_download_url;
      if (pillW) pillW.textContent = `${(w.size / 1048576).toFixed(1)} MiB`;
    }
    if (nw) {
      const btnNw = document.getElementById("btn-nowidgets");
      const pillNw = document.getElementById("size-nowidgets-pill");
      if (btnNw) btnNw.href = nw.browser_download_url;
      if (pillNw) pillNw.textContent = `${(nw.size / 1048576).toFixed(1)} MiB`;
    }
  })
  .catch(() => {});

// Initial render
renderStaticText();
updateWizard();
renderPanel();
renderFaq();
