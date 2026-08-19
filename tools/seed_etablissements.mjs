#!/usr/bin/env node
/**
 * Alimente la collection `etablissements` du projet Firebase réel.
 *
 * Utilise l'API REST Firestore avec la clé web publique de l'application :
 * aucun compte de service à télécharger. En contrepartie, cela ne fonctionne
 * que tant que les règles autorisent l'écriture sur `etablissements`.
 *
 *   ORDRE IMPORTANT
 *   1. node tools/seed_etablissements.mjs     (règles encore ouvertes)
 *   2. firebase deploy --only firestore:rules (verrouillage)
 *
 * Après le verrouillage, `allow write: if false` interdit cette écriture
 * depuis un client : passer alors par la console Firebase ou par l'Admin SDK
 * avec un compte de service (qui contourne les règles).
 *
 * Idempotent : chaque établissement a un identifiant fixe, relancer le script
 * met à jour les documents au lieu d'en créer des doublons.
 *
 * Usage :
 *   node tools/seed_etablissements.mjs            # écrit
 *   node tools/seed_etablissements.mjs --dry-run  # affiche sans écrire
 *   node tools/seed_etablissements.mjs --delete   # supprime les documents semés
 */

const PROJECT_ID = process.env.FIREBASE_PROJECT_ID || 'geolocal-app';
const API_KEY =
  process.env.FIREBASE_WEB_API_KEY || 'AIzaSyB5R-1sPYAzwfauYmmzQn4VryS6jg30F8Q';

const BASE = `https://firestore.googleapis.com/v1/projects/${PROJECT_ID}/databases/(default)/documents`;

const DRY_RUN = process.argv.includes('--dry-run');
const DELETE = process.argv.includes('--delete');

const ETABLISSEMENTS = [
  {
    id: 'resto-la-varangue',
    nom: 'La Varangue',
    categorie: 'Restaurant',
    description:
      'Cuisine franco-malgache dans une maison coloniale, terrasse ombragée et cave à vins.',
    adresse: '17 Rue Printsy Ratsimamanga, Antananarivo',
    latitude: -18.9105,
    longitude: 47.5262,
    telephone: '+261 20 22 273 97',
    image: 'https://images.unsplash.com/photo-1517248135467-4c7edcad34c4?w=800',
    note: 4.6,
  },
  {
    id: 'resto-chez-mariette',
    nom: 'Chez Mariette',
    categorie: 'Restaurant',
    description:
      'Table familiale réputée pour ses plats traditionnels et son accueil chaleureux.',
    adresse: '11 Rue Georges V, Isoraka, Antananarivo',
    latitude: -18.9083,
    longitude: 47.5211,
    telephone: '+261 34 07 111 22',
    image: 'https://images.unsplash.com/photo-1552566626-52f8b828add9?w=800',
    note: 4.3,
  },
  {
    id: 'resto-le-rossini',
    nom: 'Le Rossini',
    categorie: 'Restaurant',
    description:
      'Pizzeria et pâtes fraîches, service rapide, idéal pour une pause déjeuner.',
    adresse: 'Ankorondrano, Antananarivo',
    latitude: -18.8703,
    longitude: 47.5245,
    telephone: '+261 32 11 445 08',
    image: 'https://images.unsplash.com/photo-1513104890138-7c749659a591?w=800',
    note: 4.0,
  },
  {
    id: 'hotel-le-louvre',
    nom: 'Hôtel Le Louvre',
    categorie: 'Hôtel',
    description:
      'Hôtel du centre-ville, chambres climatisées, petit-déjeuner inclus et parking privé.',
    adresse: 'Rue Ratsimilaho, Analakely, Antananarivo',
    latitude: -18.9089,
    longitude: 47.5245,
    telephone: '+261 20 22 390 00',
    image: 'https://images.unsplash.com/photo-1566073771259-6a8506099945?w=800',
    note: 4.4,
  },
  {
    id: 'hotel-carlton',
    nom: 'Carlton Anosy',
    categorie: 'Hôtel',
    description:
      'Grand hôtel face au lac Anosy : piscine, salles de réunion et restaurant panoramique.',
    adresse: 'Rue Pierre Stibbe, Anosy, Antananarivo',
    latitude: -18.9152,
    longitude: 47.5199,
    telephone: '+261 20 22 260 60',
    image: 'https://images.unsplash.com/photo-1551882547-ff40c63fe5fa?w=800',
    note: 4.5,
  },
  {
    id: 'hotel-ivato-lodge',
    nom: 'Ivato Airport Lodge',
    categorie: 'Hôtel',
    description:
      'À cinq minutes de l’aéroport, navette gratuite et service de nuit.',
    adresse: 'Ivato Aéroport, Antananarivo',
    latitude: -18.7969,
    longitude: 47.4788,
    telephone: '+261 34 02 909 90',
    image: 'https://images.unsplash.com/photo-1590490360182-c33d57733427?w=800',
    note: 3.9,
  },
  {
    id: 'salon-belle-epoque',
    nom: 'Salon Belle Époque',
    categorie: 'Salon',
    description:
      'Coupe, couleur et soins capillaires sur rendez-vous, produits professionnels.',
    adresse: 'Ambatonakanga, Antananarivo',
    latitude: -18.9061,
    longitude: 47.5283,
    telephone: '+261 33 12 878 45',
    image: 'https://images.unsplash.com/photo-1560066984-138dadb4c035?w=800',
    note: 4.7,
  },
  {
    id: 'salon-akany-beaute',
    nom: 'Akany Beauté',
    categorie: 'Salon',
    description:
      'Institut de beauté : manucure, massage et soins du visage dans un cadre calme.',
    adresse: 'Andraharo, Antananarivo',
    latitude: -18.8836,
    longitude: 47.5122,
    telephone: '+261 34 55 220 17',
    image: 'https://images.unsplash.com/photo-1596178065887-1198b6148b2b?w=800',
    note: 4.2,
  },
];

/** Encode une valeur JS dans le format typé attendu par l'API REST Firestore. */
function versValeurFirestore(valeur) {
  if (typeof valeur === 'string') return { stringValue: valeur };
  if (typeof valeur === 'boolean') return { booleanValue: valeur };
  if (typeof valeur === 'number') {
    // `note` et les coordonnées doivent rester des doubles : le modèle Dart
    // tolère les entiers, mais autant écrire un type homogène.
    return { doubleValue: valeur };
  }
  if (valeur === null || valeur === undefined) return { nullValue: null };
  throw new Error(`Type non géré : ${typeof valeur}`);
}

function versDocument(donnees) {
  const fields = {};
  for (const [cle, valeur] of Object.entries(donnees)) {
    fields[cle] = versValeurFirestore(valeur);
  }
  return { fields };
}

async function ecrire(id, donnees) {
  // PATCH sur un chemin explicite = create-or-replace avec un id choisi.
  const url = `${BASE}/etablissements/${id}?key=${API_KEY}`;

  const reponse = await fetch(url, {
    method: 'PATCH',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(versDocument(donnees)),
  });

  if (!reponse.ok) {
    throw new Error(
      `${reponse.status} ${reponse.statusText} — ${await reponse.text()}`,
    );
  }
}

async function supprimer(id) {
  const url = `${BASE}/etablissements/${id}?key=${API_KEY}`;
  const reponse = await fetch(url, { method: 'DELETE' });

  if (!reponse.ok && reponse.status !== 404) {
    throw new Error(
      `${reponse.status} ${reponse.statusText} — ${await reponse.text()}`,
    );
  }
}

async function compter() {
  const reponse = await fetch(
    `${BASE}/etablissements?key=${API_KEY}&pageSize=100`,
  );

  if (!reponse.ok) return null;

  const data = await reponse.json();
  return (data.documents || []).length;
}

async function main() {
  console.log(`Projet    : ${PROJECT_ID}`);
  console.log(`Documents : ${ETABLISSEMENTS.length}`);
  console.log(`Avant     : ${await compter()} document(s) en base`);

  if (DRY_RUN) {
    for (const { id, nom, categorie } of ETABLISSEMENTS) {
      console.log(`  [dry-run] ${id.padEnd(24)} ${nom} (${categorie})`);
    }
    console.log('\nAucune écriture effectuée (--dry-run).');
    return;
  }

  for (const etablissement of ETABLISSEMENTS) {
    const { id, ...donnees } = etablissement;

    if (DELETE) {
      await supprimer(id);
      console.log(`  supprimé  ${id}`);
    } else {
      await ecrire(id, donnees);
      console.log(`  écrit     ${id.padEnd(24)} ${donnees.nom}`);
    }
  }

  console.log(`Après     : ${await compter()} document(s) en base`);
  console.log('\nTerminé.');

  if (!DELETE) {
    console.log(
      'Pensez à verrouiller les règles ensuite :\n' +
        '  firebase deploy --only firestore:rules',
    );
  }
}

main().catch((erreur) => {
  console.error('\nÉchec :', erreur.message);
  console.error(
    '\nSi le message parle de permissions, les règles interdisent déjà\n' +
      "l'écriture sur `etablissements` : passer par la console Firebase ou\n" +
      'par un compte de service.',
  );
  process.exit(1);
});
