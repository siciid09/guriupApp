import 'dart:async';
import 'dart:ui'; // ✅ Required for Glassmorphism effects
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:google_fonts/google_fonts.dart'; // ✅ Added for modern typography
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:guriup/src/core/language_provider.dart';
import 'package:guriup/src/features/admin/screens/newdash/subscription_provider.dart';
import 'package:guriup/src/features/admin/screens/plans.dart';

// Using single source of truth for models
import 'package:guriup/src/features/hotels/models/hotel_model.dart';
import 'package:guriup/src/features/hotels/hotelview.dart';
import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:guriup/src/features/propert/provider/filter_provider.dart';
import 'package:guriup/src/features/propert/screens/property_detail_screen.dart';
import 'package:provider/provider.dart';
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
  // FIX: Removed 'final' so we can reset the completer if the map remounts
  Completer<GoogleMapController> _controller = Completer();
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

    // ✅ UNLOCKED: Everyone gets to see the map, but it only fetches premium listings!
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadMapStyle();
      _loadCustomMarkers().then((_) {
        _fetchData();
      });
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
    setState(() => _isLoading = true);
    try {
      final List<String> premiumTiers = [
        'pro',
        'premium',
        'agent_pro',
        'admin',
        'Pro',
        'Premium'
      ];

      // 1. Fetch Premium IDs from ONLY the 'agents' collection
      final agentsSnap = await FirebaseFirestore.instance
          .collection('agents')
          .where('planTier', whereIn: premiumTiers)
          .get();

      List<String> premiumList = agentsSnap.docs.map((doc) => doc.id).toList();

      if (premiumList.isEmpty) {
        if (mounted) {
          setState(() {
            _propertiesOnMap = [];
            _updateMarkers();
          });
        }
        return;
      }

      // 2. Fetch properties ONLY for these premium agents
      List<Property> fetchedProperties = [];

      // Firestore 'whereIn' limits to 10, so we chunk the IDs
      for (var i = 0; i < premiumList.length; i += 10) {
        final chunk = premiumList.sublist(
            i, i + 10 > premiumList.length ? premiumList.length : i + 10);

        // ✅ Fetch all properties owned by these agents
        final propSnapshot = await FirebaseFirestore.instance
            .collection('property')
            .where('agentId', whereIn: chunk)
            .get();

        // ✅ Filter locally to bypass Firestore Index crashes
        fetchedProperties.addAll(propSnapshot.docs
            .map((doc) => Property.fromFirestore(doc))
            .where((p) => p.status == 'available' && p.isArchived == false));
      }

      if (mounted) {
        setState(() {
          // 3. Filter to only properties that actually have GPS coordinates
          _propertiesOnMap =
              fetchedProperties.where((p) => p.coordinates != null).toList();
          _updateMarkers();
        });
      }
    } catch (e) {
      debugPrint("Map Property Fetch Error: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchHotelsWithCoordinates() async {
    try {
      // --- NORMAL FETCHING: Only show paid/verified hotels ---
      final snapshot = await FirebaseFirestore.instance
          .collection('hotels')
          .where('planTier', isNotEqualTo: 'free') // ✅ Unified multi-tier check
          .limit(50) // ✅ BILLING FIX: Limit to 50 hotels
          .get();

      final allHotels =
          snapshot.docs.map((doc) => Hotel.fromFirestore(doc)).toList();
      if (mounted) {
        setState(() {
          // Filter out null coordinates (Ghost Listings)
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
          strokeWidth: 2,
          strokeColor: theme.primaryColor.withOpacity(0.8),
          fillColor: theme.primaryColor.withOpacity(0.2),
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
        title: Text(context.tr('map_view') ?? "Map View", 
            style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 20)),
        elevation: 0,
        backgroundColor: theme.scaffoldBackgroundColor,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: theme.primaryColor,
          indicatorWeight: 3,
          labelColor: theme.primaryColor,
          unselectedLabelColor: Colors.grey,
          labelStyle: GoogleFonts.poppins(fontWeight: FontWeight.w700),
          unselectedLabelStyle: GoogleFonts.poppins(fontWeight: FontWeight.w500),
          tabs: [
            Tab(
                icon: const Icon(Icons.home_work_rounded),
                text: context.tr('properties_tab') ?? 'Properties'),
            Tab(
                icon: const Icon(Icons.hotel_rounded),
                text: context.tr('hotels_tab') ?? 'Hotels'),
          ],
        ),
      ),
      body: SlidingUpPanel(
        controller: _panelController,
        minHeight: 100,
        maxHeight: MediaQuery.of(context).size.height * 0.55,
        color: theme.cardColor,
        boxShadow: [
          BoxShadow(
            blurRadius: 20.0,
            color: Colors.black.withOpacity(0.15),
          ),
        ],
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(32.0), // ✅ Modern large radius
          topRight: Radius.circular(32.0),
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
            if (_controller.isCompleted) {
              _controller = Completer<GoogleMapController>();
            }
            _controller.complete(controller);
            _setMapStyle(); // Makes Dark Mode work.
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
        
        // ✅ SUPER MODERN FLOATING MAP CONTROLS (GLASSMORPHISM)
        Positioned(
          top: 16,
          right: 16,
          child: SafeArea(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(30),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                  decoration: BoxDecoration(
                    color: theme.cardColor.withOpacity(0.85),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: Colors.white.withOpacity(0.2), width: 1),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 15,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      IconButton(
                        icon: Icon(Icons.add_rounded,
                            color: theme.textTheme.bodyLarge?.color, size: 28),
                        onPressed: _zoomIn,
                      ),
                      Container(
                        height: 1,
                        width: 24,
                        color: Colors.grey.withOpacity(0.3),
                      ),
                      IconButton(
                        icon: Icon(Icons.remove_rounded,
                            color: theme.textTheme.bodyLarge?.color, size: 28),
                        onPressed: _zoomOut,
                      ),
                      Container(
                        height: 1,
                        width: 24,
                        color: Colors.grey.withOpacity(0.3),
                      ),
                      IconButton(
                        icon: Icon(Icons.layers_rounded,
                            color: theme.primaryColor, size: 24),
                        onPressed: _toggleMapType,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (_isLoading)
          Container(
            color: theme.scaffoldBackgroundColor.withOpacity(0.6),
            child: const Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }

  Widget _buildSlidingPanel(ScrollController sc) {
    final theme = Theme.of(context);
    return Column(
      children: [
        // ✅ Modern pill-shaped drag handle
        Container(
          width: 50,
          height: 5,
          margin: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: Colors.grey.withOpacity(0.3),
            borderRadius: BorderRadius.circular(10),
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
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 15),
          child: Text(
            isPropertiesTab
                ? context.tr('properties_near_you') ?? "Properties Near You"
                : context.tr('hotels_near_you') ?? "Hotels Near You",
            style: GoogleFonts.poppins(
                fontSize: 20, fontWeight: FontWeight.bold, letterSpacing: 0.5),
          ),
        ),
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
      return Center(
          key: const ValueKey('no_properties'),
          child: Text("No properties with locations found.", style: GoogleFonts.poppins(color: Colors.grey)));
    }
    return ListView.separated(
      key: const ValueKey('properties_list'),
      controller: sc,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      itemCount: _propertiesOnMap.length,
      separatorBuilder: (context, index) => const SizedBox(height: 16),
      itemBuilder: (context, index) =>
          _buildPropertyListItem(_propertiesOnMap[index]),
    );
  }

  Widget _buildHotelsListView(ScrollController sc) {
    if (_hotelsOnMap.isEmpty) {
      return Center(
          key: const ValueKey('no_hotels'),
          child: Text("No hotels with locations found.", style: GoogleFonts.poppins(color: Colors.grey)));
    }
    return ListView.separated(
      key: const ValueKey('hotels_list'),
      controller: sc,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      itemCount: _hotelsOnMap.length,
      separatorBuilder: (context, index) => const SizedBox(height: 16),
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
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.zero,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 20, 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Selected Location",
                style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: theme.primaryColor),
              ),
              Container(
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () {
                      setState(() {
                        _selectedItem = null;
                        _circles.clear();
                      });
                      _updateMarkers();
                    }),
              )
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0),
          child: listItem,
        ),
        Padding(
          padding: const EdgeInsets.all(24.0),
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 60),
              elevation: 4,
              shadowColor: theme.primaryColor.withOpacity(0.4),
              backgroundColor: theme.primaryColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20), // ✅ Modern pill radius
              ),
            ),
            onPressed: viewDetailsAction,
            child: Text(context.tr('view_full_details') ?? "View Full Details",
                style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
        )
      ],
    );
  }

  // --- MODERN PROPERTY CARD ---
  Widget _buildPropertyListItem(Property property, {bool isSelected = false}) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return _BouncingCard(
      onTap: () => _handleMarkerTap(property),
      child: Container(
        height: 140, // ✨ Slightly taller for a more premium feel
        padding: const EdgeInsets.all(10), // ✨ Inner padding for the floating card effect
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(28),
          border: isSelected
              ? Border.all(color: theme.primaryColor, width: 2)
              : Border.all(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.04), width: 1.5),
          boxShadow: [
            if (!isDark)
              BoxShadow(
                color: isSelected ? theme.primaryColor.withOpacity(0.15) : Colors.black.withOpacity(0.06),
                blurRadius: 24,
                spreadRadius: -4,
                offset: const Offset(0, 8),
              )
          ],
        ),
        child: Row(
          children: [
            // ✨ SUPER MODERN IMAGE WITH GAP & STROKE
            Container(
              width: 120,
              height: double.infinity,
              padding: const EdgeInsets.all(4), // ✨ The gap between the blue stroke and the image
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected ? theme.primaryColor : Colors.blue, // The requested blue stroke
                  width: 2.0,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15), // Snug inside the gap
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CachedNetworkImage(
                      imageUrl: property.images.isNotEmpty
                          ? property.images.first
                          : 'https://placehold.co/400/grey/white?text=No+Image',
                      fit: BoxFit.cover,
                      memCacheWidth: 400,
                    ),
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Colors.black.withOpacity(0.4), Colors.transparent],
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 14),
            // Content Section
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Top: Type Chip & Status
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: theme.primaryColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            property.type.toUpperCase(),
                            style: GoogleFonts.poppins(
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                color: theme.primaryColor,
                                letterSpacing: 0.5),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: property.isForSale ? Colors.orange.withOpacity(0.15) : Colors.blue.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            property.isForSale ? 'SALE' : 'RENT',
                            style: GoogleFonts.poppins(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: property.isForSale ? Colors.orange : Colors.blue,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    // Middle: Title
                    Text(
                      property.title,
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: theme.textTheme.bodyLarge?.color,
                        letterSpacing: -0.2,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    // Bottom: Price
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        property.displayPrice.replaceAll('/ night', '').replaceAll('/ mo', ''),
                        style: GoogleFonts.poppins(
                          color: theme.primaryColor,
                          fontWeight: FontWeight.w900,
                          fontSize: 18,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- MODERN HOTEL CARD ---
  Widget _buildHotelListItem(Hotel hotel, {bool isSelected = false}) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return _BouncingCard(
      onTap: () => _handleMarkerTap(hotel),
      child: Container(
        height: 140, // ✨ Matches property card height
        padding: const EdgeInsets.all(10), // ✨ Inner padding for the floating card effect
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(28),
          border: isSelected
              ? Border.all(color: theme.primaryColor, width: 2)
              : Border.all(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.04), width: 1.5),
          boxShadow: [
            if (!isDark)
              BoxShadow(
                color: isSelected ? theme.primaryColor.withOpacity(0.15) : Colors.black.withOpacity(0.06),
                blurRadius: 24,
                spreadRadius: -4,
                offset: const Offset(0, 8),
              )
          ],
        ),
        child: Row(
          children: [
            // ✨ SUPER MODERN IMAGE WITH GAP & STROKE
            Container(
              width: 120,
              height: double.infinity,
              padding: const EdgeInsets.all(4), // ✨ The gap between the blue stroke and the image
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected ? theme.primaryColor : Colors.blue, // The requested blue stroke
                  width: 2.0,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15), // Snug inside the gap
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CachedNetworkImage(
                      imageUrl: hotel.images.isNotEmpty
                          ? hotel.images.first
                          : 'https://placehold.co/400/grey/white?text=No+Image',
                      fit: BoxFit.cover,
                      memCacheWidth: 400,
                    ),
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Colors.black.withOpacity(0.6), Colors.transparent],
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                          ),
                        ),
                      ),
                    ),
                    // ✅ Glassmorphism Rating Badge inside image
                    Positioned(
                      bottom: 6,
                      left: 6,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.25),
                              border: Border.all(color: Colors.white.withOpacity(0.4)),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.star_rounded, color: Colors.amber, size: 12),
                                const SizedBox(width: 4),
                                Text(
                                  hotel.rating.toStringAsFixed(1),
                                  style: GoogleFonts.poppins(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 10),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    )
                  ],
                ),
              ),
            ),
            const SizedBox(width: 14),
            // Content Section
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          hotel.name,
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: theme.textTheme.bodyLarge?.color,
                            letterSpacing: -0.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(Icons.location_on_rounded, color: Colors.grey[500], size: 13),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                '${hotel.area}, ${hotel.city}',
                                style: GoogleFonts.poppins(
                                    color: Colors.grey[500],
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Starts from",
                                style: GoogleFonts.poppins(
                                    fontSize: 10, color: Colors.grey[500], fontWeight: FontWeight.w500),
                              ),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  hotel.displayPrice.replaceAll('/ night', ''),
                                  style: GoogleFonts.poppins(
                                    color: theme.primaryColor,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 18,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                              color: isDark ? Colors.white10 : Colors.grey.shade50,
                              shape: BoxShape.circle,
                              border: Border.all(color: isDark ? Colors.white24 : Colors.grey.shade200)
                          ),
                          child: Icon(Icons.arrow_forward_rounded,
                              size: 16, color: isDark ? Colors.grey[400] : Colors.grey[600]),
                        )
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --- HELPER: CLICK ANIMATION WRAPPER ---
class _BouncingCard extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  const _BouncingCard({required this.child, required this.onTap});

  @override
  State<_BouncingCard> createState() => _BouncingCardState();
}

class _BouncingCardState extends State<_BouncingCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 100));
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.96)
        .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _controller.forward(),
      onTapUp: (_) {
        _controller.reverse();
        widget.onTap();
      },
      onTapCancel: () => _controller.reverse(),
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: widget.child,
      ),
    );
  }
}