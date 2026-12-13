import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'outils.dart';

/// GPS simulé.
class FauxGps extends GeolocatorPlatform with MockPlatformInterfaceMixin {
  bool allume = true;
  LocationPermission permission = LocationPermission.whileInUse;
  bool trouve = true;
  int reglages = 0;

  @override
  Future<bool> isLocationServiceEnabled() async => allume;
  @override
  Future<LocationPermission> checkPermission() async => permission;
  @override
  Future<LocationPermission> requestPermission() async => permission;
  @override
  Future<bool> openAppSettings() async => ++reglages > 0;
  @override
  Future<bool> openLocationSettings() async => ++reglages > 0;
  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    if (!trouve) throw Exception('pas de signal');
    return Position(
      latitude: 33.95,
      longitude: -5.25,
      timestamp: DateTime(2026),
      accuracy: 20,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );
  }
}

const _parcelle = {'id': 1, 'nom': 'Ma parcelle'};
final _bouton = find.byKey(const Key('position'));

FauxServeur _serveur() => FauxServeur()
  ..reponses['GET /parcelles'] = (200, const <dynamic>[])
  ..reponses['POST /parcelles'] = (201, _parcelle);

void main() {
  late FauxGps gps;
  setUp(() => GeolocatorPlatform.instance = gps = FauxGps());

  testWidgets('explique avant de demander, puis enregistre la parcelle', (
    t,
  ) async {
    final s = _serveur();
    await lancer(t, s, coffre: coffreOuvert(parcelle: false));
    expect(find.text('Où est votre parcelle ?'), findsOneWidget);
    expect(s.appels, isEmpty);
    await appuyer(t, _bouton);
    expect(s.appels.take(2), ['GET /parcelles', 'POST /parcelles']);
    expect(_bouton, findsNothing);
  });

  testWidgets('refus : explique pourquoi, puis permet de réessayer', (t) async {
    gps.permission = LocationPermission.denied;
    final s = _serveur();
    await lancer(t, s, coffre: coffreOuvert(parcelle: false));
    await appuyer(t, _bouton);
    expect(find.textContaining('ne peut pas vous conseiller'), findsOneWidget);
    expect(s.appels, isNot(contains('POST /parcelles')));
    gps.permission = LocationPermission.whileInUse;
    await appuyer(t, _bouton);
    expect(s.appels, contains('POST /parcelles'));
  });

  testWidgets('bloqué ou GPS éteint : propose les réglages', (t) async {
    gps.permission = LocationPermission.deniedForever;
    await lancer(t, _serveur(), coffre: coffreOuvert(parcelle: false));
    await appuyer(t, _bouton);
    expect(find.textContaining('est bloquée'), findsOneWidget);
    await appuyer(t, find.byKey(const Key('reglages')));
    expect(gps.reglages, 1);
    gps.allume = false;
    await appuyer(t, _bouton);
    expect(find.textContaining('est éteinte'), findsOneWidget);
  });

  testWidgets('position introuvable', (t) async {
    gps.trouve = false;
    await lancer(t, _serveur(), coffre: coffreOuvert(parcelle: false));
    await appuyer(t, _bouton);
    expect(find.textContaining('Position introuvable'), findsOneWidget);
  });

  testWidgets('NASA indisponible : message et bouton réessayer', (t) async {
    final s = _serveur()
      ..reponses['POST /parcelles'] = (503, const <String, dynamic>{});
    await lancer(t, s, coffre: coffreOuvert(parcelle: false));
    await appuyer(t, _bouton);
    expect(find.textContaining('n’est pas disponible'), findsOneWidget);
    expect(find.text('Réessayer'), findsOneWidget);
  });

  testWidgets('parcelle déjà enregistrée : pas de doublon', (t) async {
    final s = _serveur()..reponses['GET /parcelles'] = (200, const [_parcelle]);
    await lancer(t, s, coffre: coffreOuvert(parcelle: false));
    await appuyer(t, _bouton);
    expect(s.appels, isNot(contains('POST /parcelles')));
    expect(_bouton, findsNothing);
  });
}
