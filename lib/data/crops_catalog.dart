/// Une culture de assets/data/crops.json : son code (le même que dans le backend) et ses noms.
/// Les paramètres agronomiques du fichier servent au service IA, pas à l'application.
class Crop {
  const Crop({required this.id, required this.names});

  final String id;

  /// Clés : dar, ar, en, fr.
  final Map<String, String> names;

  String name(String lang) => names[lang] ?? names['en']!;

  factory Crop.fromJson(Map<String, dynamic> j) => Crop(
    id: j['id'] as String,
    names: (j['names'] as Map<String, dynamic>).cast<String, String>(),
  );
}
