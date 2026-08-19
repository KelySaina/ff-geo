import 'package:cloud_firestore/cloud_firestore.dart';

/// État d'une réservation dans son cycle de vie.
enum StatutReservation {
  enAttente,
  confirmee,
  annulee;

  /// Valeur stockée dans Firestore.
  String get code {
    switch (this) {
      case StatutReservation.enAttente:
        return 'en_attente';
      case StatutReservation.confirmee:
        return 'confirmee';
      case StatutReservation.annulee:
        return 'annulee';
    }
  }

  String get libelle {
    switch (this) {
      case StatutReservation.enAttente:
        return 'En attente';
      case StatutReservation.confirmee:
        return 'Confirmée';
      case StatutReservation.annulee:
        return 'Annulée';
    }
  }

  static StatutReservation depuisCode(String? code) {
    switch (code) {
      case 'confirmee':
        return StatutReservation.confirmee;
      case 'annulee':
        return StatutReservation.annulee;
      default:
        return StatutReservation.enAttente;
    }
  }
}

class Reservation {
  final String id;
  final String uid;
  final String etablissementId;
  final String etablissementNom;
  final String etablissementCategorie;
  final String etablissementAdresse;
  final DateTime dateHeure;
  final int nombrePersonnes;
  final String commentaire;
  final StatutReservation statut;
  final DateTime? creeLe;

  Reservation({
    required this.id,
    required this.uid,
    required this.etablissementId,
    required this.etablissementNom,
    required this.etablissementCategorie,
    required this.etablissementAdresse,
    required this.dateHeure,
    required this.nombrePersonnes,
    required this.commentaire,
    required this.statut,
    this.creeLe,
  });

  factory Reservation.fromFirestore(
      String id,
      Map<String, dynamic> data,
      ) {
    return Reservation(
      id: id,
      uid: data['uid'] ?? '',
      etablissementId: data['etablissementId'] ?? '',
      etablissementNom: data['etablissementNom'] ?? '',
      etablissementCategorie: data['etablissementCategorie'] ?? '',
      etablissementAdresse: data['etablissementAdresse'] ?? '',
      dateHeure: _versDate(data['dateHeure']) ?? DateTime.now(),
      nombrePersonnes: _versEntier(data['nombrePersonnes']),
      commentaire: data['commentaire'] ?? '',
      statut: StatutReservation.depuisCode(data['statut']),
      creeLe: _versDate(data['creeLe']),
    );
  }

  /// Payload écrit dans Firestore. `creeLe` est ajouté séparément par le
  /// service afin d'utiliser l'horloge du serveur.
  Map<String, dynamic> versFirestore() {
    return {
      'uid': uid,
      'etablissementId': etablissementId,
      'etablissementNom': etablissementNom,
      'etablissementCategorie': etablissementCategorie,
      'etablissementAdresse': etablissementAdresse,
      'dateHeure': Timestamp.fromDate(dateHeure),
      'nombrePersonnes': nombrePersonnes,
      'commentaire': commentaire,
      'statut': statut.code,
    };
  }

  bool get estPassee => dateHeure.isBefore(DateTime.now());

  static DateTime? _versDate(dynamic valeur) {
    if (valeur is Timestamp) {
      return valeur.toDate();
    }

    if (valeur is DateTime) {
      return valeur;
    }

    if (valeur is String) {
      return DateTime.tryParse(valeur);
    }

    return null;
  }

  static int _versEntier(dynamic valeur) {
    if (valeur is int) {
      return valeur;
    }

    if (valeur is num) {
      return valeur.toInt();
    }

    return int.tryParse(valeur?.toString() ?? '') ?? 1;
  }
}
