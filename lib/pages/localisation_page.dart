import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

class LocalisationPage extends StatefulWidget {
  const LocalisationPage({super.key});

  @override
  State<LocalisationPage> createState() => _LocalisationPageState();
}

class _LocalisationPageState extends State<LocalisationPage> {
  Position? _position;

  StreamSubscription<Position>? _positionSubscription;

  bool _partageActif = false;
  bool _chargement = false;

  String _message =
      'Le partage de position est actuellement désactivé.';

  @override
  void dispose() {
    _positionSubscription?.cancel();
    super.dispose();
  }

  // VÉRIFICATION GPS + PERMISSIONS

  Future<bool> _verifierPermission() async {
    // Vérifier si le GPS est activé
    final bool serviceActive =
    await Geolocator.isLocationServiceEnabled();

    if (!serviceActive) {
      if (!mounted) return false;

      setState(() {
        _message =
        'Le service de localisation est désactivé.';
      });

      await Geolocator.openLocationSettings();

      return false;
    }

    // Vérifier la permission
    LocationPermission permission =
    await Geolocator.checkPermission();

    // Demander la permission si nécessaire
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();

      if (permission == LocationPermission.denied) {
        if (!mounted) return false;

        setState(() {
          _message =
          'Permission de localisation refusée.';
        });

        return false;
      }
    }

    // Permission refusée définitivement
    if (permission == LocationPermission.deniedForever) {
      if (!mounted) return false;

      setState(() {
        _message =
        'La permission est définitivement refusée.';
      });

      await Geolocator.openAppSettings();

      return false;
    }

    return true;
  }

  // DÉMARRER LE PARTAGE

  Future<void> _demarrerPartage() async {
    setState(() {
      _chargement = true;
      _message = 'Préparation du partage de position...';
    });

    try {
      // Vérifier utilisateur connecté
      final User? user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        if (!mounted) return;

        setState(() {
          _message =
          'Vous devez être connecté pour partager votre position.';
        });

        return;
      }

      // Vérifier GPS et permissions
      final bool permissionOK =
      await _verifierPermission();

      if (!permissionOK) {
        return;
      }

      // PARAMÈTRES DU GPS

      const LocationSettings locationSettings =
      LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      );

      // ÉCOUTER LES CHANGEMENTS DE POSITION

      _positionSubscription =
          Geolocator.getPositionStream(
            locationSettings: locationSettings,
          ).listen(
                (Position position) async {
              await _mettreAJourPosition(
                user.uid,
                position,
              );
            },
            onError: (error) {
              if (!mounted) return;

              setState(() {
                _message =
                'Erreur GPS : $error';
              });
            },
          );

      // RÉCUPÉRER IMMÉDIATEMENT LA POSITION ACTUELLE

      final Position position =
      await Geolocator.getCurrentPosition(
        locationSettings: locationSettings,
      );

      await _mettreAJourPosition(
        user.uid,
        position,
      );

      if (!mounted) return;

      setState(() {
        _partageActif = true;
        _message =
        'Votre position est maintenant partagée en temps réel.';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Partage de position activé.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _message =
        'Erreur : $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _chargement = false;
        });
      }
    }
  }

  // ENREGISTRER LA POSITION DANS FIRESTORE

  Future<void> _mettreAJourPosition(
      String uid,
      Position position,
      ) async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .set(
        {
          'latitude': position.latitude,
          'longitude': position.longitude,
          'accuracy': position.accuracy,
          'isOnline': true,
          'lastSeen': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      if (!mounted) return;

      setState(() {
        _position = position;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _message =
        'Erreur Firestore : $e';
      });
    }
  }

  // ARRÊTER LE PARTAGE

  Future<void> _arreterPartage() async {
    final User? user =
        FirebaseAuth.instance.currentUser;

    // Arrêter l'écoute GPS
    await _positionSubscription?.cancel();

    _positionSubscription = null;

    // Mettre l'utilisateur hors ligne
    if (user != null) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .set(
          {
            'isOnline': false,
            'lastSeen': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      } catch (e) {
        debugPrint(
          'Erreur Firestore : $e',
        );
      }
    }

    if (!mounted) return;

    setState(() {
      _partageActif = false;
      _message =
      'Le partage de position est arrêté.';
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Partage de position arrêté.',
        ),
      ),
    );
  }

  // INTERFACE

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Ma localisation',
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const SizedBox(height: 20),

            // ICÔNE

            Icon(
              _partageActif
                  ? Icons.location_on
                  : Icons.location_off,
              size: 100,
              color: _partageActif
                  ? Colors.green
                  : Colors.grey,
            ),

            const SizedBox(height: 20),

            // TITRE

            const Text(
              'Partage de position',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 15),

            // MESSAGE

            Text(
              _message,
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 30),

            // POSITION

            if (_position != null)
              Card(
                elevation: 3,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const Text(
                        'Position actuelle',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 20),

                      Row(
                        children: [
                          const Icon(
                            Icons.north,
                            color: Colors.blue,
                          ),

                          const SizedBox(width: 10),

                          const Text(
                            'Latitude :',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          const SizedBox(width: 10),

                          Expanded(
                            child: Text(
                              _position!.latitude
                                  .toStringAsFixed(6),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 15),

                      Row(
                        children: [
                          const Icon(
                            Icons.east,
                            color: Colors.blue,
                          ),

                          const SizedBox(width: 10),

                          const Text(
                            'Longitude :',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          const SizedBox(width: 10),

                          Expanded(
                            child: Text(
                              _position!.longitude
                                  .toStringAsFixed(6),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 15),

                      Row(
                        children: [
                          const Icon(
                            Icons.gps_fixed,
                            color: Colors.green,
                          ),

                          const SizedBox(width: 10),

                          const Text(
                            'Précision :',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          const SizedBox(width: 10),

                          Text(
                            '${_position!.accuracy.toStringAsFixed(2)} m',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

            const SizedBox(height: 30),

            // BOUTON PARTAGE

            SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton.icon(
                onPressed: _chargement
                    ? null
                    : (_partageActif
                    ? _arreterPartage
                    : _demarrerPartage),
                icon: _chargement
                    ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                  ),
                )
                    : Icon(
                  _partageActif
                      ? Icons.stop
                      : Icons.share_location,
                ),
                label: Text(
                  _chargement
                      ? 'Chargement...'
                      : (_partageActif
                      ? 'Arrêter le partage'
                      : 'Démarrer le partage'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}