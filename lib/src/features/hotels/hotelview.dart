// lib/src/features/hotels/screens/hotel_detail_screen.dart
// FINAL, CORRECTED VERSION: 100% of the user's original UI, with all helper widgets restored and functional AI upgrades injected.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:guriup/src/features/hotels/models/hotel_model.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:guriup/src/features/propert/provider/fav_pov.dart';
import 'package:provider/provider.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:guriup/src/features/hotels/models/booking_models.dart'; // Using central models file

// --- Main Screen Widget ---

class HotelDetailScreen extends StatefulWidget {
  final Hotel hotel;
  const HotelDetailScreen({super.key, required this.hotel});

  @override
  State<HotelDetailScreen> createState() => _HotelDetailScreenState();
}

class _HotelDetailScreenState extends State<HotelDetailScreen> {
  final _pageController = PageController();
  int _selectedTabIndex = 0;
  String? _darkMapStyle;

  @override
  void initState() {
    super.initState();
    _loadMapStyle();
  }

  Future<void> _loadMapStyle() async {
    try {
      _darkMapStyle = await rootBundle.loadString('assets/map_style_dark.json');
    } catch (e) {
      print("Could not load dark map style, using default.");
      _darkMapStyle = null;
    }
  }

  // --- AI FEATURE INJECTION: Share, Gallery, and Map functionality ---
  void _shareHotel() {
    final hotelUrl = "https://yourwebsite.com/hotel/${widget.hotel.id}";
    Share.share(
      'Check out this amazing hotel: ${widget.hotel.name}\n\nView it here: $hotelUrl',
      subject: 'Hotel Recommendation: ${widget.hotel.name}',
    );
  }

  void _openFullScreenMap() {
    if (widget.hotel.coordinates == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location data is not available.')),
      );
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(
      builder: (context) => FullScreenMapScreen(
        coordinates: widget.hotel.coordinates!,
        title: widget.hotel.name,
      ),
    ));
  }

  void _openFullScreenGallery(final int initialIndex) {
    if (widget.hotel.images.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => FullScreenImageViewer(
          imageUrls: widget.hotel.images,
          initialIndex: initialIndex,
          heroTagPrefix: 'hotel_gallery',
        ),
      ),
    );
  }
  // --- END AI INJECTION ---

  // --- AI FEATURE INJECTION: Upgraded Booking Flow ---
  void _bookNow({Room? room}) {
    // Can be called with or without a specific room
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.9,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (BuildContext context, ScrollController scrollController) {
          return Container(
            decoration: BoxDecoration(
              color: Theme.of(context).canvasColor,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(25.0)),
            ),
            // The new, advanced booking form sheet
            child: _BookingFormSheet(
              hotel: widget.hotel,
              room: room, // Pass the specific room if available
              scrollController: scrollController,
              scaffoldContext: context,
            ),
          );
        },
      ),
    );
  }
  // --- END AI INJECTION ---

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // --- 100% ORIGINAL UI STRUCTURE ---
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Stack(
        children: [
          CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              _buildSliverAppBar(theme),
              SliverToBoxAdapter(
                child: _buildContentContainer(theme),
              ),
              if (_selectedTabIndex == 0)
                SliverToBoxAdapter(child: _buildRelatedHotels(theme)),
              const SliverToBoxAdapter(child: SizedBox(height: 120)),
            ],
          ),
          _buildBottomBar(theme),
        ],
      ),
    );
  }

  // --- ORIGINAL UI WIDGET (with injected features) ---
  Widget _buildSliverAppBar(ThemeData theme) {
    return SliverAppBar(
      expandedHeight: 320.0,
      pinned: true,
      stretch: true,
      backgroundColor: Colors.black,
      elevation: 0,
      leading: Padding(
        padding: const EdgeInsets.only(left: 12, top: 8, bottom: 8),
        child: _buildAppBarCircleButton(
            theme, Icons.arrow_back, () => Navigator.of(context).pop()),
      ),
      flexibleSpace: FlexibleSpaceBar(
        stretchModes: const [StretchMode.zoomBackground],
        background: Stack(
          fit: StackFit.expand,
          children: [
            Hero(
              tag: 'hotel_image_${widget.hotel.id}',
              child: PageView.builder(
                controller: _pageController,
                itemCount: widget.hotel.images.isNotEmpty
                    ? widget.hotel.images.length
                    : 1,
                itemBuilder: (context, index) {
                  final imageUrl = widget.hotel.images.isNotEmpty
                      ? widget.hotel.images[index]
                      : 'https://placehold.co/600x400/grey/white?text=No+Image';
                  return GestureDetector(
                    onTap: () => _openFullScreenGallery(index),
                    child: CachedNetworkImage(
                      imageUrl: imageUrl,
                      fit: BoxFit.cover,
                      color: Colors.black.withOpacity(0.3),
                      colorBlendMode: BlendMode.darken,
                    ),
                  );
                },
              ),
            ),
            if (widget.hotel.images.length > 1)
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16.0),
                  child: SmoothPageIndicator(
                    controller: _pageController,
                    count: widget.hotel.images.length,
                    effect: WormEffect(
                      dotColor: Colors.white54,
                      activeDotColor: theme.primaryColor,
                      dotHeight: 8,
                      dotWidth: 8,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        _buildAppBarCircleButton(theme, Icons.map_outlined, _openFullScreenMap),
        const SizedBox(width: 8),
        _buildAppBarCircleButton(theme, Icons.share_outlined, _shareHotel),
        const SizedBox(width: 8),
        // --- AI FEATURE INJECTION: Functional Favorite Button ---
        Consumer<FavoriteProvider>(builder: (context, favProvider, child) {
          final isFav = favProvider.isHotelFavorited(widget.hotel.id);
          return _buildAppBarCircleButton(
            theme,
            isFav ? Icons.favorite : Icons.favorite_border,
            () => favProvider.toggleHotelFavorite(widget.hotel.id),
            color: isFav ? Colors.red : Colors.white,
          );
        }),
        const SizedBox(width: 12),
      ],
    );
  }

  Widget _buildAppBarCircleButton(
      ThemeData theme, IconData icon, VoidCallback onPressed,
      {Color color = Colors.white}) {
    return GestureDetector(
      onTap: onPressed,
      child: CircleAvatar(
        backgroundColor: Colors.black.withOpacity(0.5),
        child: Icon(icon, color: color, size: 22),
      ),
    );
  }

  Widget _buildContentContainer(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24.0),
      margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(24.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.hotel.name, style: theme.textTheme.headlineLarge),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.location_on_outlined,
                        color: theme.textTheme.bodyMedium?.color, size: 16),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text("${widget.hotel.area}, ${widget.hotel.city}",
                          style: theme.textTheme.bodyMedium),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildTabButton(theme, "About", 0),
              _buildTabButton(theme, "Rooms", 1),
              _buildTabButton(theme, "Reviews", 2),
            ],
          ),
          const SizedBox(height: 16),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: _buildTabContent(theme),
          ),
        ],
      ),
    );
  }

  Widget _buildTabButton(ThemeData theme, String text, int index) {
    bool isSelected = _selectedTabIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedTabIndex = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? theme.primaryColor : Colors.transparent,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
              color: isSelected ? theme.primaryColor : theme.dividerColor,
              width: 1.5),
        ),
        child: Text(
          text,
          style: TextStyle(
              color: isSelected
                  ? theme.colorScheme.onPrimary
                  : theme.textTheme.bodyLarge?.color,
              fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _buildTabContent(ThemeData theme) {
    switch (_selectedTabIndex) {
      case 0:
        return _buildAboutTab(theme);
      case 1:
        return _buildRoomsTab(theme);
      case 2:
        return _buildReviewsTab(theme);
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildAboutTab(ThemeData theme) {
    return Padding(
      key: const ValueKey('about_tab'),
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.star, color: Colors.amber, size: 24),
            const SizedBox(width: 8),
            Text("${widget.hotel.rating.toStringAsFixed(1)} Rating",
                style: theme.textTheme.titleLarge),
          ]),
          const SizedBox(height: 24),
          _buildPhotoGallery(theme),
          const SizedBox(height: 24),
          Text("Amenities", style: theme.textTheme.headlineSmall),
          const SizedBox(height: 16),
          _buildAmenitiesGrid(theme),
          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 24),
          Text("Description", style: theme.textTheme.headlineSmall),
          const SizedBox(height: 16),
          Text(widget.hotel.description,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(fontSize: 16, height: 1.6)),
          if (widget.hotel.coordinates != null) ...[
            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 24),
            Text("Location", style: theme.textTheme.headlineSmall),
            const SizedBox(height: 16),
            _buildLocationMap(theme),
          ]
        ],
      ),
    );
  }

  Widget _buildRoomsTab(ThemeData theme) {
    return Padding(
      key: const ValueKey('rooms_tab'),
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Available Rooms",
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('hotels')
                .doc(widget.hotel.id)
                .collection('rooms')
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32.0),
                    child: Text("No rooms listed for this hotel yet."),
                  ),
                );
              }
              final rooms = snapshot.data!.docs
                  .map((doc) => Room.fromFirestore(doc))
                  .toList();
              return ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: rooms.length,
                itemBuilder: (context, index) => _RoomCard(
                  hotel: widget.hotel,
                  room: rooms[index],
                  scaffoldContext: context,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildReviewsTab(ThemeData theme) {
    return Padding(
      key: const ValueKey('reviews_tab'),
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Leave a Review", style: theme.textTheme.headlineSmall),
          const SizedBox(height: 16),
          _ReviewForm(hotelId: widget.hotel.id),
          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 16),
          Text("What others say", style: theme.textTheme.headlineSmall),
          const SizedBox(height: 16),
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('hotels')
                .doc(widget.hotel.id)
                .collection('reviews')
                .orderBy('createdAt', descending: true)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return const Center(child: Text("Error loading reviews."));
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32.0),
                    child: Text("Be the first to review!"),
                  ),
                );
              }
              final reviews = snapshot.data!.docs
                  .map((doc) => Review.fromFirestore(doc))
                  .toList();
              return ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: reviews.length,
                itemBuilder: (context, index) =>
                    _ReviewCard(review: reviews[index]),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoGallery(ThemeData theme) {
    if (widget.hotel.images.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Gallery", style: theme.textTheme.headlineSmall),
        const SizedBox(height: 16),
        SizedBox(
          height: 120,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: widget.hotel.images.length > 4
                ? 4
                : widget.hotel.images.length, // Show max 4
            itemBuilder: (context, index) {
              bool isLast = index == 3;
              int remaining = widget.hotel.images.length - 4;
              return GestureDetector(
                onTap: () => _openFullScreenGallery(index),
                child: Padding(
                  padding: const EdgeInsets.only(right: 12.0),
                  child: Hero(
                    tag: 'hotel_gallery_$index',
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CachedNetworkImage(
                            imageUrl: widget.hotel.images[index],
                            width: 180,
                            fit: BoxFit.cover,
                          ),
                          if (isLast && remaining > 0)
                            Container(
                              width: 180,
                              decoration: BoxDecoration(
                                  color: Colors.black.withOpacity(0.5)),
                              child: Center(
                                  child: Text("+$remaining More",
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold))),
                            )
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildAmenitiesGrid(ThemeData theme) {
    final amenities = widget.hotel.featuresForUI;
    if (amenities.isEmpty) return const Text("No amenities listed.");
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: amenities.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        childAspectRatio: 2.8,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemBuilder: (context, index) {
        final feature = amenities[index];
        return Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(12)),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(feature['icon'], color: theme.primaryColor, size: 20),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(feature['label'],
                      style: theme.textTheme.bodyMedium,
                      overflow: TextOverflow.ellipsis)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLocationMap(ThemeData theme) {
    return SizedBox(
      height: 200,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: GestureDetector(
          onTap: _openFullScreenMap,
          child: AbsorbPointer(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(
                target: widget.hotel.coordinates!,
                zoom: 15,
              ),
              markers: {
                Marker(
                    markerId: MarkerId(widget.hotel.id),
                    position: widget.hotel.coordinates!)
              },
              zoomControlsEnabled: false,
              mapToolbarEnabled: false,
              onMapCreated: (controller) {
                if (Theme.of(context).brightness == Brightness.dark &&
                    _darkMapStyle != null) {
                  controller.setMapStyle(_darkMapStyle!);
                }
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRelatedHotels(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
          child: Text("Similar Hotels Nearby",
              style: theme.textTheme.headlineLarge?.copyWith(fontSize: 22)),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 240,
          child: FutureBuilder<QuerySnapshot>(
            future: FirebaseFirestore.instance
                .collection('hotels')
                .where('location.city', isEqualTo: widget.hotel.city)
                .where(FieldPath.documentId, isNotEqualTo: widget.hotel.id)
                .limit(5)
                .get(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return const Center(child: Text('No related hotels found.'));
              }
              final relatedHotels = snapshot.data!.docs
                  .map((doc) => Hotel.fromFirestore(doc))
                  .toList();
              return ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(left: 16),
                itemCount: relatedHotels.length,
                itemBuilder: (context, index) =>
                    _buildRelatedHotelCard(theme, relatedHotels[index]),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildRelatedHotelCard(ThemeData theme, Hotel hotel) {
    return GestureDetector(
      onTap: () {
        Navigator.of(context).pushReplacement(MaterialPageRoute(
          // Use pushReplacement to avoid deep navigation stacks
          builder: (context) => HotelDetailScreen(hotel: hotel),
        ));
      },
      child: Container(
        width: 200,
        margin: const EdgeInsets.only(right: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Hero(
              tag: 'hotel_image_${hotel.id}',
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: CachedNetworkImage(
                  imageUrl: hotel.images.isNotEmpty
                      ? hotel.images.first
                      : 'https://placehold.co/600x400/grey/white?text=No+Image',
                  height: 120,
                  width: 200,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(hotel.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(hotel.city, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 8),
                  Text(hotel.displayPrice,
                      style: theme.textTheme.titleMedium?.copyWith(
                          color: theme.primaryColor,
                          fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar(ThemeData theme) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        height: 100,
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(30), topRight: Radius.circular(30)),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, -5))
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text("Price starts from", style: theme.textTheme.bodyMedium),
                  Text(widget.hotel.displayPrice,
                      style: theme.textTheme.headlineMedium
                          ?.copyWith(color: theme.primaryColor)),
                ],
              ),
            ),
            ElevatedButton(
              onPressed: () =>
                  _bookNow(), // AI INJECTION: Calls upgraded booking flow
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.primaryColor,
                foregroundColor: theme.colorScheme.onPrimary,
                padding:
                    const EdgeInsets.symmetric(horizontal: 30, vertical: 16),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
              child: const Row(
                children: [
                  Text("Book Now"),
                  SizedBox(width: 8),
                  Icon(Icons.arrow_forward, size: 18)
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --- ALL HELPER WIDGETS ARE NOW RESTORED AND DEFINED BELOW ---
// FIX: Restored all missing helper widgets from the original file to fix compilation errors.

class _RoomCard extends StatelessWidget {
  final Hotel hotel;
  final Room room;
  final BuildContext scaffoldContext;
  const _RoomCard(
      {required this.hotel, required this.room, required this.scaffoldContext});

  void _showRoomDetails(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.8,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (BuildContext context, ScrollController scrollController) {
          return Container(
            decoration: BoxDecoration(
              color: Theme.of(context).canvasColor,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(25.0)),
            ),
            child: _RoomDetailSheet(
              hotel: hotel,
              room: room,
              scrollController: scrollController,
              scaffoldContext: scaffoldContext,
            ),
          );
        },
      ),
    );
  }

  void _showBookingForm(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.9,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (BuildContext context, ScrollController scrollController) {
          return Container(
            decoration: BoxDecoration(
              color: Theme.of(context).canvasColor,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(25.0)),
            ),
            child: _BookingFormSheet(
              hotel: hotel,
              room: room,
              scrollController: scrollController,
              scaffoldContext: scaffoldContext,
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool hasDiscount = room.hasDiscount;

    return GestureDetector(
      onTap: () => _showRoomDetails(context),
      child: Card(
        elevation: 4,
        margin: const EdgeInsets.only(bottom: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (room.images.isNotEmpty)
              SizedBox(
                height: 200,
                child: PageView.builder(
                  itemCount: room.images.length,
                  itemBuilder: (context, index) {
                    return CachedNetworkImage(
                      imageUrl: room.images[index],
                      fit: BoxFit.cover,
                      width: double.infinity,
                      placeholder: (context, url) =>
                          const Center(child: CircularProgressIndicator()),
                      errorWidget: (context, url, error) => const Center(
                          child: Icon(Icons.broken_image, color: Colors.grey)),
                    );
                  },
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(room.roomTypeName,
                      style: theme.textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text('Max Occupancy: ${room.maxOccupancy}',
                      style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 8),
                  if (room.featuresForUI.isNotEmpty)
                    Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      children: room.featuresForUI.map((feature) {
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(feature['icon'],
                                size: 18, color: theme.primaryColor),
                            const SizedBox(width: 4),
                            Text(feature['label'],
                                style: theme.textTheme.bodySmall),
                          ],
                        );
                      }).toList(),
                    ),
                  const Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (hasDiscount)
                            Text('\$${room.pricePerNight.toStringAsFixed(0)}',
                                style: TextStyle(
                                    fontSize: 16,
                                    color: Colors.grey.shade600,
                                    decoration: TextDecoration.lineThrough)),
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                    text:
                                        '\$${room.activePrice.toStringAsFixed(0)}',
                                    style: theme.textTheme.headlineSmall
                                        ?.copyWith(
                                            fontWeight: FontWeight.bold)),
                                const TextSpan(
                                    text: ' / night',
                                    style: TextStyle(
                                        fontSize: 14, color: Colors.grey)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      ElevatedButton(
                        onPressed: () => _showBookingForm(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: theme.primaryColor,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 24, vertical: 12),
                        ),
                        child: const Text('Book Now'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoomDetailSheet extends StatelessWidget {
  final Hotel hotel;
  final Room room;
  final ScrollController scrollController;
  final BuildContext scaffoldContext;
  const _RoomDetailSheet(
      {required this.hotel,
      required this.room,
      required this.scrollController,
      required this.scaffoldContext});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Container(
          width: 40,
          height: 5,
          margin: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: theme.textTheme.bodyLarge?.color?.withOpacity(0.2),
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        Expanded(
          child: ListView(
            controller: scrollController,
            padding: EdgeInsets.zero,
            children: [
              if (room.images.isNotEmpty)
                SizedBox(
                  height: 250,
                  child: Stack(
                    children: [
                      PhotoViewGallery.builder(
                        itemCount: room.images.length,
                        builder: (context, index) {
                          return PhotoViewGalleryPageOptions(
                            imageProvider:
                                CachedNetworkImageProvider(room.images[index]),
                            minScale: PhotoViewComputedScale.contained,
                            maxScale: PhotoViewComputedScale.covered * 2,
                          );
                        },
                        scrollPhysics: const BouncingScrollPhysics(),
                        backgroundDecoration:
                            const BoxDecoration(color: Colors.black),
                      ),
                      Align(
                        alignment: Alignment.topRight,
                        child: Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: CircleAvatar(
                            backgroundColor: Colors.black.withOpacity(0.5),
                            child: IconButton(
                              icon:
                                  const Icon(Icons.close, color: Colors.white),
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(room.roomTypeName,
                        style: theme.textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),
                    Text(
                        'Occupancy: ${room.maxOccupancy} • Size: ${room.roomSize}',
                        style: theme.textTheme.bodyLarge?.copyWith(
                            color: theme.textTheme.bodyMedium?.color)),
                    const Divider(height: 32),
                    Text('Amenities',
                        style: theme.textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),
                    if (room.featuresForUI.isEmpty)
                      const Text("No specific amenities listed for this room."),
                    for (var feature in room.featuresForUI)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8.0),
                        child: Row(
                          children: [
                            Icon(feature['icon'],
                                color: theme.primaryColor, size: 20),
                            const SizedBox(width: 12),
                            Text(feature['label'],
                                style: theme.textTheme.bodyLarge),
                          ],
                        ),
                      ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (context) => DraggableScrollableSheet(
                              initialChildSize: 0.9,
                              minChildSize: 0.5,
                              maxChildSize: 0.95,
                              expand: false,
                              builder: (BuildContext context,
                                  ScrollController scrollController) {
                                return Container(
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).canvasColor,
                                    borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(25.0)),
                                  ),
                                  child: _BookingFormSheet(
                                    hotel: hotel,
                                    room: room,
                                    scrollController: scrollController,
                                    scaffoldContext: scaffoldContext,
                                  ),
                                );
                              },
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: theme.primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                        ),
                        child: const Text('Book This Room',
                            style: TextStyle(fontSize: 18)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BookingFormSheet extends StatefulWidget {
  final Hotel hotel;
  final Room? room;
  final ScrollController scrollController;
  final BuildContext scaffoldContext;

  const _BookingFormSheet({
    required this.hotel,
    this.room,
    required this.scrollController,
    required this.scaffoldContext,
  });

  @override
  State<_BookingFormSheet> createState() => _BookingFormSheetState();
}

class _BookingFormSheetState extends State<_BookingFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();

  int _adults = 1;
  int _children = 0;
  int _roomsCount = 1;
  DateTimeRange? _selectedDateRange;

  Room? _selectedRoom;
  List<Room> _availableRooms = [];
  bool _isLoadingRooms = false;
  bool _isBooking = false;

  @override
  void initState() {
    super.initState();
    if (widget.room != null) {
      _selectedRoom = widget.room;
      _adults = 1;
    } else {
      _fetchAvailableRooms();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _fetchAvailableRooms() async {
    setState(() => _isLoadingRooms = true);
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('hotels')
          .doc(widget.hotel.id)
          .collection('rooms')
          .get();
      final rooms =
          snapshot.docs.map((doc) => Room.fromFirestore(doc)).toList();
      setState(() {
        _availableRooms = rooms;
        _isLoadingRooms = false;
        if (_selectedRoom == null && _availableRooms.isNotEmpty) {
          _selectedRoom = _availableRooms.first;
          _adults = 1;
        }
      });
    } catch (e) {
      setState(() => _isLoadingRooms = false);
      if (mounted) {
        ScaffoldMessenger.of(widget.scaffoldContext).showSnackBar(
          SnackBar(content: Text('Failed to load rooms: $e')),
        );
      }
    }
  }

  void _pickDateRange() async {
    final now = DateTime.now();
    final newDateRange = await showDateRangePicker(
      context: context,
      firstDate: now,
      lastDate: DateTime(now.year + 2),
    );
    if (newDateRange == null) return;
    setState(() => _selectedDateRange = newDateRange);
  }

  Future<void> _submitBooking() async {
    if (!_formKey.currentState!.validate()) {
      widget.scrollController.animateTo(0,
          duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      ScaffoldMessenger.of(widget.scaffoldContext).showSnackBar(
        const SnackBar(
            content: Text('Please fill all required fields correctly.')),
      );
      return;
    }

    if (_selectedRoom == null) {
      ScaffoldMessenger.of(widget.scaffoldContext).showSnackBar(
          const SnackBar(content: Text('Please select a room type.')));
      return;
    }
    if (_selectedDateRange == null) {
      ScaffoldMessenger.of(widget.scaffoldContext).showSnackBar(const SnackBar(
          content: Text('Please select your check-in and check-out dates.')));
      return;
    }

    final checkIn = _selectedDateRange!.start;
    final checkOut = _selectedDateRange!.end;
    final numberOfNights = checkOut.difference(checkIn).inDays;

    if (numberOfNights <= 0) {
      ScaffoldMessenger.of(widget.scaffoldContext).showSnackBar(const SnackBar(
          content: Text('Check-out date must be after the check-in date.')));
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(widget.scaffoldContext).showSnackBar(const SnackBar(
          content: Text('You must be logged in to book a room.')));
      return;
    }

    setState(() => _isBooking = true);

    final totalAmount =
        _selectedRoom!.activePrice * numberOfNights * _roomsCount;

    final bookingRef = FirebaseFirestore.instance.collection('bookings').doc();
    final newBooking = Booking(
      id: bookingRef.id,
      hotelId: widget.hotel.id,
      hotelName: widget.hotel.name,
      roomId: _selectedRoom!.id,
      roomName: _selectedRoom!.roomTypeName,
      userName: _nameController.text.trim(),
      userPhone: _phoneController.text.trim(),
      checkInDate: checkIn,
      checkOutDate: checkOut,
      adults: _adults,
      children: _children,
      roomsBooked: _roomsCount,
      totalAmount: totalAmount,
      paymentStatus: 'pending',
      createdAt: DateTime.now(),
      userId: user.uid,
    );

    try {
      // FIX: Use the toFirestore() method from the Booking model
      await bookingRef.set(newBooking.toFirestore());

      if (mounted) Navigator.of(context).pop();

      final String whatsappMessage =
          "Salaam, waxaan booking gareystay hotelka ${widget.hotel.name},\n"
          "Room: ${newBooking.roomName},\n"
          "Date: ${DateFormat.yMd().format(newBooking.checkInDate)} - ${DateFormat.yMd().format(newBooking.checkOutDate)},\n"
          "Magaca: ${newBooking.userName},\n"
          "Phone: ${newBooking.userPhone},\n"
          "Adults: ${newBooking.adults},\n"
          "Children: ${newBooking.children},\n"
          "Rooms: ${newBooking.roomsBooked},\n"
          "Payment: unpaid";

      final String encodedMessage = Uri.encodeComponent(whatsappMessage);
      const String whatsappNumber = "+252633227084";
      final Uri whatsappUri =
          Uri.parse("https://wa.me/$whatsappNumber?text=$encodedMessage");

      if (await canLaunchUrl(whatsappUri)) {
        await launchUrl(whatsappUri, mode: LaunchMode.externalApplication);
      } else {
        ScaffoldMessenger.of(widget.scaffoldContext).showSnackBar(
          const SnackBar(
              content: Text(
                  'Could not open WhatsApp. Please ensure WhatsApp is installed.')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(widget.scaffoldContext).showSnackBar(
        SnackBar(content: Text('Failed to confirm booking: $e')),
      );
    } finally {
      if (mounted) setState(() => _isBooking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        children: [
          Container(
            width: 40,
            height: 5,
            margin: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: theme.textTheme.bodyLarge?.color?.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          Expanded(
            child: ListView(
              controller: widget.scrollController,
              padding: const EdgeInsets.all(24),
              children: [
                Text('Complete Your Booking',
                    style: theme.textTheme.headlineMedium
                        ?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 24),
                Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextFormField(
                        controller: _nameController,
                        decoration: InputDecoration(
                          labelText: 'Full Name',
                          prefixIcon: Icon(Icons.person_outline,
                              color: theme.primaryColor),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        validator: (v) =>
                            v!.isEmpty ? 'Please enter your name' : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _phoneController,
                        decoration: InputDecoration(
                          labelText: 'Phone Number',
                          prefixIcon: Icon(Icons.phone_outlined,
                              color: theme.primaryColor),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        keyboardType: TextInputType.phone,
                        validator: (v) => v!.isEmpty
                            ? 'Please enter your phone number'
                            : null,
                      ),
                      const Divider(height: 32),
                      if (widget.room == null) ...[
                        Text('Select Room Type',
                            style: theme.textTheme.titleLarge),
                        const SizedBox(height: 12),
                        if (_isLoadingRooms)
                          const Center(child: CircularProgressIndicator())
                        else
                          DropdownButtonFormField<Room>(
                            value: _selectedRoom,
                            hint: const Text('Choose a room type'),
                            isExpanded: true,
                            decoration: InputDecoration(
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            items: _availableRooms.map((room) {
                              return DropdownMenuItem(
                                value: room,
                                child: Text(
                                    '${room.roomTypeName} (\$${room.activePrice.toStringAsFixed(0)})'),
                              );
                            }).toList(),
                            onChanged: (room) =>
                                setState(() => _selectedRoom = room),
                            validator: (v) =>
                                v == null ? 'Please select a room type' : null,
                          ),
                        const Divider(height: 32),
                      ],
                      Text('Booking Dates', style: theme.textTheme.titleLarge),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _pickDateRange,
                        icon: Icon(Icons.calendar_today,
                            color: theme.primaryColor),
                        label: Text(
                            _selectedDateRange == null
                                ? 'Select Check-in & Check-out Dates'
                                : '${DateFormat.yMd().format(_selectedDateRange!.start)} - ${DateFormat.yMd().format(_selectedDateRange!.end)}',
                            style: TextStyle(
                                color: theme.primaryColor,
                                fontWeight: FontWeight.bold)),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color: theme.primaryColor,
                            width: 1.5,
                          ),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 15),
                        ),
                      ),
                      const Divider(height: 32),
                      Text('Guests & Rooms', style: theme.textTheme.titleLarge),
                      const SizedBox(height: 12),
                      _buildCounterRow(
                          label: 'Adults',
                          value: _adults,
                          onChanged: (val) => setState(() => _adults = val),
                          maxValue: _selectedRoom?.adults),
                      _buildCounterRow(
                          label: 'Children',
                          value: _children,
                          onChanged: (val) => setState(() => _children = val),
                          maxValue: _selectedRoom?.children),
                      _buildCounterRow(
                          label: 'Rooms',
                          value: _roomsCount,
                          onChanged: (val) => setState(() => _roomsCount = val),
                          maxValue: _selectedRoom?.numberOfRooms),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isBooking ? null : _submitBooking,
                    style: ElevatedButton.styleFrom(
                        backgroundColor: theme.primaryColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        textStyle: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    child: _isBooking
                        ? const SizedBox(
                            height: 24,
                            width: 24,
                            child: CircularProgressIndicator(
                                strokeWidth: 3, color: Colors.white))
                        : const Text('Confirm Booking'),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCounterRow({
    required String label,
    required int value,
    required ValueChanged<int> onChanged,
    int? maxValue,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.remove_circle_outline),
                onPressed: value > 1
                    ? () => onChanged(value - 1)
                    : (label == 'Children' && value > 0
                        ? () => onChanged(value - 1)
                        : null),
              ),
              Text('$value',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
              IconButton(
                icon: const Icon(Icons.add_circle_outline),
                onPressed: (maxValue == null || value < maxValue)
                    ? () => onChanged(value + 1)
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReviewForm extends StatefulWidget {
  final String hotelId;
  const _ReviewForm({required this.hotelId});

  @override
  State<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends State<_ReviewForm> {
  final _commentController = TextEditingController();
  double _rating = 0;
  bool _isLoading = false;

  Future<void> _postReview() async {
    if (_rating == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select a star rating.')));
      return;
    }
    if (_commentController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please write a comment.')));
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('You must be logged in to post a review.')));
      return;
    }

    setState(() => _isLoading = true);

    try {
      await FirebaseFirestore.instance
          .collection('hotels')
          .doc(widget.hotelId)
          .collection('reviews')
          .add({
        'comment': _commentController.text.trim(),
        'rating': _rating,
        'userName': user.displayName ?? 'Anonymous User',
        'userId': user.uid,
        'createdAt': FieldValue
            .serverTimestamp(), // Use server timestamp for consistency
      });
      _commentController.clear();
      setState(() => _rating = 0);
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Review posted successfully!')));
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Failed to post review: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: const EdgeInsets.only(bottom: 24),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Your Rating',
                style: theme.textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (index) {
                return IconButton(
                  icon: Icon(
                    index < _rating ? Icons.star : Icons.star_border,
                    color: Colors.amber,
                    size: 32,
                  ),
                  onPressed: () => setState(() => _rating = index + 1.0),
                );
              }),
            ),
            const SizedBox(height: 20),
            Text('Your Comment',
                style: theme.textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            TextField(
              controller: _commentController,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: 'Share your detailed experience...',
                border: OutlineInputBorder(
                  borderRadius: const BorderRadius.all(Radius.circular(12)),
                  borderSide: BorderSide(color: theme.dividerColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: const BorderRadius.all(Radius.circular(12)),
                  borderSide: BorderSide(color: theme.primaryColor, width: 2),
                ),
                filled: true,
                fillColor: theme.inputDecorationTheme.fillColor ??
                    theme.scaffoldBackgroundColor,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _postReview,
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  textStyle: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold),
                ),
                child: _isLoading
                    ? const SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(
                            strokeWidth: 3, color: Colors.white))
                    : const Text('Submit Review'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  final Review review;
  const _ReviewCard({required this.review});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    review.userName,
                    style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold, color: theme.primaryColor),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  DateFormat('MMM d, yyyy').format(review.createdAt),
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: Colors.grey.shade600),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: List.generate(
                5,
                (index) => Icon(
                  index < review.rating ? Icons.star : Icons.star_border,
                  color: Colors.amber,
                  size: 20,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              review.comment,
              style: theme.textTheme.bodyLarge
                  ?.copyWith(fontSize: 15, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}

class FullScreenMapScreen extends StatelessWidget {
  final LatLng coordinates;
  final String title;
  const FullScreenMapScreen(
      {super.key, required this.coordinates, required this.title});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: GoogleMap(
        mapType: MapType.hybrid,
        initialCameraPosition: CameraPosition(target: coordinates, zoom: 16),
        markers: {Marker(markerId: MarkerId(title), position: coordinates)},
        compassEnabled: true,
        zoomControlsEnabled: false,
      ),
    );
  }
}

class FullScreenImageViewer extends StatelessWidget {
  final List<String> imageUrls;
  final int initialIndex;
  final String heroTagPrefix;
  const FullScreenImageViewer({
    super.key,
    required this.imageUrls,
    this.initialIndex = 0,
    required this.heroTagPrefix,
  });
  @override
  Widget build(BuildContext context) {
    final pageController = PageController(initialPage: initialIndex);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: PhotoViewGallery.builder(
        itemCount: imageUrls.length,
        pageController: pageController,
        builder: (context, index) {
          return PhotoViewGalleryPageOptions(
            imageProvider: CachedNetworkImageProvider(imageUrls[index]),
            minScale: PhotoViewComputedScale.contained,
            maxScale: PhotoViewComputedScale.covered * 2.5,
            heroAttributes:
                PhotoViewHeroAttributes(tag: "${heroTagPrefix}_$index"),
          );
        },
        scrollPhysics: const BouncingScrollPhysics(),
        backgroundDecoration: const BoxDecoration(color: Colors.black),
      ),
    );
  }
}
