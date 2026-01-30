import 'package:cloud_firestore/cloud_firestore.dart';

/// Modèle pour représenter une notification
class NotificationModel {
  final String id;
  final String title;
  final String body;
  final String? imageUrl;
  final Map<String, dynamic> data;
  final bool read;
  final DateTime? createdAt;
  final DateTime? readAt;
  final String type;

  NotificationModel({
    required this.id,
    required this.title,
    required this.body,
    this.imageUrl,
    required this.data,
    required this.read,
    this.createdAt,
    this.readAt,
    required this.type,
  });

  /// Créer une notification depuis un document Firestore
  factory NotificationModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    
    return NotificationModel(
      id: doc.id,
      title: data['title'] ?? '',
      body: data['body'] ?? '',
      imageUrl: data['imageUrl'],
      data: Map<String, dynamic>.from(data['data'] ?? {}),
      read: data['read'] ?? false,
      createdAt: data['createdAt'] != null 
          ? (data['createdAt'] as Timestamp).toDate() 
          : null,
      readAt: data['readAt'] != null 
          ? (data['readAt'] as Timestamp).toDate() 
          : null,
      type: data['type'] ?? 'general',
    );
  }

  /// Convertir en Map pour Firestore
  Map<String, dynamic> toFirestore() {
    return {
      'title': title,
      'body': body,
      'imageUrl': imageUrl,
      'data': data,
      'read': read,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : null,
      'readAt': readAt != null ? Timestamp.fromDate(readAt!) : null,
      'type': type,
    };
  }

  /// Créer une copie avec des modifications
  NotificationModel copyWith({
    String? id,
    String? title,
    String? body,
    String? imageUrl,
    Map<String, dynamic>? data,
    bool? read,
    DateTime? createdAt,
    DateTime? readAt,
    String? type,
  }) {
    return NotificationModel(
      id: id ?? this.id,
      title: title ?? this.title,
      body: body ?? this.body,
      imageUrl: imageUrl ?? this.imageUrl,
      data: data ?? this.data,
      read: read ?? this.read,
      createdAt: createdAt ?? this.createdAt,
      readAt: readAt ?? this.readAt,
      type: type ?? this.type,
    );
  }

  /// Marquer comme lue
  NotificationModel markAsRead() {
    return copyWith(
      read: true,
      readAt: DateTime.now(),
    );
  }

  /// Obtenir l'icône selon le type de notification
  String getIcon() {
    switch (type) {
      case 'demande_logement':
        return '🏠';
      case 'paiement':
        return '💰';
      case 'nouveau_logement':
        return '🔔';
      case 'rappel_paiement':
        return '📅';
      case 'system':
        return '⚙️';
      default:
        return '📱';
    }
  }

  /// Obtenir la couleur selon le type de notification
  String getColor() {
    switch (type) {
      case 'demande_logement':
        return '#0078FD'; // Bleu
      case 'paiement':
        return '#4CAF50'; // Vert
      case 'nouveau_logement':
        return '#FF9800'; // Orange
      case 'rappel_paiement':
        return '#F44336'; // Rouge
      case 'system':
        return '#9C27B0'; // Violet
      default:
        return '#607D8B'; // Gris
    }
  }

  /// Obtenir le temps écoulé depuis la création
  String getTimeAgo() {
    if (createdAt == null) return 'À l\'instant';
    
    final now = DateTime.now();
    final difference = now.difference(createdAt!);
    
    if (difference.inDays > 0) {
      return 'Il y a ${difference.inDays} jour${difference.inDays > 1 ? 's' : ''}';
    } else if (difference.inHours > 0) {
      return 'Il y a ${difference.inHours} heure${difference.inHours > 1 ? 's' : ''}';
    } else if (difference.inMinutes > 0) {
      return 'Il y a ${difference.inMinutes} minute${difference.inMinutes > 1 ? 's' : ''}';
    } else {
      return 'À l\'instant';
    }
  }

  /// Vérifier si la notification est récente (moins de 24h)
  bool get isRecent {
    if (createdAt == null) return false;
    final now = DateTime.now();
    final difference = now.difference(createdAt!);
    return difference.inHours < 24;
  }

  /// Obtenir l'action à effectuer selon le type
  String? getAction() {
    return data['action'];
  }

  /// Obtenir l'ID de l'élément associé
  String? getAssociatedId() {
    switch (type) {
      case 'demande_logement':
        return data['demandeId'];
      case 'paiement':
        return data['paiementId'];
      case 'nouveau_logement':
      case 'rappel_paiement':
        return data['proprieteId'];
      default:
        return null;
    }
  }

  @override
  String toString() {
    return 'NotificationModel(id: $id, title: $title, type: $type, read: $read)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NotificationModel && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
