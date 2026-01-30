const admin = require('firebase-admin');
const functions = require('firebase-functions');

// Firebase Admin SDK est déjà initialisé dans index.js
// Pas besoin de réinitialiser ici

const db = admin.firestore();
const messaging = admin.messaging();

/**
 * Service de notification pour eBail Intelligent
 */
class NotificationService {
  
  /**
   * Envoyer une notification à un utilisateur spécifique
   * @param {string} userId - ID de l'utilisateur destinataire
   * @param {Object} notification - Objet de notification
   * @param {Object} data - Données supplémentaires
   */
  async sendToUser(userId, notification, data = {}) {
    try {
      // Récupérer le token FCM de l'utilisateur
      const userDoc = await db.collection('utilisateurs').doc(userId).get();
      if (!userDoc.exists) {
        console.log(`Utilisateur ${userId} non trouvé`);
        return;
      }

      const userData = userDoc.data();
      const fcmToken = userData.fcmToken;

      let response = null;

      if (fcmToken) {
        // Préparer le message
        const message = {
          token: fcmToken,
          notification: {
            title: notification.title,
            body: notification.body,
            imageUrl: notification.imageUrl || null
          },
          data: {
            ...data,
            click_action: 'FLUTTER_NOTIFICATION_CLICK',
            sound: 'default',
            badge: '1'
          },
          android: {
            notification: {
              sound: 'default',
              channelId: 'ebail_notifications',
              priority: 'high',
              defaultSound: true,
              defaultVibrateTimings: true,
              icon: 'ic_launcher'
            }
          },
          apns: {
            payload: {
              aps: {
                sound: 'default',
                badge: 1
              }
            }
          }
        };

        // Envoyer la notification
        response = await messaging.send(message);
        console.log(`Notification envoyée avec succès: ${response}`);
      } else {
        console.log(`Token FCM non trouvé pour l'utilisateur ${userId}, enregistrement Firestore uniquement`);
      }

      // Sauvegarder la notification dans Firestore (toujours)
      await this.saveNotification(userId, notification, data);

      return response || 'saved_without_push';
    } catch (error) {
      console.error('Erreur lors de l\'envoi de notification:', error);
      throw error;
    }
  }

  /**
   * Envoyer une notification à plusieurs utilisateurs
   * @param {Array} userIds - Liste des IDs utilisateurs
   * @param {Object} notification - Objet de notification
   * @param {Object} data - Données supplémentaires
   */
  async sendToMultipleUsers(userIds, notification, data = {}) {
    try {
      const tokens = [];
      
      // Récupérer tous les tokens FCM
      for (const userId of userIds) {
        const userDoc = await db.collection('utilisateurs').doc(userId).get();
        if (userDoc.exists) {
          const userData = userDoc.data();
          if (userData.fcmToken) {
            tokens.push(userData.fcmToken);
          }
        }
      }

      if (tokens.length === 0) {
        console.log('Aucun token FCM trouvé');
        return { successCount: 0, failureCount: userIds.length };
      }

      // Envoyer en lot
      const message = {
        notification: {
          title: notification.title,
          body: notification.body,
          imageUrl: notification.imageUrl || null
        },
        data: {
          ...data,
          click_action: 'FLUTTER_NOTIFICATION_CLICK',
          sound: 'default',
          badge: '1'
        },
        android: {
          notification: {
            sound: 'default',
            channelId: 'ebail_notifications',
            priority: 'high',
            defaultSound: true,
            defaultVibrateTimings: true,
            icon: 'ic_launcher'
          }
        },
        apns: {
          payload: {
            aps: {
              sound: 'default',
              badge: 1
            }
          }
        },
        tokens: tokens
      };

      const response = await messaging.sendMulticast(message);
      console.log(`Notifications envoyées: ${response.successCount}/${tokens.length}`);

      // Sauvegarder les notifications
      for (const userId of userIds) {
        await this.saveNotification(userId, notification, data);
      }

      return {
        successCount: response.successCount,
        failureCount: response.failureCount
      };
    } catch (error) {
      console.error('Erreur lors de l\'envoi de notifications multiples:', error);
      throw error;
    }
  }

  /**
   * Envoyer une notification à tous les utilisateurs d'un rôle spécifique
   * @param {string} role - Rôle des utilisateurs (bailleur/locataire)
   * @param {Object} notification - Objet de notification
   * @param {Object} data - Données supplémentaires
   */
  async sendToRole(role, notification, data = {}) {
    try {
      const usersSnapshot = await db.collection('utilisateurs')
        .where('role', '==', role)
        .get();

      const userIds = usersSnapshot.docs.map(doc => doc.id);
      
      if (userIds.length === 0) {
        console.log(`Aucun utilisateur trouvé avec le rôle ${role}`);
        return { successCount: 0, failureCount: 0 };
      }

      return await this.sendToMultipleUsers(userIds, notification, data);
    } catch (error) {
      console.error('Erreur lors de l\'envoi de notification par rôle:', error);
      throw error;
    }
  }

  /**
   * Sauvegarder une notification dans Firestore
   * @param {string} userId - ID de l'utilisateur
   * @param {Object} notification - Objet de notification
   * @param {Object} data - Données supplémentaires
   */
  async saveNotification(userId, notification, data = {}) {
    try {
      await db.collection('utilisateurs').doc(userId)
        .collection('notifications')
        .add({
          title: notification.title,
          body: notification.body,
          imageUrl: notification.imageUrl || null,
          data: data,
          read: false,
          isRead: false,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
          type: data.type || 'general'
        });
    } catch (error) {
      console.error('Erreur lors de la sauvegarde de la notification:', error);
    }
  }

  /**
   * Marquer une notification comme lue
   * @param {string} userId - ID de l'utilisateur
   * @param {string} notificationId - ID de la notification
   */
  async markAsRead(userId, notificationId) {
    try {
      await db.collection('utilisateurs').doc(userId)
        .collection('notifications')
        .doc(notificationId)
        .update({
          read: true,
          isRead: true,
          readAt: admin.firestore.FieldValue.serverTimestamp()
        });
    } catch (error) {
      console.error('Erreur lors du marquage de la notification:', error);
      throw error;
    }
  }

  /**
   * Supprimer une notification
   * @param {string} userId - ID de l'utilisateur
   * @param {string} notificationId - ID de la notification
   */
  async deleteNotification(userId, notificationId) {
    try {
      await db.collection('utilisateurs').doc(userId)
        .collection('notifications')
        .doc(notificationId)
        .delete();
    } catch (error) {
      console.error('Erreur lors de la suppression de la notification:', error);
      throw error;
    }
  }

  /**
   * Récupérer les notifications d'un utilisateur
   * @param {string} userId - ID de l'utilisateur
   * @param {number} limit - Nombre maximum de notifications
   */
  async getUserNotifications(userId, limit = 50) {
    try {
      const snapshot = await db.collection('utilisateurs').doc(userId)
        .collection('notifications')
        .orderBy('createdAt', 'desc')
        .limit(limit)
        .get();

      return snapshot.docs.map(doc => ({
        id: doc.id,
        ...doc.data()
      }));
    } catch (error) {
      console.error('Erreur lors de la récupération des notifications:', error);
      throw error;
    }
  }
}

module.exports = NotificationService;
