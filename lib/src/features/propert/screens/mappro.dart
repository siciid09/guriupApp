import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// Corrected imports to use the single source of truth for models
import 'package:guriup/src/features/hotels/models/hotel_model.dart';
import 'package:guriup/src/features/hotels/hotelview.dart';
import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:guriup/src/features/propert/screens/property_detail_screen.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';
import 'package:cached_network_image/cached_network_image.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen>
    with
        AutomaticKeepAliveClientMixin<MapScreen>,
        SingleTickerProviderStateMixin {
  final Completer<GoogleMapController> _controller = Completer();
  final PanelController _panelController = PanelController();

  // State variables for data
  List<Property> _propertiesOnMap = [];
  List<Hotel> _hotelsOnMap = [];
  Set<Marker> _markers = {};
  dynamic _selectedItem; // Can be a Property or a Hotel
  bool _isLoading = true;

  // Map state variables
  MapType _currentMapType = MapType.normal;
  final Set<Circle> _circles = {};
  String? _darkMapStyle;
  TabController? _tabController;

  // Custom marker icons
  BitmapDescriptor? _houseMarkerIcon;
  BitmapDescriptor? _houseMarkerIconSelected;
  BitmapDescriptor? _hotelMarkerIcon;
  BitmapDescriptor? _hotelMarkerIconSelected;

  // Store separate camera positions for each tab
  CameraPosition? _propertyCameraPosition;
  CameraPosition? _hotelCameraPosition;

  static const CameraPosition _initialCameraPosition = CameraPosition(
    target: LatLng(9.5639, 44.0619), // Hargeisa
    zoom: 13.0,
  );

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController!.addListener(_handleTabSelection);

    _propertyCameraPosition = _initialCameraPosition;
    _hotelCameraPosition = _initialCameraPosition;

    _loadMapStyle();
    _loadCustomMarkers().then((_) {
      _fetchData();
    });
  }

  void _handleTabSelection() async {
    if (!mounted) return;

    final controller = await _controller.future;
    final targetPosition = _tabController!.index == 0
        ? _propertyCameraPosition
        : _hotelCameraPosition;

    if (targetPosition != null) {
      controller.animateCamera(CameraUpdate.newCameraPosition(targetPosition));
    }

    setState(() {
      _selectedItem = null;
      _circles.clear();
      _updateMarkers(); 
      if (_panelController.isPanelOpen) {
        _panelController.close();
      }
    });
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  Future<void> _loadMapStyle() async {
    _darkMapStyle = await rootBundle.loadString('assets/map_style_dark.json');
  }

  Future<void> _setMapStyle() async {
    final controller = await _controller.future;
    final theme = Theme.of(context);
    if (theme.brightness == Brightness.dark) {
      await controller.setMapStyle(_darkMapStyle);
    } else {
      await controller.setMapStyle(null);
    }
  }

  Future<void> _loadCustomMarkers() async {
    try {
      _houseMarkerIcon = await BitmapDescriptor.fromAssetImage(
          const ImageConfiguration(size: Size(80, 80)),
          'assets/images/house_marker.png');
      _houseMarkerIconSelected = await BitmapDescriptor.fromAssetImage(
          const ImageConfiguration(size: Size(110, 110)),
          'assets/images/house_marker.png');

      _hotelMarkerIcon = _houseMarkerIcon; // Using same icon for now
      _hotelMarkerIconSelected = _houseMarkerIconSelected;
    } catch (e) {
      print("Error loading custom markers: $e");
      // Fallback to default markers
      _houseMarkerIcon =
          BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure);
      _houseMarkerIconSelected =
          BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue);
      _hotelMarkerIcon = _houseMarkerIcon;
      _hotelMarkerIconSelected = _houseMarkerIconSelected;
    }
  }

  Future<void> _fetchData() async {
    setState(() => _isLoading = true);
    await Future.wait([
      _fetchPropertiesWithCoordinates(),
      _fetchHotelsWithCoordinates(),
    ]);
    _updateMarkers();
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _fetchPropertiesWithCoordinates() async {
    try {
      // --- FIX: The original query was invalid and returned no data. ---
      // Firestore doesn't allow combining `isNotEqualTo` with other filters.
      // This is replaced with a `whereIn` query to correctly fetch all
      // properties that are not sold or archived.
      final snapshot = await FirebaseFirestore.instance
          .collection('property')
          .where('status', whereIn: ['available', 'rented_out'])
          .where('isArchived', isEqualTo: false)
          .get();

      final allProperties =
          snapshot.docs.map((doc) => Property.fromFirestore(doc)).toList();
      if (mounted) {
        setState(() {
          _propertiesOnMap =
              allProperties.where((p) => p.coordinates != null).toList();
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error loading properties: $e')));
      }
    }
  }

  Future<void> _fetchHotelsWithCoordinates() async {
    try {
      final snapshot =
          await FirebaseFirestore.instance.collection('hotels').get();
      final allHotels =
          snapshot.docs.map((doc) => Hotel.fromFirestore(doc)).toList();
      if (mounted) {
        setState(() {
          _hotelsOnMap = allHotels.where((h) => h.coordinates != null).toList();
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error loading hotels: $e')));
      }
    }
  }

  void _updateMarkers() {
    final newMarkers = <Marker>{};
    if (_tabController?.index == 0) {
      // Properties Tab
      for (final property in _propertiesOnMap) {
        final bool isSelected = _selectedItem?.id == property.id;
        newMarkers.add(
          Marker(
            markerId: MarkerId(property.id),
            position: property.coordinates!,
            icon: isSelected ? _houseMarkerIconSelected! : _houseMarkerIcon!,
            zIndex: isSelected ? 1.0 : 0.0,
            onTap: () => _handleMarkerTap(property),
          ),
        );
      }
    } else {
      // Hotels Tab
      for (final hotel in _hotelsOnMap) {
        final bool isSelected = _selectedItem?.id == hotel.id;
        newMarkers.add(
          Marker(
            markerId: MarkerId(hotel.id),
            position: hotel.coordinates!,
            icon: isSelected ? _hotelMarkerIconSelected! : _hotelMarkerIcon!,
            zIndex: isSelected ? 1.0 : 0.0,
            onTap: () => _handleMarkerTap(hotel),
          ),
        );
      }
    }

    if (mounted) {
      setState(() => _markers = newMarkers);
    }
  }

  void _handleMarkerTap(dynamic item) {
    final theme = Theme.of(context);
    setState(() {
      _selectedItem = item;
      _circles.clear();
      _circles.add(
        Circle(
          circleId: CircleId(item.id),
          center: item.coordinates!,
          radius: 150,
          strokeWidth: 3,
          strokeColor: theme.primaryColor,
          fillColor: theme.primaryColor.withOpacity(0.15),
        ),
      );
    });
    _updateMarkers();
    _animateToSelectedItem(item.coordinates!);
    if (_panelController.isPanelClosed) _panelController.open();
  }

  void _animateToSelectedItem(LatLng coordinates) async {
    final GoogleMapController controller = await _controller.future;
    controller.animateCamera(CameraUpdate.newLatLngZoom(coordinates, 15.0));
  }

  void _zoomIn() async {
    final GoogleMapController controller = await _controller.future;
    controller.animateCamera(CameraUpdate.zoomIn());
  }

  void _zoomOut() async {
    final GoogleMapController controller = await _controller.future;
    controller.animateCamera(CameraUpdate.zoomOut());
  }

  void _toggleMapType() {
    setState(() {
      _currentMapType =
          _currentMapType == MapType.normal ? MapType.hybrid : MapType.normal;
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text("Map View"),
        elevation: 0.5,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: theme.primaryColor,
          labelColor: theme.primaryColor,
          unselectedLabelColor: Colors.grey,
          tabs: const [
            Tab(icon: Icon(Icons.home_work_outlined), text: 'Properties'),
            Tab(icon: Icon(Icons.hotel_outlined), text: 'Hotels'),
          ],
        ),
      ),
      body: SlidingUpPanel(
        controller: _panelController,
        minHeight: 100,
        maxHeight: MediaQuery.of(context).size.height * 0.55,
        color: theme.cardColor,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(24.0),
          topRight: Radius.circular(24.0),
        ),
        panelBuilder: (sc) => _buildSlidingPanel(sc),
        body: _buildMapBody(),
        onPanelClosed: () {
          setState(() {
            _selectedItem = null;
            _circles.clear();
            _updateMarkers();
          });
        },
      ),
    );
  }

  Widget _buildMapBody() {
    final theme = Theme.of(context);
    return Stack(
      children: [
        GoogleMap(
          mapType: _currentMapType,
          initialCameraPosition: _initialCameraPosition,
          onMapCreated: (GoogleMapController controller) {
            _controller.complete(controller);
            _setMapStyle();
          },
          onCameraIdle: () async {
            final GoogleMapController controller = await _controller.future;
            final position = await controller.getVisibleRegion();
            final center = LatLng(
              (position.northeast.latitude + position.southwest.latitude) / 2,
              (position.northeast.longitude + position.southwest.longitude) / 2,
            );
            final zoom = await controller.getZoomLevel();
            final currentPosition = CameraPosition(target: center, zoom: zoom);

            if (_tabController?.index == 0) {
              _propertyCameraPosition = currentPosition;
            } else {
              _hotelCameraPosition = currentPosition;
            }
          },
          markers: _markers,
          circles: _circles,
          zoomControlsEnabled: false,
          onTap: (LatLng position) {
            if (_panelController.isPanelOpen) _panelController.close();
            setState(() {
              _selectedItem = null;
              _circles.clear();
              _updateMarkers();
            });
          },
        ),
        Positioned(
          top: 16,
          right: 16,
          child: SafeArea(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              decoration: BoxDecoration(
                color: theme.cardColor.withOpacity(0.9),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 10,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Column(
                children: [
                  IconButton(
                    icon: Icon(Icons.add,
                        color: theme.textTheme.bodyLarge?.color),
                    onPressed: _zoomIn,
                  ),
                  const Divider(height: 8, indent: 8, endIndent: 8),
                  IconButton(
                    icon: Icon(Icons.remove,
                        color: theme.textTheme.bodyLarge?.color),
                    onPressed: _zoomOut,
                  ),
                  const Divider(height: 8, indent: 8, endIndent: 8),
                  IconButton(
                    icon: Icon(Icons.layers_outlined,
                        color: theme.textTheme.bodyLarge?.color),
                    onPressed: _toggleMapType,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_isLoading)
          Container(
            color: theme.scaffoldBackgroundColor.withOpacity(0.5),
            child: const Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }

  Widget _buildSlidingPanel(ScrollController sc) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Container(
          width: 40,
          height: 5,
          margin: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: theme.textTheme.bodyLarge?.color?.withOpacity(0.2),
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        Expanded(
          child: _selectedItem == null
              ? _buildNearbyList(sc)
              : _buildSelectedView(sc),
        ),
      ],
    );
  }

  Widget _buildNearbyList(ScrollController sc) {
    final theme = Theme.of(context);
    final bool isPropertiesTab = _tabController?.index == 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0),
          child: Text(
            isPropertiesTab ? "Properties Near You" : "Hotels Near You",
            style: theme.textTheme.headlineLarge?.copyWith(fontSize: 20),
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder: (Widget child, Animation<double> animation) {
              return FadeTransition(opacity: animation, child: child);
            },
            child: isPropertiesTab
                ? _buildPropertiesListView(sc)
                : _buildHotelsListView(sc),
          ),
        ),
      ],
    );
  }

  Widget _buildPropertiesListView(ScrollController sc) {
    if (_propertiesOnMap.isEmpty) {
      return const Center(
          key: ValueKey('no_properties'),
          child: Text("No properties with locations found."));
    }
    return ListView.builder(
      key: const ValueKey('properties_list'),
      controller: sc,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      itemCount: _propertiesOnMap.length,
      itemBuilder: (context, index) =>
          _buildPropertyListItem(_propertiesOnMap[index]),
    );
  }

  Widget _buildHotelsListView(ScrollController sc) {
    if (_hotelsOnMap.isEmpty) {
      return const Center(
          key: ValueKey('no_hotels'),
          child: Text("No hotels with locations found."));
    }
    return ListView.builder(
      key: const ValueKey('hotels_list'),
      controller: sc,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      itemCount: _hotelsOnMap.length,
      itemBuilder: (context, index) => _buildHotelListItem(_hotelsOnMap[index]),
    );
  }

  Widget _buildSelectedView(ScrollController sc) {
    final theme = Theme.of(context);
    final item = _selectedItem!;

    Widget listItem;
    VoidCallback viewDetailsAction;

    if (item is Property) {
      listItem = _buildPropertyListItem(item, isSelected: true);
      viewDetailsAction = () {
        Navigator.of(context).push(MaterialPageRoute(
          builder: (context) => PropertyDetailScreen(property: item),
        ));
      };
    } else if (item is Hotel) {
      listItem = _buildHotelListItem(item, isSelected: true);
      viewDetailsAction = () {
        Navigator.of(context).push(MaterialPageRoute(
          builder: (context) => HotelDetailScreen(hotel: item),
        ));
      };
    } else {
      return const Center(child: Text("Invalid selection"));
    }

    return ListView(
      controller: sc,
      padding: EdgeInsets.zero,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 20.0, right: 8.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  "Selected Item",
                  style: theme.textTheme.headlineLarge?.copyWith(fontSize: 20),
                ),
              ),
              IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    setState(() {
                      _selectedItem = null;
                      _circles.clear();
                    });
                    _updateMarkers();
                  })
            ],
          ),
        ),
        listItem,
        Padding(
          padding: const EdgeInsets.all(20.0),
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 50),
              backgroundColor: theme.primaryColor,
              foregroundColor: theme.colorScheme.onPrimary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: viewDetailsAction,
            child: const Text("View Details", style: TextStyle(fontSize: 16)),
          ),
        )
      ],
    );
  }

  Widget _buildPropertyListItem(Property property, {bool isSelected = false}) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: () => _handleMarkerTap(property),
      child: Card(
        color: theme.scaffoldBackgroundColor,
        elevation: isSelected ? 4 : 1,
        margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: isSelected
              ? BorderSide(color: theme.primaryColor, width: 2)
              : BorderSide(color: theme.dividerColor.withOpacity(0.5)),
        ),
        child: SizedBox(
          height: 120,
          child: Row(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  bottomLeft: Radius.circular(16),
                ),
                child: CachedNetworkImage(
                  imageUrl: property.images.isNotEmpty
                      ? property.images.first
                      : 'https://placehold.co/400/grey/white?text=No+Image',
                  width: 110,
                  height: 120,
                  fit: BoxFit.cover,
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        property.type.toUpperCase(),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.primaryColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        property.title,
                        style: theme.textTheme.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        property.isForSale ? 'For Sale' : 'For Rent',
                        style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.textTheme.bodyMedium?.color
                                ?.withOpacity(0.7)),
                      ),
                      const Spacer(),
                      Text(
                        property.displayPrice,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: theme.primaryColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHotelListItem(Hotel hotel, {bool isSelected = false}) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: () => _handleMarkerTap(hotel),
      child: Card(
        color: theme.scaffoldBackgroundColor,
        elevation: isSelected ? 4 : 1,
        margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: isSelected
              ? BorderSide(color: theme.primaryColor, width: 2)
              : BorderSide(color: theme.dividerColor.withOpacity(0.5)),
        ),
        child: SizedBox(
          height: 120,
          child: Row(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  bottomLeft: Radius.circular(16),
                ),
                child: CachedNetworkImage(
                  imageUrl: hotel.images.isNotEmpty
                      ? hotel.images.first
                      : 'https://placehold.co/400/grey/white?text=No+Image',
                  width: 110,
                  height: 120,
                  fit: BoxFit.cover,
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hotel.name,
                        style: theme.textTheme.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.location_on_outlined,
                              color: theme.textTheme.bodySmall?.color,
                              size: 14),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              '${hotel.area}, ${hotel.city}',
                              style: theme.textTheme.bodySmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.star, color: Colors.amber, size: 16),
                          const SizedBox(width: 4),
                          Text(
                            hotel.rating.toStringAsFixed(1),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Text(
                        hotel.displayPrice,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: theme.primaryColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }
}