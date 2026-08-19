import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocal_app/models/etablissement.dart';
import 'package:geolocal_app/models/reservation.dart';

void main() {
  group('Etablissement.fromFirestore', () {
    test('lit un document complet', () {
      final etablissement = Etablissement.fromFirestore('abc', {
        'nom': 'La Varangue',
        'categorie': 'Restaurant',
        'description': 'Cuisine franco-malgache',
        'adresse': 'Antananarivo',
        'latitude': -18.9105,
        'longitude': 47.5262,
        'telephone': '+261 20 22 273 97',
        'image': 'https://example.test/photo.jpg',
        'note': 4.6,
      });

      expect(etablissement.id, 'abc');
      expect(etablissement.nom, 'La Varangue');
      expect(etablissement.latitude, closeTo(-18.9105, 1e-9));
      expect(etablissement.note, closeTo(4.6, 1e-9));
    });

    test('tolère les champs absents', () {
      final etablissement = Etablissement.fromFirestore('vide', {});

      expect(etablissement.nom, '');
      expect(etablissement.latitude, 0.0);
      expect(etablissement.note, 0.0);
    });

    test('convertit les nombres entiers et les chaînes en double', () {
      // Firestore renvoie un int quand la valeur saisie est 4 et non 4.0.
      final depuisInt = Etablissement.fromFirestore('i', {'note': 4});
      final depuisTexte = Etablissement.fromFirestore('s', {
        'latitude': '-18.88',
      });

      expect(depuisInt.note, 4.0);
      expect(depuisTexte.latitude, closeTo(-18.88, 1e-9));
    });
  });

  group('StatutReservation', () {
    test('fait l’aller-retour code <-> énumération', () {
      for (final statut in StatutReservation.values) {
        expect(StatutReservation.depuisCode(statut.code), statut);
      }
    });

    test('retombe sur « en attente » pour un code inconnu ou nul', () {
      expect(
        StatutReservation.depuisCode('n_importe_quoi'),
        StatutReservation.enAttente,
      );
      expect(
        StatutReservation.depuisCode(null),
        StatutReservation.enAttente,
      );
    });
  });

  group('Reservation', () {
    final dateHeure = DateTime(2026, 9, 1, 19, 30);

    Reservation construire() => Reservation(
          id: 'r1',
          uid: 'u1',
          etablissementId: 'e1',
          etablissementNom: 'La Varangue',
          etablissementCategorie: 'Restaurant',
          etablissementAdresse: 'Antananarivo',
          dateHeure: dateHeure,
          nombrePersonnes: 2,
          commentaire: 'Terrasse',
          statut: StatutReservation.enAttente,
        );

    test('versFirestore puis fromFirestore conserve les données', () {
      final payload = construire().versFirestore();
      final relue = Reservation.fromFirestore('r1', payload);

      expect(relue.uid, 'u1');
      expect(relue.etablissementNom, 'La Varangue');
      expect(relue.dateHeure, dateHeure);
      expect(relue.nombrePersonnes, 2);
      expect(relue.commentaire, 'Terrasse');
      expect(relue.statut, StatutReservation.enAttente);
    });

    test('versFirestore n’écrit pas creeLe (horodatage serveur)', () {
      expect(construire().versFirestore().containsKey('creeLe'), isFalse);
    });

    test('versFirestore sérialise la date en Timestamp', () {
      expect(construire().versFirestore()['dateHeure'], isA<Timestamp>());
    });

    test('estPassee distingue passé et futur', () {
      final passee = Reservation.fromFirestore('p', {
        'dateHeure': Timestamp.fromDate(
          DateTime.now().subtract(const Duration(days: 1)),
        ),
      });

      final future = Reservation.fromFirestore('f', {
        'dateHeure': Timestamp.fromDate(
          DateTime.now().add(const Duration(days: 1)),
        ),
      });

      expect(passee.estPassee, isTrue);
      expect(future.estPassee, isFalse);
    });

    test('nombrePersonnes retombe sur 1 si la valeur est illisible', () {
      expect(Reservation.fromFirestore('x', {}).nombrePersonnes, 1);
      expect(
        Reservation.fromFirestore('y', {'nombrePersonnes': '3'})
            .nombrePersonnes,
        3,
      );
    });
  });
}
