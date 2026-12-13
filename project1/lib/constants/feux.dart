// Clé FIRMS jamais écrite dans le dépôt
const firmsKey = String.fromEnvironment('FIRMS_KEY');

const rayonFeuxKm = 25.0;       // demi-côté du rectangle autour du lieu
const maxJoursParRequete = 5;  // limite de l'API area (DAY_RANGE 1..5)

// Au-delà de ce nombre de jours, on interroge l'archive (_SP) plutôt que le temps réel (_NRT).
const joursNrt = 60;

const sourceNrt = 'VIIRS_SNPP_NRT';
const sourceSp = 'VIIRS_SNPP_SP';