import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/notification_service.dart';
import '../../constants/app_constants.dart';
import '../locataire/tenant_invitations_screen.dart';

/// Écran de liste des notifications
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({Key? key}) : super(key: key);

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final NotificationService _notificationService = NotificationService();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String? _userRole;

  @override
  void initState() {
    super.initState();
    _loadUserRole();
  }

  Future<void> _loadUserRole() async {
    final user = _auth.currentUser;
    if (user != null) {
      try {
        final userDoc =
            await _firestore
                .collection(AppConstants.collectionUsers)
                .doc(user.uid)
                .get();
        if (userDoc.exists) {
          setState(() {
            _userRole = userDoc.data()?['role'] ?? 'locataire';
          });
        }
      } catch (e) {
        setState(() {
          _userRole = 'locataire'; // Valeur par défaut
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    // Couleurs selon le rôle
    final primaryColor =
        _userRole == 'bailleur'
            ? const Color(0xFF8B5CF6)
            : const Color(0xFF3B82F6);

    final gradientColors =
        _userRole == 'bailleur'
            ? [const Color(0xFF8B5CF6), const Color(0xFFA855F7)]
            : [const Color(0xFF3B82F6), const Color(0xFF1D4ED8)];

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Notifications',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        flexibleSpace: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: gradientColors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: Colors.white),
            onSelected: (value) async {
              switch (value) {
                case 'mark_all_read':
                  await _notificationService.markAllNotificationsAsRead();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Toutes les notifications ont été marquées comme lues',
                        ),
                        backgroundColor: Colors.green,
                      ),
                    );
                  }
                  break;
                case 'delete_all':
                  _showDeleteAllDialog();
                  break;
              }
            },
            itemBuilder:
                (context) => [
                  const PopupMenuItem(
                    value: 'mark_all_read',
                    child: Row(
                      children: [
                        Icon(Icons.mark_email_read),
                        SizedBox(width: 8),
                        Text('Marquer tout comme lu'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'delete_all',
                    child: Row(
                      children: [
                        Icon(Icons.delete_sweep, color: Colors.red),
                        SizedBox(width: 8),
                        Text(
                          'Supprimer tout',
                          style: TextStyle(color: Colors.red),
                        ),
                      ],
                    ),
                  ),
                ],
          ),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors:
                isDarkMode
                    ? [Colors.grey[900]!, Colors.grey[800]!]
                    : [Colors.grey[50]!, Colors.white],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: StreamBuilder<List<Map<String, dynamic>>>(
          stream: _notificationService.getCompleteNotificationsStream(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Center(
                child: CircularProgressIndicator(color: primaryColor),
              );
            }

            if (snapshot.hasError) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.error_outline, size: 64, color: Colors.red[300]),
                    const SizedBox(height: 16),
                    Text(
                      'Erreur lors du chargement des notifications',
                      style: TextStyle(fontSize: 16, color: Colors.grey[600]),
                    ),
                  ],
                ),
              );
            }

            final notifications = snapshot.data ?? [];

            if (notifications.isEmpty) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.notifications_none,
                      size: 64,
                      color: Colors.grey[400],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Aucune notification',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                        color: Colors.grey[600],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Vous n\'avez pas encore de notifications',
                      style: TextStyle(fontSize: 14, color: Colors.grey[500]),
                    ),
                  ],
                ),
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: notifications.length,
              itemBuilder: (context, index) {
                final notification = notifications[index];
                return _buildNotificationCard(notification, primaryColor);
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildNotificationCard(
    Map<String, dynamic> notification,
    Color primaryColor,
  ) {
    final isRead = notification['read'] ?? false;
    final title = notification['title'] ?? 'Notification';
    final body = notification['body'] ?? '';
    final createdAt = notification['createdAt'];
    final type = notification['type'] ?? 'general';

    DateTime? dateTime;
    if (createdAt != null) {
      if (createdAt is DateTime) {
        dateTime = createdAt;
      } else if (createdAt.runtimeType.toString().contains('Timestamp')) {
        dateTime = createdAt.toDate();
      }
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: isRead ? 1 : 3,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side:
            isRead
                ? BorderSide.none
                : BorderSide(color: primaryColor.withOpacity(0.3), width: 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _handleNotificationTap(notification),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: isRead ? null : primaryColor.withOpacity(0.05),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _getNotificationIconColor(type).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  _getNotificationIcon(type),
                  color: _getNotificationIconColor(type),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight:
                                  isRead ? FontWeight.w500 : FontWeight.bold,
                              color: isRead ? Colors.grey[700] : Colors.black87,
                            ),
                          ),
                        ),
                        if (!isRead)
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: primaryColor,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                      ],
                    ),
                    if (body.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        body,
                        style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (dateTime != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _formatDateTime(dateTime),
                        style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                      ),
                    ],
                  ],
                ),
              ),
              PopupMenuButton<String>(
                icon: Icon(Icons.more_vert, color: Colors.grey[400], size: 18),
                onSelected:
                    (value) => _handleNotificationAction(value, notification),
                itemBuilder:
                    (context) => [
                      if (!isRead)
                        const PopupMenuItem(
                          value: 'mark_read',
                          child: Row(
                            children: [
                              Icon(Icons.mark_email_read, size: 16),
                              SizedBox(width: 8),
                              Text('Marquer comme lu'),
                            ],
                          ),
                        ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete, color: Colors.red, size: 16),
                            SizedBox(width: 8),
                            Text(
                              'Supprimer',
                              style: TextStyle(color: Colors.red),
                            ),
                          ],
                        ),
                      ),
                    ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _getNotificationIcon(String type) {
    switch (type) {
      case 'demande_logement':
        return Icons.home;
      case 'demande_ajout_locataire':
        return Icons.person_add;
      case 'paiement':
        return Icons.payment;
      case 'contrat':
        return Icons.description;
      case 'message':
        return Icons.message;
      default:
        return Icons.notifications;
    }
  }

  Color _getNotificationIconColor(String type) {
    switch (type) {
      case 'demande_logement':
        return Colors.blue;
      case 'demande_ajout_locataire':
        return Colors.green;
      case 'paiement':
        return Colors.orange;
      case 'contrat':
        return Colors.purple;
      case 'message':
        return Colors.teal;
      default:
        return Colors.grey;
    }
  }

  String _formatDateTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inDays > 7) {
      return DateFormat('dd/MM/yyyy à HH:mm').format(dateTime);
    } else if (difference.inDays > 0) {
      return '${difference.inDays} jour${difference.inDays > 1 ? 's' : ''} ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours} heure${difference.inHours > 1 ? 's' : ''} ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes} minute${difference.inMinutes > 1 ? 's' : ''} ago';
    } else {
      return 'À l\'instant';
    }
  }

  void _handleNotificationTap(Map<String, dynamic> notification) async {
    final notificationId = notification['id'];
    final isRead = notification['read'] ?? false;

    // Marquer comme lu si pas encore lu
    if (!isRead && notificationId != null) {
      await _notificationService.markNotificationAsRead(notificationId);
    }

    // Gérer la navigation selon le type de notification
    final type = notification['type'];
    final data = notification['data'] ?? {};

    switch (type) {
      case AppConstants.notificationTypeTenantAssignment:
      case 'demande_ajout_locataire':
      case 'invitation_logement':
        // Navigation vers l'écran des invitations de locataire
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => const TenantInvitationsScreen(),
          ),
        );
        break;
      case 'demande_logement':
        // Navigation vers l'écran des demandes de logement (Dashboard du bailleur - onglet Demandes)
        Navigator.of(context).popUntil((route) => route.isFirst);
        break;
      case AppConstants.notificationTypePayment:
      case 'paiement':
        // Navigation vers l'écran des paiements selon le rôle
        Navigator.of(context).popUntil((route) => route.isFirst);
        // Le dashboard gère déjà l'affichage des paiements dans ses onglets
        break;
      case AppConstants.notificationTypeContract:
      case 'contrat':
        // Navigation vers l'écran des contrats/biens loués
        Navigator.of(context).popUntil((route) => route.isFirst);
        break;
      case AppConstants.notificationTypeReport:
      case AppConstants.notificationTypeReportStatus:
      case 'signalement':
      case 'signalement_status':
        // Navigation vers l'écran des signalements
        Navigator.of(context).popUntil((route) => route.isFirst);
        break;
      default:
        // Afficher les détails de la notification
        _showNotificationDetails(notification);
        break;
    }
  }

  void _handleNotificationAction(
    String action,
    Map<String, dynamic> notification,
  ) async {
    final notificationId = notification['id'];

    switch (action) {
      case 'mark_read':
        if (notificationId != null) {
          await _notificationService.markNotificationAsRead(notificationId);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Notification marquée comme lue'),
                backgroundColor: Colors.green,
              ),
            );
          }
        }
        break;
      case 'delete':
        if (notificationId != null) {
          await _notificationService.deleteNotification(notificationId);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Notification supprimée'),
                backgroundColor: Colors.orange,
              ),
            );
          }
        }
        break;
    }
  }

  void _showNotificationDetails(Map<String, dynamic> notification) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(notification['title'] ?? 'Notification'),
            content: Text(notification['body'] ?? ''),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Fermer'),
              ),
            ],
          ),
    );
  }

  void _showDeleteAllDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Supprimer toutes les notifications'),
            content: const Text(
              'Êtes-vous sûr de vouloir supprimer toutes vos notifications ? '
              'Cette action est irréversible.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Annuler'),
              ),
              TextButton(
                onPressed: () async {
                  Navigator.of(context).pop();
                  await _notificationService.deleteAllNotifications();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Toutes les notifications ont été supprimées',
                        ),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                },
                style: TextButton.styleFrom(foregroundColor: Colors.red),
                child: const Text('Supprimer'),
              ),
            ],
          ),
    );
  }
}
