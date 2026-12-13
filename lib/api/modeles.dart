/// Objets échangés avec le backend Spring Boot (dossier backend/, paquet dto).
library;

import '../core/strings.dart';

typedef Json = Map<String, dynamic>;

const _langues = {
  AppLang.dar: 'DARIJA',
  AppLang.ar: 'ARABE',
  AppLang.fr: 'FRANCAIS',
  AppLang.en: 'ANGLAIS',
};

String codeLangue(AppLang l) => _langues[l]!;

AppLang? langueDepuis(Object? code) {
  for (final e in _langues.entries) {
    if (e.value == code) return e.key;
  }
  return null;
}

/// Le backend attend une date seule (AAAA-MM-JJ), sans heure ni fuseau.
String dateIso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime? _date(Object? v) => v == null ? null : DateTime.parse(v as String);
double? _nombre(Object? v) => (v as num?)?.toDouble();

class Compte {
  const Compte({
    required this.jeton,
    required this.nom,
    required this.telephone,
    required this.aUneParcelle,
  });

  final String jeton;
  final String nom;
  final String telephone;
  final bool aUneParcelle;

  Compte avecParcelle(bool v) =>
      Compte(jeton: jeton, nom: nom, telephone: telephone, aUneParcelle: v);

  factory Compte.depuisApi(Json j) {
    final a = j['agriculteur'] as Json;
    return Compte(
      jeton: j['jeton'] as String,
      nom: a['nom'] as String,
      telephone: a['telephone'] as String,
      aUneParcelle: j['aUneParcelle'] as bool,
    );
  }

  factory Compte.depuisTelephone(Json j) => Compte(
    jeton: j['jeton'] as String,
    nom: j['nom'] as String,
    telephone: j['telephone'] as String,
    aUneParcelle: j['aUneParcelle'] as bool,
  );

  Json versTelephone() => {
    'jeton': jeton,
    'nom': nom,
    'telephone': telephone,
    'aUneParcelle': aUneParcelle,
  };
}

class Conseil {
  const Conseil({
    this.culture,
    this.dateSemis,
    this.besoinEau,
    this.risques,
    this.confiance,
    this.saisonSuivante = false,
  });

  final String? culture;
  final DateTime? dateSemis;

  /// mm sur toute la saison.
  final double? besoinEau;
  final String? risques;

  /// Part des saisons passées qui auraient été bonnes (simulation), de 0 à 1.
  final double? confiance;

  /// La date habituelle de cette saison est passée : le conseil vaut pour la prochaine.
  final bool saisonSuivante;

  factory Conseil.depuisApi(Json j) => Conseil(
    culture: j['cultureConseillee'] as String?,
    dateSemis: _date(j['dateSemis']),
    besoinEau: _nombre(j['besoinEau']),
    risques: j['risques'] as String?,
    confiance: _nombre(j['confiance']),
    saisonSuivante: j['saisonSuivante'] as bool? ?? false,
  );
}

class MessageVue {
  const MessageVue({
    required this.id,
    required this.conversationId,
    required this.deLIa,
    required this.texte,
    required this.langue,
    this.audioUrl,
    this.date,
    this.conseil,
  });

  final int id;
  final int? conversationId;
  final bool deLIa;
  final String texte;
  final AppLang? langue;

  /// Chemin relatif, à demander avec le jeton. Null si la voix a échoué.
  final String? audioUrl;
  final DateTime? date;
  final Conseil? conseil;

  factory MessageVue.depuisApi(Json j) => MessageVue(
    id: j['id'] as int,
    conversationId: j['conversationId'] as int?,
    deLIa: j['auteur'] == 'IA',
    texte: j['texte'] as String,
    langue: langueDepuis(j['langue']),
    audioUrl: j['audioUrl'] as String?,
    date: _date(j['date'])?.toLocal(),
    conseil: j['recommandation'] == null
        ? null
        : Conseil.depuisApi(j['recommandation'] as Json),
  );
}

enum TypeActivite {
  semis('SEMIS'),
  irrigation('IRRIGATION'),
  traitement('TRAITEMENT'),
  recolte('RECOLTE');

  const TypeActivite(this.code);
  final String code;
}

class Activite {
  const Activite({
    required this.type,
    required this.culture,
    required this.date,
    this.quantite,
    this.note,
  });

  final TypeActivite type;
  final String culture;
  final DateTime date;
  final double? quantite;
  final String? note;

  factory Activite.depuisApi(Json j) => Activite(
    type: TypeActivite.values.firstWhere((t) => t.code == j['type']),
    culture: j['cultureCode'] as String,
    date: _date(j['date'])!,
    quantite: _nombre(j['quantite']),
    note: j['note'] as String?,
  );

  Json versApi() => {
    'type': type.code,
    'cultureCode': culture,
    'date': dateIso(date),
    'quantite': quantite,
    'note': note,
  };
}

/// Une page de résultats Spring (`content`, `last`).
class PageDe<T> {
  const PageDe(this.elements, {required this.derniere});
  final List<T> elements;
  final bool derniere;

  factory PageDe.depuisApi(Json j, T Function(Json) lire) => PageDe([
    for (final e in j['content'] as List) lire(e as Json),
  ], derniere: j['last'] as bool);
}

class SaisonPluie {
  const SaisonPluie(this.annee, this.pluie);

  /// Année du mois d'octobre. La saison va du 1er octobre au 31 mai.
  final int annee;
  final double pluie;
}

class SaisonEnCours {
  const SaisonEnCours({
    required this.annee,
    required this.jusquAu,
    required this.pluie,
    this.normale,
    this.ecart,
  });

  final int annee;
  final DateTime? jusquAu;
  final double pluie;
  final double? normale;
  final double? ecart;
}

class Tableau {
  const Tableau({
    required this.parcelle,
    required this.latitude,
    required this.longitude,
    required this.saisons,
    required this.activites,
    required this.conseils,
    this.pluieMoyenne,
    this.enCours,
    this.jusquAu,
  });

  final String parcelle;
  final double latitude;
  final double longitude;
  final List<SaisonPluie> saisons;
  final double? pluieMoyenne;
  final SaisonEnCours? enCours;
  final List<Activite> activites;
  final List<Conseil> conseils;
  final DateTime? jusquAu;

  factory Tableau.depuisApi(Json j) {
    final p = j['parcelle'] as Json;
    final c = j['climat'] as Json;
    final s = j['saisonEnCours'] as Json?;
    return Tableau(
      parcelle: p['nom'] as String,
      latitude: _nombre(p['latitude'])!,
      longitude: _nombre(p['longitude'])!,
      saisons: [
        for (final x in c['saisons'] as List)
          SaisonPluie(x['anneeDebut'] as int, _nombre(x['pluie'])!),
      ],
      pluieMoyenne: _nombre(c['pluieMoyenneSaison']),
      enCours: s == null
          ? null
          : SaisonEnCours(
              annee: s['anneeDebut'] as int,
              jusquAu: _date(s['jusquAu']),
              pluie: _nombre(s['pluieCumulee'])!,
              normale: _nombre(s['normale']),
              ecart: _nombre(s['ecartPourcent']),
            ),
      activites: [
        for (final a in j['activitesRecentes'] as List)
          Activite.depuisApi(a as Json),
      ],
      conseils: [
        for (final r in j['dernieresRecommandations'] as List)
          Conseil.depuisApi(r as Json),
      ],
      jusquAu: _date(j['donneesJusquAu']),
    );
  }
}
