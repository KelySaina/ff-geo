import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'firebase_options.dart';
import 'pages/connexion_page.dart';
import 'pages/inscription_page.dart';
import 'pages/localisation_page.dart';
import 'pages/carte_page.dart';
import 'pages/mes_reservations_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const GeolocalisationApp());
}

class GeolocalisationApp extends StatelessWidget {
  const GeolocalisationApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'GeoLocal',
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.blue,
      ),
      // Sélecteurs de date et d'heure en français.
      locale: const Locale('fr'),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('fr'),
        Locale('en'),
      ],
      home: const HomePage(),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  void _ouvrirPage(
      BuildContext context,
      Widget page,
      ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => page,
      ),
    );
  }

  Future<void> _deconnexion(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);

    await FirebaseAuth.instance.signOut();

    messenger.showSnackBar(
      const SnackBar(
        content: Text('Vous êtes déconnecté.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // L'écran se reconstruit à chaque connexion / déconnexion : les actions
    // proposées suivent réellement l'état de Firebase Authentication.
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        final utilisateur = snapshot.data;
        final connecte = utilisateur != null;

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'GeoLocal',
              style: TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),
            centerTitle: true,
            actions: [
              if (connecte)
                IconButton(
                  tooltip: 'Se déconnecter',
                  onPressed: () => _deconnexion(context),
                  icon: const Icon(Icons.logout),
                ),
            ],
          ),

          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [

                  const SizedBox(height: 30),

                  // Logo
                  Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      color: Colors.blue.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.location_on,
                      size: 75,
                      color: Colors.blue,
                    ),
                  ),

                  const SizedBox(height: 25),

                  // Titre
                  const Text(
                    'GeoLocal',
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 10),

                  const Text(
                    'Plateforme de réservation\n'
                        'via géolocalisation',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  const SizedBox(height: 15),

                  const Text(
                    'Trouvez facilement les établissements '
                        'et services disponibles près de vous '
                        'et réservez en quelques secondes.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      color: Colors.grey,
                      height: 1.5,
                    ),
                  ),

                  if (connecte) ...[
                    const SizedBox(height: 20),
                    Chip(
                      avatar: const Icon(
                        Icons.person,
                        size: 18,
                      ),
                      label: Text(
                        utilisateur.email ?? 'Compte connecté',
                      ),
                    ),
                  ],

                  const SizedBox(height: 40),

                  // ----------------------------------------------------
                  // ACTIONS RESERVEES AUX VISITEURS
                  // ----------------------------------------------------
                  if (!connecte) ...[
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          _ouvrirPage(
                            context,
                            const ConnexionPage(),
                          );
                        },
                        icon: const Icon(Icons.login),
                        label: const Text(
                          'Se connecter',
                          style: TextStyle(
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 15),

                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          _ouvrirPage(
                            context,
                            const InscriptionPage(),
                          );
                        },
                        icon: const Icon(Icons.person_add),
                        label: const Text(
                          'Créer un compte',
                          style: TextStyle(
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 15),
                  ],

                  // ----------------------------------------------------
                  // EXPLORER : accessible à tous
                  // ----------------------------------------------------
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        _ouvrirPage(
                          context,
                          const CartePage(),
                        );
                      },
                      icon: const Icon(Icons.map),
                      label: const Text(
                        'Explorer les établissements',
                        style: TextStyle(
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 15),

                  // ----------------------------------------------------
                  // ACTIONS RESERVEES AUX COMPTES CONNECTES
                  // ----------------------------------------------------
                  if (connecte) ...[
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          _ouvrirPage(
                            context,
                            const MesReservationsPage(),
                          );
                        },
                        icon: const Icon(Icons.event_available),
                        label: const Text(
                          'Mes réservations',
                          style: TextStyle(
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 15),
                  ],

                  // Tester la localisation
                  TextButton.icon(
                    onPressed: () {
                      _ouvrirPage(
                        context,
                        const LocalisationPage(),
                      );
                    },
                    icon: const Icon(Icons.my_location),
                    label: const Text(
                      'Tester ma localisation',
                    ),
                  ),

                  const SizedBox(height: 30),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
