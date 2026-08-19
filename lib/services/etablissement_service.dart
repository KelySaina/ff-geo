import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/etablissement.dart';

class EtablissementService {
  final FirebaseFirestore _firestore =
      FirebaseFirestore.instance;

  Stream<List<Etablissement>> getEtablissements() {
    return _firestore
        .collection('etablissements')
        .snapshots()
        .map((snapshot) {
      print(
        'Nombre de documents Firestore : ${snapshot.docs.length}',
      );

      for (final doc in snapshot.docs) {
        print(
          'Document : ${doc.id}',
        );

        print(
          'Données : ${doc.data()}',
        );
      }

      return snapshot.docs.map((doc) {
        return Etablissement.fromFirestore(
          doc.id,
          doc.data(),
        );
      }).toList();
    });
  }
}