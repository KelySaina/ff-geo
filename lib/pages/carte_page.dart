import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';

import '../models/etablissement.dart';
import '../services/etablissement_service.dart';

class CartePage extends StatefulWidget {
  const CartePage({super.key});

  @override
  State<CartePage> createState() => _CartePageState();
}

class _CartePageState extends State<CartePage> {
  GoogleMapController? _mapController;

  Position? _position;

  bool _chargement = true;

  final EtablissementService _service = EtablissementService();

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

    _chargerPosition();
  }

  @override
  void dispose() {
    _rechercheController.dispose();
    super.dispose();
  }

  // ============================================================
  // LOCALISATION
  // ============================================================

  Future<void> _chargerPosition() async {
    try {
      final serviceActif =
      await Geolocator.isLocationServiceEnabled();

      if (!serviceActif) {
        await Geolocator.openLocationSettings();

        if (!mounted) return;

        setState(() {
          _chargement = false;
        });

        return;
      }

      LocationPermission permission =
      await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (!mounted) return;

        setState(() {
          _chargement = false;
        });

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
        _chargement = false;
      });

      await _chargerEtablissements();

      _centrerSurPosition();
    } catch (e) {
      debugPrint('Erreur GPS : $e');

      if (!mounted) return;

      setState(() {
        _chargement = false;
      });
    }
  }

  // ============================================================
  // FIRESTORE
  // ============================================================

  Future<void> _chargerEtablissements() async {
    try {
      final liste =
      await _service.getEtablissements().first;

      if (!mounted) return;

      setState(() {
        _etablissements = liste;
      });

      _filtrerEtablissements();
    } catch (e) {
      debugPrint(
        'Erreur Firestore : $e',
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Impossible de charger les établissements : $e',
          ),
        ),
      );
    }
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

                      ScaffoldMessenger.of(context)
                          .showSnackBar(
                        SnackBar(
                          content: Text(
                            'Réserver chez ${etablissement.nom}',
                          ),
                        ),
                      );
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
    if (_position == null) {
      return const Center(
        child: Text(
          'Position indisponible',
        ),
      );
    }

    return GoogleMap(
      onMapCreated: _onMapCreated,
      initialCameraPosition: CameraPosition(
        target: LatLng(
          _position!.latitude,
          _position!.longitude,
        ),
        zoom: 14,
      ),
      markers: _markers,
      myLocationEnabled: true,
      myLocationButtonEnabled: true,
      zoomControlsEnabled: true,
      mapToolbarEnabled: true,
      compassEnabled: true,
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
  // INTERFACE
  // ============================================================

  @override
  Widget build(BuildContext context) {
    if (_chargement) {
      return Scaffold(
        appBar: AppBar(
          title: const Text(
            'Explorer',
          ),
          centerTitle: true,
        ),
        body: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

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
            child: _resultats.isEmpty
                ? const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'Aucun établissement trouvé.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
                : ListView.builder(
              padding:
              const EdgeInsets.symmetric(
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
            ),
          ),
        ],
      ),

      floatingActionButton: FloatingActionButton(
        onPressed: _chargerPosition,
        child: const Icon(
          Icons.my_location,
        ),
      ),
    );
  }
}