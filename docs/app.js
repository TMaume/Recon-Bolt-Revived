const RAW_BASE = "https://raw.githubusercontent.com/TMaume/Recon-Bolt-Revived/main";
const SOURCE_URL = `${RAW_BASE}/source.json`;

const i18n = {
  en: {
    nav_features: "Features",
    nav_builds: "Builds",
    nav_install: "Install",
    nav_screenshots: "Screenshots",
    nav_faq: "FAQ",
    hero_live: "Latest Release:",
    hero_ios: "iOS 16.0+",
    hero_oss: "Open-Source",
    hero_title_1: "Your Valorant Companion,",
    hero_title_2: "Rebuilt for iPhone.",
    hero_sub: "Check your Daily Store & Night Market with local refresh notifications, track Match Stats & MMR, customize Crosshairs, and control live lobbies — free, ad-free, and 100% open-source.",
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
    b2_l3: "Not compatible with Sideloadly on free Apple IDs (no App Group remap)",
    b2_btn: "Get Widgets IPA",
    inst_kicker: "Quick Setup",
    inst_title: "Install in Under 2 Minutes",
    inst_sub: "Select your sideloading tool below for step-by-step instructions.",
    inst_note: "iOS 16+ requirement: Enable Developer Mode in Settings → Privacy & Security → Developer Mode, and trust the certificate under Settings → General → VPN & Device Management.",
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
    a2: "Yes, with SideStore, AltStore, or iloader — they remap App Groups via ALTAppGroups. Sideloadly cannot remap App Groups on free Apple IDs.",
    q3: "Does Recon Bolt Revived work with TrollStore?",
    a3: "Yes! Both builds (including With Widgets) work on TrollStore for iOS 16.0 – 16.6.1 / 17.0 with no 7-day refresh and no App ID limit.",
    q4: "How do I update without losing my Shop History or Wishlist?",
    a4: "Install the new .ipa using the same Bundle ID & Apple ID without uninstalling the old app first, or refresh directly from SideStore/AltStore. You can also export an encrypted .rbbackup in Settings → Backups.",
  },
  fr: {
    nav_features: "Fonctionnalités",
    nav_builds: "Versions IPA",
    nav_install: "Installation",
    nav_screenshots: "Captures",
    nav_faq: "FAQ",
    hero_live: "Dernière version :",
    hero_ios: "iOS 16.0+",
    hero_oss: "Open-Source",
    hero_title_1: "Votre compagnon Valorant,",
    hero_title_2: "reconstruit pour iPhone.",
    hero_sub: "Consultez votre Boutique quotidienne & Marché de Nuit avec notifications locales, suivez vos Stats & MMR, personnalisez vos viseurs et gérez vos lobbies — gratuit, sans pub et 100 % open-source.",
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
    b2_l3: "Non compatible Sideloadly sur compte gratuit (pas de remap App Groups)",
    b2_btn: "Télécharger Widgets",
    inst_kicker: "Installation rapide",
    inst_title: "Installé en moins de 2 minutes",
    inst_sub: "Sélectionnez votre méthode de sideloading ci-dessous.",
    inst_note: "Prérequis iOS 16+ : activez le Mode Développeur dans Réglages → Confidentialité et sécurité → Mode développeur, puis faites confiance au certificat dans Réglages → Général → Gestion des appareils.",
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
    a2: "Oui, via SideStore, AltStore ou iloader grâce au remapping ALTAppGroups. Sideloadly ne supporte pas ce remapping sur les comptes gratuits.",
    q3: "Recon Bolt Revived fonctionne-t-il avec TrollStore ?",
    a3: "Oui ! Les deux builds (y compris With Widgets) fonctionnent sous TrollStore sur iOS 16.0 – 16.6.1 / 17.0 sans limite d'App ID ni renouvellement tous les 7 jours.",
    q4: "Comment mettre à jour sans perdre mon historique de boutique ou ma Wishlist ?",
    a4: "Mettez à jour directement via SideStore/AltStore ou réinstallez le nouvel .ipa avec le même Bundle ID sans désinstaller l'ancienne version. Vous pouvez aussi exporter une sauvegarde chiffrée .rbbackup dans Réglages → Sauvegardes.",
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
    phoneImg.src = `${RAW_BASE}/Resources/GitHub/Screenshots/v2.4/${tab.dataset.shot}.png`;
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

// FAQ Accordion
document.querySelectorAll(".faq-q").forEach(q => {
  q.addEventListener("click", () => {
    q.parentElement.classList.toggle("open");
  });
});

// Lightbox
const lightbox = document.getElementById("lightbox");
const lightboxImg = document.getElementById("lightbox-img");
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

// Fetch latest release tag dynamically (fallback v2.6)
fetch("https://api.github.com/repos/TMaume/Recon-Bolt-Revived/releases/latest")
  .then(r => (r.ok ? r.json() : null))
  .then(data => {
    if (data && data.tag_name) {
      document.getElementById("version-badge").textContent = data.tag_name;
    }
  })
  .catch(() => {});
