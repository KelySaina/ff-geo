class Etablissement {
  final String id;
  final String nom;
  final String categorie;
  final String description;
  final String adresse;
  final double latitude;
  final double longitude;
  final String telephone;
  final String image;
  final double note;

  Etablissement({
    required this.id,
    required this.nom,
    required this.categorie,
    required this.description,
    required this.adresse,
    required this.latitude,
    required this.longitude,
    required this.telephone,
    required this.image,
    required this.note,
  });

  factory Etablissement.fromFirestore(
      String id,
      Map<String, dynamic> data,
      ) {
    return Etablissement(
      id: id,
      nom: data['nom'] ?? '',
      categorie: data['categorie'] ?? '',
      description: data['description'] ?? '',
      adresse: data['adresse'] ?? '',
      latitude: _toDouble(data['latitude']),
      longitude: _toDouble(data['longitude']),
      telephone: data['telephone'] ?? '',
      image: data['image'] ?? '',
      note: _toDouble(data['note']),
    );
  }

  static double _toDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
      value?.toString() ?? '',
    ) ??
        0.0;
  }
}