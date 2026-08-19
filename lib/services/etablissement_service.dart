import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/etablissement.dart';

class EtablissementService {
  EtablissementService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  /// Flux temps réel du catalogue.
  ///
  /// Lecture publique côté règles Firestore : l'écran « Explorer » reste
  /// consultable sans être connecté.
  Stream<List<Etablissement>> getEtablissements() {
    return _firestore
        .collection('etablissements')
        .snapshots()
        .map(_versListe);
  }

  /// Lecture unique, pour un premier affichage ou un rafraîchissement manuel.
  Future<List<Etablissement>> chargerEtablissements() async {
    final snapshot = await _firestore.collection('etablissements').get();

    return _versListe(snapshot);
  }

  List<Etablissement> _versListe(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    return snapshot.docs
        .map(
          (doc) => Etablissement.fromFirestore(
            doc.id,
            doc.data(),
          ),
        )
        .toList();
  }
}
