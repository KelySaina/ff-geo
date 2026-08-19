import 'package:flutter/material.dart';

import '../models/reservation.dart';
import '../services/reservation_service.dart';

/// Liste des réservations de l'utilisateur connecté, en temps réel.
class MesReservationsPage extends StatefulWidget {
  const MesReservationsPage({super.key});

  @override
  State<MesReservationsPage> createState() => _MesReservationsPageState();
}

class _MesReservationsPageState extends State<MesReservationsPage> {
  final ReservationService _service = ReservationService();

  Future<void> _annuler(Reservation reservation) async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Annuler la réservation ?'),
        content: Text(
          'Votre réservation chez ${reservation.etablissementNom} '
          'sera marquée comme annulée.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Non'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Oui, annuler'),
          ),
        ],
      ),
    );

    if (confirme != true) return;

    try {
      await _service.annuler(reservation.id);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Réservation annulée.'),
        ),
      );
    } on ReservationException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Color _couleurStatut(StatutReservation statut) {
    switch (statut) {
      case StatutReservation.confirmee:
        return Colors.green;
      case StatutReservation.annulee:
        return Colors.red;
      case StatutReservation.enAttente:
        return Colors.orange;
    }
  }

  String _formaterDate(DateTime date) {
    const mois = [
      'janv.',
      'févr.',
      'mars',
      'avr.',
      'mai',
      'juin',
      'juil.',
      'août',
      'sept.',
      'oct.',
      'nov.',
      'déc.',
    ];

    final heure = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');

    return '${date.day} ${mois[date.month - 1]} ${date.year} à $heure:$minute';
  }

  Widget _construireCarte(Reservation reservation) {
    final couleur = _couleurStatut(reservation.statut);

    final annulable = reservation.statut != StatutReservation.annulee &&
        !reservation.estPassee;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    reservation.etablissementNom,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: couleur.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    reservation.statut.libelle,
                    style: TextStyle(
                      color: couleur,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            Row(
              children: [
                const Icon(Icons.schedule, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _formaterDate(reservation.dateHeure),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 6),

            Row(
              children: [
                const Icon(Icons.group, size: 18),
                const SizedBox(width: 8),
                Text(
                  '${reservation.nombrePersonnes} '
                  'personne${reservation.nombrePersonnes > 1 ? 's' : ''}',
                ),
              ],
            ),

            if (reservation.etablissementAdresse.isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.location_on, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      reservation.etablissementAdresse,
                      style: const TextStyle(color: Colors.grey),
                    ),
                  ),
                ],
              ),
            ],

            if (reservation.commentaire.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                reservation.commentaire,
                style: const TextStyle(fontStyle: FontStyle.italic),
              ),
            ],

            if (annulable) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _annuler(reservation),
                  icon: const Icon(Icons.close),
                  label: const Text('Annuler'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mes réservations'),
        centerTitle: true,
      ),
      body: StreamBuilder<List<Reservation>>(
        stream: _service.mesReservations(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Impossible de charger vos réservations :\n'
                  '${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final reservations = snapshot.data ?? const <Reservation>[];

          if (reservations.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.event_busy,
                      size: 70,
                      color: Colors.grey,
                    ),
                    SizedBox(height: 16),
                    Text(
                      'Aucune réservation pour le moment.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 16),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Explorez les établissements proches de vous '
                      'pour réserver.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: reservations.length,
            itemBuilder: (context, index) {
              return _construireCarte(reservations[index]);
            },
          );
        },
      ),
    );
  }
}
