import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/etablissement.dart';
import '../models/reservation.dart';

/// Accès à la collection `reservations`.
///
/// Chaque document porte l'`uid` de son auteur : c'est sur ce champ que
/// reposent les règles de sécurité Firestore.
class ReservationService {
  ReservationService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection('reservations');

  /// Crée une réservation pour l'utilisateur connecté et renvoie son id.
  ///
  /// Lève une [ReservationException] si personne n'est connecté : les règles
  /// Firestore rejetteraient l'écriture de toute façon, autant afficher un
  /// message clair.
  Future<String> creer({
    required Etablissement etablissement,
    required DateTime dateHeure,
    required int nombrePersonnes,
    String commentaire = '',
  }) async {
    final utilisateur = _auth.currentUser;

    if (utilisateur == null) {
      throw ReservationException(
        'Vous devez être connecté pour réserver.',
      );
    }

    if (dateHeure.isBefore(DateTime.now())) {
      throw ReservationException(
        'La date choisie est déjà passée.',
      );
    }

    if (nombrePersonnes < 1) {
      throw ReservationException(
        'Indiquez au moins une personne.',
      );
    }

    final reservation = Reservation(
      id: '',
      uid: utilisateur.uid,
      etablissementId: etablissement.id,
      etablissementNom: etablissement.nom,
      etablissementCategorie: etablissement.categorie,
      etablissementAdresse: etablissement.adresse,
      dateHeure: dateHeure,
      nombrePersonnes: nombrePersonnes,
      commentaire: commentaire.trim(),
      statut: StatutReservation.enAttente,
    );

    try {
      final document = await _collection.add({
        ...reservation.versFirestore(),
        'creeLe': FieldValue.serverTimestamp(),
      });

      return document.id;
    } on FirebaseException catch (e) {
      throw ReservationException(
        _messageFirestore(e),
      );
    }
  }

  /// Réservations de l'utilisateur connecté, les plus proches en premier.
  ///
  /// Le tri est fait côté client : cela évite d'exiger un index composite
  /// (uid + dateHeure) et le volume par utilisateur reste petit.
  Stream<List<Reservation>> mesReservations() {
    final utilisateur = _auth.currentUser;

    if (utilisateur == null) {
      return Stream.value(const []);
    }

    return _collection
        .where('uid', isEqualTo: utilisateur.uid)
        .snapshots()
        .map((snapshot) {
      final reservations = snapshot.docs
          .map(
            (doc) => Reservation.fromFirestore(
              doc.id,
              doc.data(),
            ),
          )
          .toList();

      reservations.sort(
        (a, b) => b.dateHeure.compareTo(a.dateHeure),
      );

      return reservations;
    });
  }

  Future<void> annuler(String reservationId) async {
    try {
      await _collection.doc(reservationId).update({
        'statut': StatutReservation.annulee.code,
      });
    } on FirebaseException catch (e) {
      throw ReservationException(
        _messageFirestore(e),
      );
    }
  }

  Future<void> supprimer(String reservationId) async {
    try {
      await _collection.doc(reservationId).delete();
    } on FirebaseException catch (e) {
      throw ReservationException(
        _messageFirestore(e),
      );
    }
  }

  String _messageFirestore(FirebaseException e) {
    if (e.code == 'permission-denied') {
      return 'Accès refusé par les règles de sécurité Firestore.';
    }

    if (e.code == 'unavailable') {
      return 'Service indisponible : vérifiez votre connexion.';
    }

    return e.message ?? 'Erreur Firestore (${e.code}).';
  }
}

/// Erreur métier destinée à être affichée telle quelle à l'utilisateur.
class ReservationException implements Exception {
  ReservationException(this.message);

  final String message;

  @override
  String toString() => message;
}
