import 'package:flutter/material.dart';
import 'package:e_bail_intelligent/services/tenant_invitation_service.dart';
import 'package:e_bail_intelligent/models/propriete.dart';
import 'package:e_bail_intelligent/models/result_wrapper.dart';

class AddTenantDialog extends StatefulWidget {
  final Propriete property;
  final String propertyId;

  const AddTenantDialog({
    super.key,
    required this.property,
    required this.propertyId,
  });

  @override
  State<AddTenantDialog> createState() => _AddTenantDialogState();
}

class _AddTenantDialogState extends State<AddTenantDialog> {
  final _formKey = GlobalKey<FormState>();
  final _searchController = TextEditingController();
  final _messageController = TextEditingController();
  final _invitationService = TenantInvitationService();

  bool _isSearching = false;
  bool _isSending = false;
  bool _isDirectAdd = false;
  Map<String, dynamic>? _foundTenant;

  @override
  void dispose() {
    _searchController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _searchTenant() async {
    if (_searchController.text.trim().isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Veuillez saisir un email ou nom d\'utilisateur'),
          ),
        );
      }
      return;
    }

    setState(() {
      _isSearching = true;
      _foundTenant = null;
    });

    try {
      final result = await _invitationService.findTenantByEmailOrUsername(
        _searchController.text.trim(),
      );

      if (mounted) {
        setState(() {
          if (result.isSuccess) {
            _foundTenant = result.data;
          } else {
            _foundTenant = null;
          }
          _isSearching = false;
        });

        if (!result.isSuccess || result.data == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                result.errorMessage ??
                    'Aucun locataire trouvé avec ces informations',
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSearching = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur lors de la recherche: $e')),
        );
      }
    }
  }

  Future<void> _sendInvitation() async {
    if (_foundTenant == null) return;

    setState(() {
      _isSending = true;
    });

    try {
      final result = await _invitationService.sendTenantInvitation(
        tenantUid: _foundTenant!['uid'],
        propertyId: widget.propertyId,
        property: widget.property,
        personalMessage:
        _messageController.text.trim().isEmpty
            ? null
            : _messageController.text.trim(),
      );

      if (mounted) {
        if (result.isSuccess) {
          Navigator.of(context).pop(true);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Invitation envoyée avec succès !'),
              backgroundColor: Colors.green,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                result.errorMessage ??
                    'Erreur lors de l\'envoi de l\'invitation',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  Future<void> _addTenantDirectly() async {
    if (_foundTenant == null) return;

    setState(() {
      _isSending = true;
    });

    try {
      final result = await _invitationService.addTenantDirectly(
        tenantUid: _foundTenant!['uid'],
        propertyId: widget.propertyId,
        property: widget.property,
      );

      if (mounted) {
        if (result.isSuccess) {
          Navigator.of(context).pop(true);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Locataire ajouté avec succès !'),
              backgroundColor: Colors.green,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                result.errorMessage ?? 'Erreur lors de l\'ajout du locataire',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  // Helper method to build the dialog title section
  Widget _buildTitleSection(BuildContext context) {
    const bailleurGradient = LinearGradient(
      colors: [Color(0xFF8E2DE2), Color(0xFF4A00E0)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            gradient: bailleurGradient,
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(
            Icons.person_add,
            color: Colors.white,
            size: 24,
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Text(
            'Ajouter un locataire',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Color(0xFF4A00E0),
            ),
          ),
        ),
        IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close),
        ),
      ],
    );
  }

  // Helper method to build the property info section
  Widget _buildPropertyInfo() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Logement à attribuer :',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Color(0xFF4A00E0),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            widget.property.adresse,
            style: const TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 4),
          Text(
            'Loyer: ${widget.property.loyer.toStringAsFixed(0)} FCFA/mois',
            style: const TextStyle(
              fontSize: 14,
              color: Colors.green,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // Helper method to build the tenant search section
  Widget _buildSearchSection() {
    const bailleurGradient = LinearGradient(
      colors: [Color(0xFF8E2DE2), Color(0xFF4A00E0)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Rechercher le locataire :',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Email ou nom d\'utilisateur',
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey[300]!),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: Color(0xFF4A00E0),
                    ),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Veuillez saisir un email ou nom d\'utilisateur';
                  }
                  return null;
                },
                onFieldSubmitted: (_) => _searchTenant(),
              ),
            ),
            const SizedBox(width: 12),
            Container(
              decoration: BoxDecoration(
                gradient: bailleurGradient,
                borderRadius: BorderRadius.circular(12),
              ),
              child: IconButton(
                onPressed: _isSearching ? null : _searchTenant,
                icon:
                _isSearching
                    ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Colors.white,
                    ),
                  ),
                )
                    : const Icon(Icons.search, color: Colors.white),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // Helper method to build the result and direct add switch
  Widget _buildFoundTenantSection() {
    if (_foundTenant == null) {
      return const SizedBox.shrink();
    }
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.green[50],
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.green[200]!),
          ),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: Colors.green,
                child: Text(
                  (_foundTenant!['data']['displayName'] ?? 'L')[0]
                      .toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _foundTenant!['data']['displayName'] ??
                          'Nom non renseigné',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      _foundTenant!['data']['email'] ?? '',
                      style: TextStyle(
                        color: Colors.grey[600],
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.check_circle, color: Colors.green),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            const Text(
              'Mode d\'ajout :',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(width: 12),
            Switch(
              value: _isDirectAdd,
              onChanged: (value) {
                setState(() {
                  _isDirectAdd = value;
                });
              },
            ),
            const Text(
              'Ajouter directement',
              style: TextStyle(fontSize: 16),
            ),
          ],
        ),
      ],
    );
  }

  // Helper method to build the personal message section
  Widget _buildMessageSection() {
    if (_isDirectAdd) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Message personnalisé (optionnel) :',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: _messageController,
          maxLines: 3,
          decoration: InputDecoration(
            hintText: 'Ajoutez un message pour le locataire...',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey[300]!),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFF4A00E0)),
            ),
          ),
        ),
      ],
    );
  }

  // Helper method to build the action buttons
  Widget _buildActionButtons() {
    const bailleurGradient = LinearGradient(
      colors: [Color(0xFF8E2DE2), Color(0xFF4A00E0)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
    if (_foundTenant == null) {
      return const SizedBox.shrink();
    }
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              side: const BorderSide(color: Color(0xFF4A00E0)),
            ),
            child: const Text(
              'Annuler',
              style: TextStyle(color: Color(0xFF4A00E0)),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              gradient: bailleurGradient,
              borderRadius: BorderRadius.circular(12),
            ),
            child: ElevatedButton(
              onPressed:
              _isSending
                  ? null
                  : _isDirectAdd
                  ? _addTenantDirectly
                  : _sendInvitation,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child:
              _isSending
                  ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    Colors.white,
                  ),
                ),
              )
                  : Text(
                _isDirectAdd
                    ? 'Ajouter le locataire'
                    : 'Envoyer l\'invitation',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // We use a ConstrainedBox to ensure the dialog doesn't get too wide on large screens.
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        // Use SingleChildScrollView to prevent overflow on small screens (e.g., in landscape mode)
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildTitleSection(context),
                  const SizedBox(height: 20),
                  _buildPropertyInfo(),
                  const SizedBox(height: 20),
                  _buildSearchSection(),
                  const SizedBox(height: 16),
                  _buildFoundTenantSection(),
                  const SizedBox(height: 16),
                  _buildMessageSection(),
                  if (_foundTenant != null) const SizedBox(height: 24),
                  _buildActionButtons(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
