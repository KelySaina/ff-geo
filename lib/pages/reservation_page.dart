import 'package:flutter/material.dart';

import '../models/etablissement.dart';
import '../services/reservation_service.dart';

/// Formulaire de réservation d'un établissement.
///
/// Renvoie `true` via `Navigator.pop` lorsque la réservation a été
/// enregistrée dans Firestore.
class ReservationPage extends StatefulWidget {
  const ReservationPage({
    super.key,
    required this.etablissement,
  });

  final Etablissement etablissement;

  @override
  State<ReservationPage> createState() => _ReservationPageState();
}

class _ReservationPageState extends State<ReservationPage> {
  final _formKey = GlobalKey<FormState>();
  final _commentaireController = TextEditingController();
  final ReservationService _service = ReservationService();

  late DateTime _date;
  late TimeOfDay _heure;

  int _nombrePersonnes = 2;
  bool _envoiEnCours = false;

  @override
  void initState() {
    super.initState();

    // Par défaut : demain à 19h00, un créneau toujours valide.
    final demain = DateTime.now().add(const Duration(days: 1));

    _date = DateTime(demain.year, demain.month, demain.day);
    _heure = const TimeOfDay(hour: 19, minute: 0);
  }

  @override
  void dispose() {
    _commentaireController.dispose();
    super.dispose();
  }

  DateTime get _dateHeure => DateTime(
        _date.year,
        _date.month,
        _date.day,
        _heure.hour,
        _heure.minute,
      );

  String get _dateFormatee {
    const jours = [
      'lundi',
      'mardi',
      'mercredi',
      'jeudi',
      'vendredi',
      'samedi',
      'dimanche',
    ];

    const mois = [
      'janvier',
      'février',
      'mars',
      'avril',
      'mai',
      'juin',
      'juillet',
      'août',
      'septembre',
      'octobre',
      'novembre',
      'décembre',
    ];

    return '${jours[_date.weekday - 1]} ${_date.day} '
        '${mois[_date.month - 1]} ${_date.year}';
  }

  String get _heureFormatee =>
      '${_heure.hour.toString().padLeft(2, '0')}:'
      '${_heure.minute.toString().padLeft(2, '0')}';

  Future<void> _choisirDate() async {
    final maintenant = DateTime.now();

    final choix = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(maintenant.year, maintenant.month, maintenant.day),
      lastDate: maintenant.add(const Duration(days: 365)),
      helpText: 'Choisir la date',
      cancelText: 'Annuler',
      confirmText: 'Valider',
    );

    if (choix == null || !mounted) return;

    setState(() {
      _date = choix;
    });
  }

  Future<void> _choisirHeure() async {
    final choix = await showTimePicker(
      context: context,
      initialTime: _heure,
      helpText: 'Choisir l’heure',
      cancelText: 'Annuler',
      confirmText: 'Valider',
    );

    if (choix == null || !mounted) return;

    setState(() {
      _heure = choix;
    });
  }

  Future<void> _valider() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_dateHeure.isBefore(DateTime.now())) {
      _afficherMessage(
        'Le créneau choisi est déjà passé.',
      );
      return;
    }

    setState(() {
      _envoiEnCours = true;
    });

    try {
      await _service.creer(
        etablissement: widget.etablissement,
        dateHeure: _dateHeure,
        nombrePersonnes: _nombrePersonnes,
        commentaire: _commentaireController.text,
      );

      if (!mounted) return;

      Navigator.pop(context, true);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Réservation enregistrée chez ${widget.etablissement.nom} '
            'le $_dateFormatee à $_heureFormatee.',
          ),
        ),
      );
    } on ReservationException catch (e) {
      _afficherMessage(e.message);
    } catch (e) {
      _afficherMessage('Une erreur est survenue : $e');
    } finally {
      if (mounted) {
        setState(() {
          _envoiEnCours = false;
        });
      }
    }
  }

  void _afficherMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final etablissement = widget.etablissement;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Réserver'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ------------------------------------------------------
              // RAPPEL DE L'ETABLISSEMENT
              // ------------------------------------------------------
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.blue.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.storefront,
                          color: Colors.blue,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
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
                              etablissement.adresse,
                              style: const TextStyle(
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // ------------------------------------------------------
              // DATE
              // ------------------------------------------------------
              const Text(
                'Quand ?',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 10),

              OutlinedButton.icon(
                onPressed: _envoiEnCours ? null : _choisirDate,
                icon: const Icon(Icons.calendar_month),
                label: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(_dateFormatee),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 52),
                  alignment: Alignment.centerLeft,
                ),
              ),

              const SizedBox(height: 10),

              OutlinedButton.icon(
                onPressed: _envoiEnCours ? null : _choisirHeure,
                icon: const Icon(Icons.schedule),
                label: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(_heureFormatee),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 52),
                  alignment: Alignment.centerLeft,
                ),
              ),

              const SizedBox(height: 24),

              // ------------------------------------------------------
              // NOMBRE DE PERSONNES
              // ------------------------------------------------------
              const Text(
                'Combien de personnes ?',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 10),

              Row(
                children: [
                  IconButton.filledTonal(
                    onPressed: _nombrePersonnes > 1 && !_envoiEnCours
                        ? () {
                            setState(() {
                              _nombrePersonnes--;
                            });
                          }
                        : null,
                    icon: const Icon(Icons.remove),
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        '$_nombrePersonnes',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  IconButton.filledTonal(
                    onPressed: _nombrePersonnes < 20 && !_envoiEnCours
                        ? () {
                            setState(() {
                              _nombrePersonnes++;
                            });
                          }
                        : null,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // ------------------------------------------------------
              // COMMENTAIRE
              // ------------------------------------------------------
              TextFormField(
                controller: _commentaireController,
                maxLines: 3,
                maxLength: 300,
                enabled: !_envoiEnCours,
                decoration: const InputDecoration(
                  labelText: 'Précisions (facultatif)',
                  hintText: 'Allergies, table en terrasse, etc.',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
              ),

              const SizedBox(height: 10),

              // ------------------------------------------------------
              // VALIDATION
              // ------------------------------------------------------
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _envoiEnCours ? null : _valider,
                  icon: _envoiEnCours
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.check),
                  label: Text(
                    _envoiEnCours
                        ? 'Enregistrement...'
                        : 'Confirmer la réservation',
                    style: const TextStyle(fontSize: 16),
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
