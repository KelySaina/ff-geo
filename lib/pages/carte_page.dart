import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';

import '../models/etablissement.dart';
import '../services/etablissement_service.dart';
import 'connexion_page.dart';
import 'reservation_page.dart';

class CartePage extends StatefulWidget {
  const CartePage({super.key});

  @override
  State<CartePage> createState() => _CartePageState();
}

class _CartePageState extends State<CartePage> {
  GoogleMapController? _mapController;

  Position? _position;

  /// Le catalogue et la position sont deux chargements indépendants : une
  /// permission GPS refusée ne doit pas vider la liste des établissements.
  bool _chargementEtablissements = true;
  bool _chargementPosition = true;

  String? _erreurEtablissements;
  String? _messagePosition;

  final EtablissementService _service = EtablissementService();

  StreamSubscription<List<Etablissement>>? _abonnement;

  List<Etablissement> _etablissements = [];
  List<Etablissement> _resultats = [];

  Set<Marker> _markers = {};

  final TextEditingController _rechercheController =
  TextEditingController();

  String _categorieSelectionnee = 'Tous';

  final List<String> _categories = [
    'Tous',
    'Restaurant',
    'Hôtel',
    'Salon',
  ];

  @override
  void initState() {
    super.initState();

    _rechercheController.addListener(
      _filtrerEtablissements,
    );

    _ecouterEtablissements();
    _chargerPosition();
  }

  @override
  void dispose() {
    _abonnement?.cancel();
    _rechercheController.dispose();
    super.dispose();
  }

  // ============================================================
  // FIRESTORE
  // ============================================================

  /// Abonnement temps réel : un établissement ajouté dans Firestore
  /// apparaît sans recharger l'écran.
  void _ecouterEtablissements() {
    _abonnement?.cancel();

    _abonnement = _service.getEtablissements().listen(
      (liste) {
        if (!mounted) return;

        setState(() {
          _etablissements = liste;
          _chargementEtablissements = false;
          _erreurEtablissements = null;
        });

        _filtrerEtablissements();
      },
      onError: (erreur) {
        debugPrint('Erreur Firestore : $erreur');

        if (!mounted) return;

        setState(() {
          _chargementEtablissements = false;
          _erreurEtablissements = erreur.toString();
        });
      },
    );
  }

  // ============================================================
  // LOCALISATION
  // ============================================================

  Future<void> _chargerPosition() async {
    if (!mounted) return;

    setState(() {
      _chargementPosition = true;
      _messagePosition = null;
    });

    try {
      final serviceActif =
      await Geolocator.isLocationServiceEnabled();

      if (!serviceActif) {
        // `openLocationSettings` n'existe pas sur le web : l'utilisateur
        // doit passer par les réglages du navigateur.
        if (!kIsWeb) {
          await Geolocator.openLocationSettings();
        }

        _terminerPosition(
          'Le service de localisation est désactivé.',
        );

        return;
      }

      LocationPermission permission =
      await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _terminerPosition(
          'Permission de localisation refusée.',
        );

        return;
      }

      final position =
      await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      if (!mounted) return;

      setState(() {
        _position = position;
        _chargementPosition = false;
        _messagePosition = null;
      });

      _mettreAJourMarkers(_resultats);
      _centrerSurPosition();
    } catch (e) {
      debugPrint('Erreur GPS : $e');

      _terminerPosition(
        'Position indisponible : $e',
      );
    }
  }

  void _terminerPosition(String message) {
    if (!mounted) return;

    setState(() {
      _chargementPosition = false;
      _messagePosition = message;
    });
  }

  // ============================================================
  // RECHERCHE + FILTRE
  // ============================================================

  void _filtrerEtablissements() {
    final recherche =
    _rechercheController.text.trim().toLowerCase();

    final resultats =
    _etablissements.where((etablissement) {
      final nom =
      etablissement.nom.toLowerCase();

      final categorie =
      etablissement.categorie.toLowerCase();

      final adresse =
      etablissement.adresse.toLowerCase();

      final correspondRecherche =
          recherche.isEmpty ||
              nom.contains(recherche) ||
              categorie.contains(recherche) ||
              adresse.contains(recherche);

      final correspondCategorie =
          _categorieSelectionnee == 'Tous' ||
              categorie ==
                  _categorieSelectionnee.toLowerCase();

      return correspondRecherche &&
          correspondCategorie;
    }).toList();

    if (!mounted) return;

    setState(() {
      _resultats = resultats;
    });

    _mettreAJourMarkers(resultats);
  }

  // ============================================================
  // MARKERS
  // ============================================================

  void _mettreAJourMarkers(
      List<Etablissement> etablissements,
      ) {
    final markers = <Marker>{};

    if (_position != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('ma_position'),
          position: LatLng(
            _position!.latitude,
            _position!.longitude,
          ),
          infoWindow: const InfoWindow(
            title: 'Ma position',
            snippet: 'Vous êtes ici',
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueAzure,
          ),
        ),
      );
    }

    for (final etablissement in etablissements) {
      markers.add(
        Marker(
          markerId: MarkerId(etablissement.id),
          position: LatLng(
            etablissement.latitude,
            etablissement.longitude,
          ),
          infoWindow: InfoWindow(
            title: etablissement.nom,
            snippet: etablissement.categorie,
          ),
          onTap: () {
            _afficherDetails(etablissement);
          },
        ),
      );
    }

    if (!mounted) return;

    setState(() {
      _markers = markers;
    });
  }

  // ============================================================
  // CARTE
  // ============================================================

  void _onMapCreated(
      GoogleMapController controller,
      ) {
    _mapController = controller;

    _centrerSurPosition();
  }

  void _centrerSurPosition() {
    if (_mapController == null ||
        _position == null) {
      return;
    }

    _mapController!.animateCamera(
      CameraUpdate.newLatLngZoom(
        LatLng(
          _position!.latitude,
          _position!.longitude,
        ),
        14,
      ),
    );
  }

  void _centrerSurEtablissement(
      Etablissement etablissement,
      ) {
    _mapController?.animateCamera(
      CameraUpdate.newLatLngZoom(
        LatLng(
          etablissement.latitude,
          etablissement.longitude,
        ),
        16,
      ),
    );
  }

  /// Point de repli quand la position de l'utilisateur est inconnue :
  /// on cadre le premier établissement disponible.
  CameraPosition get _cameraInitiale {
    if (_position != null) {
      return CameraPosition(
        target: LatLng(
          _position!.latitude,
          _position!.longitude,
        ),
        zoom: 14,
      );
    }

    if (_resultats.isNotEmpty) {
      return CameraPosition(
        target: LatLng(
          _resultats.first.latitude,
          _resultats.first.longitude,
        ),
        zoom: 12,
      );
    }

    // Antananarivo, par défaut.
    return const CameraPosition(
      target: LatLng(-18.8792, 47.5079),
      zoom: 11,
    );
  }

  // ============================================================
  // RESERVATION
  // ============================================================

  Future<void> _reserver(
      Etablissement etablissement,
      ) async {
    // Les règles Firestore refuseraient l'écriture : autant guider
    // l'utilisateur vers la connexion plutôt que d'échouer.
    if (FirebaseAuth.instance.currentUser == null) {
      final continuer = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Connexion requise'),
          content: const Text(
            'Vous devez être connecté pour réserver un établissement.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Plus tard'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Se connecter'),
            ),
          ],
        ),
      );

      if (continuer != true || !mounted) return;

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const ConnexionPage(),
        ),
      );

      if (!mounted) return;

      if (FirebaseAuth.instance.currentUser == null) {
        return;
      }
    }

    if (!mounted) return;

    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => ReservationPage(
          etablissement: etablissement,
        ),
      ),
    );
  }

  // ============================================================
  // DETAILS
  // ============================================================

  void _afficherDetails(
      Etablissement etablissement,
      ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              20,
              10,
              20,
              20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  etablissement.nom,
                  style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 6),

                Text(
                  etablissement.categorie,
                  style: TextStyle(
                    color: Colors.blue.shade700,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 12),

                Text(
                  etablissement.description,
                ),

                const SizedBox(height: 12),

                Row(
                  children: [
                    const Icon(Icons.location_on),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        etablissement.adresse,
                      ),
                    ),
                  ],
                ),

                if (etablissement.telephone.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.phone),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          etablissement.telephone,
                        ),
                      ),
                    ],
                  ),
                ],

                const SizedBox(height: 8),

                Row(
                  children: [
                    const Icon(
                      Icons.star,
                      color: Colors.amber,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${etablissement.note}/5',
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _reserver(etablissement);
                    },
                    icon: const Icon(
                      Icons.calendar_month,
                    ),
                    label: const Text(
                      'Réserver',
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // CARTE
  // ============================================================

  Widget _construireCarte() {
    if (_chargementPosition && _position == null) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    return Stack(
      children: [
        GoogleMap(
          onMapCreated: _onMapCreated,
          initialCameraPosition: _cameraInitiale,
          markers: _markers,
          myLocationEnabled: _position != null,
          myLocationButtonEnabled: _position != null,
          zoomControlsEnabled: true,
          mapToolbarEnabled: true,
          compassEnabled: true,
        ),

        // Bandeau discret quand on n'a pas la position de l'utilisateur :
        // la carte et la liste restent exploitables.
        if (_position == null && _messagePosition != null)
          Positioned(
            left: 8,
            right: 8,
            top: 8,
            child: Material(
              color: Colors.black.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.location_off,
                      color: Colors.white,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _messagePosition!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _chargerPosition,
                      child: const Text(
                        'Réessayer',
                        style: TextStyle(
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  // ============================================================
  // CARTE D'UN ETABLISSEMENT
  // ============================================================

  Widget _construireCarteEtablissement(
      Etablissement etablissement,
      ) {
    return Card(
      margin: const EdgeInsets.only(
        bottom: 10,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          _centrerSurEtablissement(
            etablissement,
          );
          _afficherDetails(
            etablissement,
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(
                    alpha: 0.1,
                  ),
                  borderRadius:
                  BorderRadius.circular(12),
                ),
                child: Icon(
                  _iconeCategorie(
                    etablissement.categorie,
                  ),
                  color: Colors.blue,
                  size: 28,
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      etablissement.nom,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      etablissement.categorie,
                      style: TextStyle(
                        color: Colors.blue.shade700,
                      ),
                    ),

                    const SizedBox(height: 4),

                    Row(
                      children: [
                        const Icon(
                          Icons.star,
                          size: 16,
                          color: Colors.amber,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${etablissement.note}/5',
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            etablissement.adresse,
                            overflow:
                            TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.grey,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const Icon(
                Icons.chevron_right,
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _iconeCategorie(
      String categorie,
      ) {
    switch (categorie.toLowerCase()) {
      case 'restaurant':
        return Icons.restaurant;

      case 'hôtel':
      case 'hotel':
        return Icons.hotel;

      case 'salon':
        return Icons.content_cut;

      default:
        return Icons.business;
    }
  }

  // ============================================================
  // LISTE
  // ============================================================

  Widget _construireListe() {
    if (_chargementEtablissements) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_erreurEtablissements != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.cloud_off,
                size: 48,
                color: Colors.grey,
              ),
              const SizedBox(height: 12),
              Text(
                'Impossible de charger les établissements.\n'
                '$_erreurEtablissements',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _ecouterEtablissements,
                icon: const Icon(Icons.refresh),
                label: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      );
    }

    if (_resultats.isEmpty) {
      final catalogueVide = _etablissements.isEmpty;

      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            catalogueVide
                ? 'Aucun établissement n’est encore enregistré '
                    'dans la base.'
                : 'Aucun établissement ne correspond à votre recherche.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
      ),
      itemCount: _resultats.length,
      itemBuilder: (
          context,
          index,
          ) {
        return _construireCarteEtablissement(
          _resultats[index],
        );
      },
    );
  }

  // ============================================================
  // INTERFACE
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Explorer',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),

      body: Column(
        children: [
          // ----------------------------------------------------
          // RECHERCHE
          // ----------------------------------------------------

          Padding(
            padding: const EdgeInsets.fromLTRB(
              16,
              12,
              16,
              8,
            ),
            child: TextField(
              controller: _rechercheController,
              decoration: InputDecoration(
                hintText:
                'Rechercher un établissement...',
                prefixIcon: const Icon(
                  Icons.search,
                ),
                suffixIcon:
                _rechercheController.text.isNotEmpty
                    ? IconButton(
                  onPressed: () {
                    _rechercheController
                        .clear();
                  },
                  icon: const Icon(
                    Icons.clear,
                  ),
                )
                    : null,
                border: OutlineInputBorder(
                  borderRadius:
                  BorderRadius.circular(14),
                ),
              ),
            ),
          ),

          // ----------------------------------------------------
          // CATEGORIES
          // ----------------------------------------------------

          SizedBox(
            height: 48,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
              ),
              itemCount: _categories.length,
              itemBuilder: (context, index) {
                final categorie =
                _categories[index];

                final selectionnee =
                    categorie ==
                        _categorieSelectionnee;

                return Padding(
                  padding:
                  const EdgeInsets.only(
                    right: 8,
                  ),
                  child: FilterChip(
                    label: Text(categorie),
                    selected: selectionnee,
                    onSelected: (_) {
                      setState(() {
                        _categorieSelectionnee =
                            categorie;
                      });

                      _filtrerEtablissements();
                    },
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 8),

          // ----------------------------------------------------
          // CARTE
          // ----------------------------------------------------

          SizedBox(
            height: 280,
            child: _construireCarte(),
          ),

          // ----------------------------------------------------
          // TITRE RESULTATS
          // ----------------------------------------------------

          Padding(
            padding: const EdgeInsets.fromLTRB(
              16,
              12,
              16,
              8,
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Établissements disponibles',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                Text(
                  '${_resultats.length}',
                  style: TextStyle(
                    color: Colors.blue.shade700,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),

          // ----------------------------------------------------
          // LISTE
          // ----------------------------------------------------

          Expanded(
            child: _construireListe(),
          ),
        ],
      ),

      floatingActionButton: FloatingActionButton(
        onPressed: _chargerPosition,
        tooltip: 'Recentrer sur ma position',
        child: const Icon(
          Icons.my_location,
        ),
      ),
    );
  }
}
