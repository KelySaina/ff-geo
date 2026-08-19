import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class InscriptionPage extends StatefulWidget {
  const InscriptionPage({super.key});

  @override
  State<InscriptionPage> createState() => _InscriptionPageState();
}

class _InscriptionPageState extends State<InscriptionPage> {
  final _formKey = GlobalKey<FormState>();

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmationController = TextEditingController();

  bool _chargement = false;
  bool _masquerMotDePasse = true;
  bool _masquerConfirmation = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmationController.dispose();
    super.dispose();
  }

  Future<void> _inscription() async {
    // Vérification du formulaire
    if (!_formKey.currentState!.validate()) {
      return;
    }

    // Vérification des mots de passe
    if (_passwordController.text != _confirmationController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Les mots de passe ne correspondent pas.'),
        ),
      );
      return;
    }

    setState(() {
      _chargement = true;
    });

    try {
      // ============================================================
      // 1. CRÉATION DU COMPTE FIREBASE AUTHENTICATION
      // ============================================================

      final UserCredential userCredential =
      await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      // Récupération de l'utilisateur créé
      final User? user = userCredential.user;

      if (user == null) {
        throw Exception('Impossible de récupérer l’utilisateur créé.');
      }

      // ============================================================
      // 2. CRÉATION DU PROFIL DANS FIRESTORE
      // ============================================================

      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .set({
        'uid': user.uid,
        'email': user.email,
        'nom': '',
        'latitude': null,
        'longitude': null,
        'isOnline': true,
        'lastSeen': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
      });

      // ============================================================
      // 3. MESSAGE DE SUCCÈS
      // ============================================================

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Compte créé avec succès !',
          ),
        ),
      );

      // Retour à la page précédente
      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      String message;

      switch (e.code) {
        case 'email-already-in-use':
          message = 'Cette adresse email est déjà utilisée.';
          break;

        case 'invalid-email':
          message = 'Adresse email invalide.';
          break;

        case 'weak-password':
          message = 'Le mot de passe est trop faible.';
          break;

        case 'operation-not-allowed':
          message =
          'La connexion par email/mot de passe n’est pas activée dans Firebase.';
          break;

        case 'network-request-failed':
          message =
          'Problème de connexion Internet. Vérifiez votre connexion.';
          break;

        default:
          message = e.message ?? 'Une erreur est survenue.';
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
        ),
      );
    } on FirebaseException catch (e) {
      // Erreur Firestore
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Erreur Firestore : ${e.message ?? e.code}',
          ),
        ),
      );
    } catch (e) {
      // Autres erreurs
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Une erreur est survenue : $e',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _chargement = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Créer un compte'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              const SizedBox(height: 30),

              // ======================================================
              // ICÔNE
              // ======================================================

              const Icon(
                Icons.person_add,
                size: 80,
                color: Colors.blue,
              ),

              const SizedBox(height: 30),

              // ======================================================
              // EMAIL
              // ======================================================

              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Adresse email',
                  hintText: 'exemple@gmail.com',
                  prefixIcon: Icon(Icons.email),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Veuillez entrer votre email.';
                  }

                  if (!value.contains('@')) {
                    return 'Veuillez entrer une adresse email valide.';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 20),

              // ======================================================
              // MOT DE PASSE
              // ======================================================

              TextFormField(
                controller: _passwordController,
                obscureText: _masquerMotDePasse,
                decoration: InputDecoration(
                  labelText: 'Mot de passe',
                  prefixIcon: const Icon(Icons.lock),
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _masquerMotDePasse
                          ? Icons.visibility
                          : Icons.visibility_off,
                    ),
                    onPressed: () {
                      setState(() {
                        _masquerMotDePasse = !_masquerMotDePasse;
                      });
                    },
                  ),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Veuillez entrer un mot de passe.';
                  }

                  if (value.length < 6) {
                    return 'Minimum 6 caractères.';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 20),

              // ======================================================
              // CONFIRMATION MOT DE PASSE
              // ======================================================

              TextFormField(
                controller: _confirmationController,
                obscureText: _masquerConfirmation,
                decoration: InputDecoration(
                  labelText: 'Confirmer le mot de passe',
                  prefixIcon: const Icon(Icons.lock_outline),
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _masquerConfirmation
                          ? Icons.visibility
                          : Icons.visibility_off,
                    ),
                    onPressed: () {
                      setState(() {
                        _masquerConfirmation =
                        !_masquerConfirmation;
                      });
                    },
                  ),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Veuillez confirmer le mot de passe.';
                  }

                  if (value != _passwordController.text) {
                    return 'Les mots de passe ne correspondent pas.';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 30),

              // ======================================================
              // BOUTON INSCRIPTION
              // ======================================================

              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _chargement ? null : _inscription,
                  child: _chargement
                      ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                    ),
                  )
                      : const Text(
                    'Créer mon compte',
                    style: TextStyle(
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}