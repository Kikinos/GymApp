/// Popular target muscles shown as quick filters.
const popularMuscles = [
  'pectorals',
  'lats',
  'deltoids',
  'biceps',
  'triceps',
  'quadriceps',
  'hamstrings',
  'glutes',
  'abs',
  'traps',
];

/// Czech labels for ExerciseDB body part slugs.
String bodyPartLabel(String slug) {
  const labels = {
    'back': 'Záda',
    'cardio': 'Kardio',
    'chest': 'Hrudník',
    'lower arms': 'Předloktí',
    'lower legs': 'Lýtka',
    'neck': 'Krk',
    'shoulders': 'Ramena',
    'upper arms': 'Paže',
    'upper legs': 'Stehna',
    'waist': 'Břicho',
  };
  return labels[slug] ?? _titleCase(slug);
}

/// Czech labels for common target muscles.
String muscleLabel(String slug) {
  const labels = {
    'abs': 'Břicho',
    'abdominals': 'Břicho',
    'adductors': 'Adduktory',
    'biceps': 'Biceps',
    'brachialis': 'Brachialis',
    'calves': 'Lýtka',
    'cardiovascular system': 'Kardio',
    'chest': 'Hrudník',
    'core': 'Core',
    'deltoids': 'Ramena',
    'delts': 'Ramena',
    'forearms': 'Předloktí',
    'glutes': 'Hýždě',
    'hamstrings': 'Hamstringy',
    'hip flexors': 'Hip flexory',
    'lats': 'Široký sval zád',
    'latissimus dorsi': 'Latissimus',
    'lower abs': 'Spodní břicho',
    'lower back': 'Spodní záda',
    'obliques': 'Šikmé svaly',
    'pectorals': 'Prsa',
    'quads': 'Kvadricepsy',
    'quadriceps': 'Kvadricepsy',
    'rear deltoids': 'Zadní delta',
    'rhomboids': 'Rhomboidy',
    'shoulders': 'Ramena',
    'spine': 'Páteř',
    'traps': 'Trapéz',
    'trapezius': 'Trapéz',
    'triceps': 'Triceps',
    'upper back': 'Horní záda',
    'upper chest': 'Horní prsa',
  };
  return labels[slug] ?? _titleCase(slug);
}

/// Czech labels for ExerciseDB equipment slugs.
String equipmentLabel(String slug) {
  const labels = {
    'assisted': 'S dopomocí',
    'band': 'Guma',
    'barbell': 'Velká činka',
    'body weight': 'Vlastní váha',
    'bodyweight': 'Vlastní váha',
    'bosu ball': 'Bosu',
    'cable': 'Kladka',
    'dumbbell': 'Jednoručky',
    'elliptical machine': 'Eliptický trenažér',
    'ez barbell': 'EZ činka',
    'hammer': 'Kladivo',
    'kettlebell': 'Kettlebell',
    'leverage machine': 'Pákový stroj',
    'medicine ball': 'Medicinbal',
    'olympic barbell': 'Olympijská činka',
    'resistance band': 'Odporová guma',
    'roller': 'Válec',
    'rope': 'Lano',
    'skierg machine': 'SkiErg',
    'sled machine': 'Sáně',
    'smith machine': 'Multipress',
    'stability ball': 'Gymnastický míč',
    'stationary bike': 'Rotoped',
    'stepmill machine': 'Schodový trenažér',
    'tire': 'Pneumatika',
    'trap bar': 'Trap bar',
    'upper body ergometer': 'Ergometr na paže',
    'weighted': 'Se zátěží',
    'wheel roller': 'Posilovací kolečko',
  };
  return labels[slug] ?? _titleCase(slug);
}

String _titleCase(String input) {
  if (input.isEmpty) return input;
  return input.split(' ').map((w) {
    if (w.isEmpty) return w;
    return '${w[0].toUpperCase()}${w.substring(1)}';
  }).join(' ');
}
