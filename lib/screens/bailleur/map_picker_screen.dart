// lib/screens/bailleur/map_picker_screen.dart
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geocoding/geocoding.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class MapPickerScreen extends StatefulWidget {
  final double? initialLatitude;
  final double? initialLongitude;
  final bool isPickingMode;
  final String googleMapsApiKey; // La clé API est maintenant obligatoire pour la recherche

  const MapPickerScreen({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
    this.isPickingMode = false,
    required this.googleMapsApiKey, // Nous exigeons maintenant la clé API dans le constructeur
  });

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  // Contrôleur de la carte Google Maps
  late GoogleMapController _mapController;
  final LatLng _initialCenter = const LatLng(3.8480, 11.5021); // Yaoundé, Cameroon
  LatLng? _selectedPoint;
  String _selectedAddress = '';

  // Set pour stocker les marqueurs sur la carte
  Set<Marker> _markers = {};

  @override
  void initState() {
    super.initState();
    // Utiliser les coordonnées initiales fournies si disponibles
    if (widget.initialLatitude != null && widget.initialLongitude != null) {
      _selectedPoint = LatLng(widget.initialLatitude!, widget.initialLongitude!);
      _updateMarkerAndAddress(_selectedPoint!);
    }
  }

  void _updateMarkerAndAddress(LatLng point) {
    setState(() {
      _selectedPoint = point;
      _markers = {
        Marker(
          markerId: const MarkerId('selected_location'),
          position: point,
        ),
      };
    });
    _getAddressFromCoordinates(point);
  }

  // Géocodage pour convertir les coordonnées en une adresse lisible
  Future<void> _getAddressFromCoordinates(LatLng point) async {
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(point.latitude, point.longitude);
      if (placemarks.isNotEmpty) {
        final placemark = placemarks.first;
        setState(() {
          _selectedAddress = "${placemark.street ?? ''}, ${placemark.locality ?? ''}, ${placemark.country ?? ''}";
        });
      }
    } catch (e) {
      print("Erreur de géocodage inverse : $e");
      setState(() {
        _selectedAddress = 'Adresse non trouvée';
      });
    }
  }

  // Effectue une recherche d'adresse à l'aide de l'API Google Places
  Future<List<String>> _searchAddress(String query) async {
    // La vérification de la clé n'est plus nécessaire car elle est maintenant requise
    if (query.isEmpty) {
      return const Iterable<String>.empty().toList();
    }
    const String baseUrl = 'https://maps.googleapis.com/maps/api/place/autocomplete/json';
    final String request = '$baseUrl?input=$query&key=${widget.googleMapsApiKey}&language=fr';

    final response = await http.get(Uri.parse(request));
    if (response.statusCode == 200) {
      final jsonResponse = jsonDecode(response.body);
      final predictions = jsonResponse['predictions'] as List;
      return predictions.map((p) => p['description'] as String).toList();
    } else {
      return const Iterable<String>.empty().toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sélectionner un Emplacement'),
        actions: [
          IconButton(
            icon: const Icon(Icons.check),
            onPressed: () {
              if (_selectedPoint != null) {
                // Retourne les coordonnées sélectionnées au widget appelant
                Navigator.of(context).pop(_selectedPoint);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Veuillez d\'abord sélectionner un point sur la carte.')),
                );
              }
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          // Google Map widget
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: _selectedPoint ?? _initialCenter,
              zoom: 15.0,
            ),
            onMapCreated: (controller) {
              _mapController = controller;
              // Si une position initiale est fournie, la caméra y sera centrée
              if (widget.initialLatitude != null && widget.initialLongitude != null) {
                _mapController.animateCamera(CameraUpdate.newLatLngZoom(_selectedPoint!, 15.0));
              }
            },
            onTap: (latLng) {
              // Permet la sélection de position en tapant sur la carte
              _updateMarkerAndAddress(latLng);
            },
            markers: _markers,
            myLocationEnabled: true, // Pour afficher la position actuelle de l'utilisateur
            myLocationButtonEnabled: true, // Pour afficher le bouton de centrage sur la position actuelle
          ),

          // Search bar with suggestions
          Positioned(
            top: 10,
            left: 10,
            right: 10,
            child: _buildSearchBar(),
          ),

          // Display selected address at the bottom
          Positioned(
            bottom: 10,
            left: 10,
            right: 10,
            child: Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Row(
                  children: [
                    const Icon(Icons.info, color: Colors.blue),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _selectedAddress.isEmpty ? 'Touchez la carte pour sélectionner une position.' : _selectedAddress,
                        style: const TextStyle(fontSize: 16),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Helper widget for the search bar with address suggestions
  Widget _buildSearchBar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.5),
            spreadRadius: 1,
            blurRadius: 5,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Autocomplete<String>(
        optionsBuilder: (TextEditingValue textEditingValue) async {
          if (textEditingValue.text.isEmpty) {
            return const Iterable<String>.empty();
          }
          // Appelle la nouvelle fonction de recherche d'adresse
          return await _searchAddress(textEditingValue.text);
        },
        onSelected: (String selection) async {
          try {
            // Utilise geocoding pour obtenir les coordonnées de la sélection
            List<Location> locations = await locationFromAddress(selection);
            if (locations.isNotEmpty) {
              final location = locations.first;
              final LatLng newPoint = LatLng(location.latitude, location.longitude);
              _mapController.animateCamera(CameraUpdate.newLatLngZoom(newPoint, 15.0));
              _updateMarkerAndAddress(newPoint);
            }
          } catch (e) {
            print("Erreur de géocodage : $e");
          }
        },
        fieldViewBuilder: (context, textEditingController, focusNode, onFieldSubmitted) {
          return TextField(
            controller: textEditingController,
            focusNode: focusNode,
            decoration: InputDecoration(
              hintText: 'Rechercher une adresse...',
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
              suffixIcon: IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () {
                  textEditingController.clear();
                },
              ),
            ),
          );
        },
      ),
    );
  }
}
