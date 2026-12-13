
// (puissance kWc, prix installé TTC en €/kWc)
const prixParKwc = <(double, double)>[
  (1.0, 3200), // hypothèse
  (3.0, 2500),
  (6.0, 2000),
  (9.0, 1800),
];

const puissanceSouscriteDefaut = 6; // le plus répandu en france, pour un particulier
// Tarif d'achat du surplus (arrêté tarifaire en vigueur depuis le 5 juin 2026),
// 1,1 c€/kWh HT, indexé de 2 %/an sur 20 ans. Source : photovoltaique.info / Légifrance.
const tarifRachatSurplus = 0.011; // €/kWh HT
const tauxAutoconsoDefaut = 0.5;    // hypothèse
const degradationAnnuelle = 0.005;  // hypothèse courante
const evolutionPrixElec = 0.02;     // hypothèse
const horizonAnnees = 30;