// lib/models/paiement.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Modèle de données pour les paiements dans l'application eBail Intelligent

class Paiement {
  final String id;
  final String bailId;
  final String locataireUid;
  final String? bailleurUid;
  final double montant;
  final DateTime datePaiement;
  final String moisConcerne;
  final String statut; // 'paye', 'en_attente', 'echoue'
  final String? methodePaiement; // 'mobile_money', 'virement', 'especes'
  final String? referenceTransaction;
  final Map<String, dynamic>? metadata;

  const Paiement({
    required this.id,
    required this.bailId,
    required this.locataireUid,
    this.bailleurUid,
    required this.montant,
    required this.datePaiement,
    required this.moisConcerne,
    this.statut = 'en_attente',
    this.methodePaiement,
    this.referenceTransaction,
    this.metadata,
  });

  /// Crée un paiement à partir des données Firestore
  factory Paiement.fromFirestore(Map<String, dynamic> data, String id) {
    return Paiement(
      id: id,
      bailId: data['bailId'] ?? '',
      locataireUid: data['locataireUid'] ?? '',
      bailleurUid: data['bailleurUid'],
      montant: (data['montant'] ?? 0.0).toDouble(),
      datePaiement: (data['datePaiement'] as Timestamp?)?.toDate() ?? DateTime.now(),
      moisConcerne: data['moisConcerne'] ?? '',
      statut: data['statut'] ?? 'en_attente',
      methodePaiement: data['methodePaiement'],
      referenceTransaction: data['referenceTransaction'],
      metadata: data['metadata'],
    );
  }

  /// Convertit le paiement en format Firestore
  Map<String, dynamic> toFirestore() {
    return {
      'bailId': bailId,
      'locataireUid': locataireUid,
      'bailleurUid': bailleurUid,
      'montant': montant,
      'datePaiement': Timestamp.fromDate(datePaiement),
      'moisConcerne': moisConcerne,
      'statut': statut,
      'methodePaiement': methodePaiement,
      'referenceTransaction': referenceTransaction,
      'metadata': metadata,
    };
  }

  /// Crée une copie du paiement avec des valeurs modifiées
  Paiement copyWith({
    String? id,
    String? bailId,
    String? locataireUid,
    String? bailleurUid,
    double? montant,
    DateTime? datePaiement,
    String? moisConcerne,
    String? statut,
    String? methodePaiement,
    String? referenceTransaction,
    Map<String, dynamic>? metadata,
  }) {
    return Paiement(
      id: id ?? this.id,
      bailId: bailId ?? this.bailId,
      locataireUid: locataireUid ?? this.locataireUid,
      bailleurUid: bailleurUid ?? this.bailleurUid,
      montant: montant ?? this.montant,
      datePaiement: datePaiement ?? this.datePaiement,
      moisConcerne: moisConcerne ?? this.moisConcerne,
      statut: statut ?? this.statut,
      methodePaiement: methodePaiement ?? this.methodePaiement,
      referenceTransaction: referenceTransaction ?? this.referenceTransaction,
      metadata: metadata ?? this.metadata,
    );
  }

  /// Vérifie si le paiement est en retard
  bool get isLate {
    final now = DateTime.now();
    final paymentMonth = DateTime(
      datePaiement.year,
      datePaiement.month,
      1,
    );
    final currentMonth = DateTime(now.year, now.month, 1);

    return statut != 'paye' && paymentMonth.isBefore(currentMonth);
  }

  /// Obtient le statut formaté pour l'affichage
  String get statutFormate {
    switch (statut) {
      case 'paye':
        return 'Payé';
      case 'en_attente':
        return 'En attente';
      case 'echoue':
        return 'Échoué';
      case 'rembourse':
        return 'Remboursé';
      default:
        return statut;
    }
  }

  /// Obtient la couleur associée au statut
  Color get statutColor {
    switch (statut) {
      case 'paye':
        return Colors.green;
      case 'en_attente':
        return Colors.orange;
      case 'echoue':
        return Colors.red;
      case 'rembourse':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  @override
  String toString() {
    return 'Paiement(id: $id, montant: $montant, statut: $statut, date: $datePaiement)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is Paiement &&
        other.id == id &&
        other.bailId == bailId &&
        other.locataireUid == locataireUid &&
        other.montant == montant &&
        other.datePaiement == datePaiement &&
        other.statut == statut;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        bailId.hashCode ^
        locataireUid.hashCode ^
        montant.hashCode ^
        datePaiement.hashCode ^
        statut.hashCode;
  }
}

/// Énumération des méthodes de paiement disponibles
enum MethodePaiement {
  mobileMoney('Mobile Money'),
  virementBancaire('Virement bancaire'),
  especes('Espèces'),
  carteCredit('Carte de crédit');

  const MethodePaiement(this.label);
  final String label;
}

/// Énumération des statuts de paiement
enum StatutPaiement {
  enAttente('en_attente'),
  paye('paye'),
  echoue('echoue'),
  rembourse('rembourse');

  const StatutPaiement(this.value);
  final String value;

  String get label {
    switch (this) {
      case StatutPaiement.enAttente:
        return 'En attente';
      case StatutPaiement.paye:
        return 'Payé';
      case StatutPaiement.echoue:
        return 'Échoué';
      case StatutPaiement.rembourse:
        return 'Remboursé';
    }
  }
}
