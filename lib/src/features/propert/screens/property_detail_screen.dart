import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:guriup/src/features/chat/chat_screen.dart';
import 'package:guriup/src/features/propert/models/property_model.dart';
import 'package:guriup/src/features/propert/provider/fav_pov.dart';
import 'package:intl/intl.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import 'package:url_launcher/url_launcher.dart';

class PropertyDetailScreen extends StatefulWidget {
  final Property property;
  final String heroTagPrefix;

  const PropertyDetailScreen({
    super.key,
    required this.property,
    this.heroTagPrefix = 'list',
  });

  @override
  State<PropertyDetailScreen> createState() => _PropertyDetailScreenState();
}

class _PropertyDetailScreenState extends State<PropertyDetailScreen> {
  final _pageController = PageController();
  int _selectedTabIndex = 0;
  final Completer<GoogleMapController> _mapController = Completer();
  String? _darkMapStyle;

  @override
  void initState() {
    super.initState();
    _loadMapStyle();
  }

  Future<void> _loadMapStyle() async {
    _darkMapStyle = await rootBundle.loadString('assets/map_style_dark.json');
    if (_mapController.isCompleted) {
      final controller = await _mapController.future;
      if (mounted && Theme.of(context).brightness == Brightness.dark) {
        await controller.setMapStyle(_darkMapStyle);
      }
    }
  }

  void _shareProperty() {
    final propertyUrl = "https://guriup.com/property/${widget.property.id}";
    Share.share(
      'Check out this property: ${widget.property.title}\n\nView it here: $propertyUrl',
      subject: 'Property For You: ${widget.property.title}',
    );
  }

  void _openFullScreenMap() {
    if (widget.property.coordinates == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location data is not available.')),
      );
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(
      builder: (context) => FullScreenMapScreen(property: widget.property),
    ));
  }

  void _openFullScreenGallery(final int initialIndex) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => FullScreenImageViewer(
          imageUrls: widget.property.images,
          initialIndex: initialIndex,
          heroTagPrefix: widget.heroTagPrefix,
        ),
      ),
    );
  }

  void _startChatWithAgent() async {
    final property = widget.property;
    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please log in to contact the agent.')),
      );
      return;
    }

    if (currentUser.uid == property.agentId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("You cannot start a chat with yourself.")),
      );
      return;
    }

    final participants = [currentUser.uid, property.agentId]..sort();
    final chatId = '${participants.join('_')}_${property.id}';
    final chatDocRef = FirebaseFirestore.instance.collection('chats').doc(chatId);

    await chatDocRef.set({
      'participants': participants,
      'propertyId': property.id,
      'propertyTitle': property.title,
      'propertyImage': property.images.isNotEmpty ? property.images.first : '',
      'participantNames': {
        currentUser.uid: currentUser.displayName ?? 'Customer',
        property.agentId: property.agentName,
      },
      'unreadCount_${currentUser.uid}': 0,
      'unreadCount_${property.agentId}': 0,
    }, SetOptions(merge: true));

    Navigator.of(context).push(MaterialPageRoute(
      builder: (context) => ChatScreen(
        chatId: chatId,
        recipientId: property.agentId,
        recipientName: property.agentName,
      ),
    ));
  }

  void _showBookingBottomSheet(BuildContext context) {
    final theme = Theme.of(context);
    showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (modalContext) {
          return DraggableScrollableSheet(
              initialChildSize: 0.85,
              maxChildSize: 0.85,
              minChildSize: 0.5,
              builder: (_, controller) {
                return Container(
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(24),
                      topRight: Radius.circular(24),
                    ),
                  ),
                  child: _BookingFormSheet(
                    property: widget.property,
                    scrollController: controller,
                    scaffoldContext: context,
                  ),
                );
              });
        });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Stack(
        children: [
          CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              _buildSliverAppBar(theme),
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16.0, vertical: 16.0),
                sliver: SliverToBoxAdapter(
                  child: _buildContentContainer(theme),
                ),
              ),
              SliverToBoxAdapter(child: _buildRelatedProperties(theme)),
              const SliverToBoxAdapter(child: SizedBox(height: 120)),
            ],
          ),
          _buildBottomBar(theme),
        ],
      ),
    );
  }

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
              tag: '${widget.heroTagPrefix}_image_${widget.property.id}',
              child: PageView.builder(
                controller: _pageController,
                itemCount: widget.property.images.isNotEmpty
                    ? widget.property.images.length
                    : 1,
                itemBuilder: (context, index) {
                  final imageUrl = widget.property.images.isNotEmpty
                      ? widget.property.images[index]
                      : 'https://placehold.co/600x400/grey/white?text=No+Image';
                  return GestureDetector(
                    onTap: () => widget.property.images.isNotEmpty
                        ? _openFullScreenGallery(index)
                        : null,
                    child: CachedNetworkImage(
                      imageUrl: imageUrl,
                      fit: BoxFit.cover,
                      color: Colors.black.withOpacity(0.3),
                      colorBlendMode: BlendMode.darken,
                      placeholder: (context, url) =>
                          Container(color: Colors.grey[300]),
                      errorWidget: (context, url, error) => Container(
                          color: Colors.grey[300],
                          child: Icon(Icons.apartment,
                              color: Colors.grey[400], size: 80)),
                    ),
                  );
                },
              ),
            ),
            if (widget.property.images.length > 1)
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16.0),
                  child: SmoothPageIndicator(
                    controller: _pageController,
                    count: widget.property.images.length,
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
        _buildAppBarCircleButton(theme, Icons.share_outlined, _shareProperty),
        const SizedBox(width: 8),
        Consumer<FavoriteProvider>(
          builder: (context, favoriteProvider, child) {
            final isFavorited =
                favoriteProvider.isFavorited(widget.property.id);
            return _buildAppBarCircleButton(
              theme,
              isFavorited ? Icons.favorite : Icons.favorite_border,
              () => favoriteProvider.toggleFavorite(widget.property.id),
              isFavorite: true,
              isFavorited: isFavorited,
            );
          },
        ),
        const SizedBox(width: 12),
      ],
    );
  }

  Widget _buildAppBarCircleButton(
      ThemeData theme, IconData icon, VoidCallback onPressed,
      {bool isFavorite = false, bool isFavorited = false}) {
    return GestureDetector(
      onTap: onPressed,
      child: CircleAvatar(
        backgroundColor: Colors.black.withOpacity(0.5),
        child: Icon(
          icon,
          color: isFavorite && isFavorited ? theme.primaryColor : Colors.white,
          size: 22,
        ),
      ),
    );
  }

  Widget _buildContentContainer(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24.0),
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
                Text(widget.property.title,
                    style: theme.textTheme.headlineLarge),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.location_on_outlined,
                        color: theme.textTheme.bodyMedium?.color, size: 16),
                    const SizedBox(width: 4),
                    Text("${widget.property.area}, ${widget.property.city}",
                        style: theme.textTheme.bodyMedium),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      widget.property.displayPrice,
                      style: theme.textTheme.headlineLarge?.copyWith(
                          color: theme.primaryColor,
                          fontWeight: FontWeight.bold),
                    ),
                    if (widget.property.hasValidDiscount) ...[
                      const SizedBox(width: 12),
                      Text(
                        widget.property.originalPriceDisplay,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: Colors.grey,
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildTabButton(theme, "About", 0),
              const SizedBox(width: 16),
              _buildTabButton(theme, "Gallery", 1),
            ],
          ),
          const SizedBox(height: 24),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: _selectedTabIndex == 0
                ? _buildAboutContent(theme)
                : _buildGalleryContent(),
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
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        decoration: isSelected
            ? BoxDecoration(
                color: theme.primaryColor,
                borderRadius: BorderRadius.circular(24))
            : BoxDecoration(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: theme.primaryColor, width: 1.5)),
        child: Text(text,
            style: TextStyle(
                color: isSelected
                    ? theme.colorScheme.onPrimary
                    : theme.primaryColor,
                fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildAboutContent(ThemeData theme) {
    return Padding(
      key: const ValueKey('about_tab'),
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Features",
              style: theme.textTheme.headlineLarge?.copyWith(fontSize: 20)),
          const SizedBox(height: 16),
          _buildFeaturesGrid(theme),
          const SizedBox(height: 24),
          _buildAllFeaturesList(theme),
          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 24),
          Text("Description",
              style: theme.textTheme.headlineLarge?.copyWith(fontSize: 20)),
          const SizedBox(height: 16),
          Text(widget.property.description,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(fontSize: 16, height: 1.6)),
          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 24),
          if (widget.property.coordinates != null) ...[
            Text("Location",
                style: theme.textTheme.headlineLarge?.copyWith(fontSize: 20)),
            const SizedBox(height: 16),
            _buildLocationMap(theme),
            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 24),
          ],
          _buildAgentInfo(theme),
        ],
      ),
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
                  target: widget.property.coordinates!, zoom: 15),
              onMapCreated: (controller) async {
                if (!_mapController.isCompleted) {
                  _mapController.complete(controller);
                }
                if (Theme.of(context).brightness == Brightness.dark &&
                    _darkMapStyle != null) {
                  await controller.setMapStyle(_darkMapStyle!);
                }
              },
              circles: {
                Circle(
                  circleId: CircleId(widget.property.id),
                  center: widget.property.coordinates!,
                  radius: 150,
                  strokeWidth: 3,
                  strokeColor: theme.primaryColor,
                  fillColor: theme.primaryColor.withOpacity(0.2),
                )
              },
              markers: {
                Marker(
                    markerId: MarkerId(widget.property.id),
                    position: widget.property.coordinates!)
              },
              zoomControlsEnabled: false,
              mapToolbarEnabled: false,
            ),
          ),
        ),
      ),
    );
  }

  // --- FIX: Made features smaller and more compact ---
  Widget _buildFeaturesGrid(ThemeData theme) {
    final features = widget.property.featuresForUI;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: features.length > 4 ? 4 : features.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        childAspectRatio: 1.1, // Adjusted for better fit
        crossAxisSpacing: 10, // Reduced spacing
        mainAxisSpacing: 10,  // Reduced spacing
      ),
      itemBuilder: (context, index) {
        final feature = features[index];
        return Container(
          decoration: BoxDecoration(
            border: Border.all(color: theme.dividerColor.withOpacity(0.5)),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(feature['icon'], color: theme.primaryColor, size: 24), // Was 28
              const SizedBox(height: 6), // Was 8
              Text(feature['label'],
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 11), // Made text smaller
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAllFeaturesList(ThemeData theme) {
    final allFeatures = {
      'Furnished': widget.property.isFurnished,
      'Has Balcony': widget.property.hasBalcony,
      'Has Garden': widget.property.hasGarden,
      'Has Pool': widget.property.hasPool,
      'Single Floor': widget.property.isSingleFloor,
      'Has Porch': widget.property.hasPorch,
      'Has Kitchenette': widget.property.hasKitchenette,
      'Has Gate': widget.property.hasGate,
      'Water Available': widget.property.waterAvailable,
      'Has Meeting Room': widget.property.hasMeetingRoom,
      'Has Internet': widget.property.hasInternet,
      'Has Parking': widget.property.hasParking,
      'Is Fenced': widget.property.hasFence,
      'Has Shopfront': widget.property.hasShopfront,
      'Has Storage': widget.property.hasStorage,
      'Has Restroom': widget.property.hasRestroom,
      'Has Stage/Podium': widget.property.hasStage,
      'Has Air Conditioning': widget.property.hasAirConditioning,
      'Has Food Court': widget.property.hasFoodCourt,
      'Has Security': widget.property.hasSecurity,
      'Has Elevators': widget.property.hasElevators,
    };
    final availableFeatures =
        allFeatures.entries.where((entry) => entry.value == true).toList();
    if (availableFeatures.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Amenities',
            style: theme.textTheme.headlineLarge?.copyWith(fontSize: 20)),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12.0,
          runSpacing: 12.0,
          children: availableFeatures.take(8).map((feature) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: theme.dividerColor)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.check, color: Colors.green, size: 16),
                  const SizedBox(width: 6),
                  Text(feature.key, style: theme.textTheme.bodyMedium),
                ],
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildGalleryContent() {
    return GridView.builder(
      key: const ValueKey('gallery_tab'),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      itemCount: widget.property.images.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
      ),
      itemBuilder: (context, index) {
        return GestureDetector(
          onTap: () => _openFullScreenGallery(index),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: CachedNetworkImage(
                imageUrl: widget.property.images[index], fit: BoxFit.cover),
          ),
        );
      },
    );
  }

  // --- FIX: Added StreamBuilder to fetch and display the agent's photo ---
  Widget _buildAgentInfo(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Contact Agent",
              style: theme.textTheme.headlineLarge?.copyWith(fontSize: 20)),
          const SizedBox(height: 24),
          StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance
                .collection('agents')
                .doc(widget.property.agentId)
                .snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(radius: 30, child: Icon(Icons.person, size: 30)),
                  title: Text(widget.property.agentName, style: theme.textTheme.titleMedium),
                  subtitle: Text('Loading agent details...', style: theme.textTheme.bodyMedium),
                );
              }

              final agentData = snapshot.data!.data() as Map<String, dynamic>? ?? {};
              final photoUrl = agentData['photoURL'];

              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  radius: 30,
                  backgroundColor: theme.primaryColor.withOpacity(0.1),
                  backgroundImage: photoUrl != null ? NetworkImage(photoUrl) : null,
                  child: photoUrl == null ? Icon(Icons.person, size: 30, color: theme.primaryColor) : null,
                ),
                title: Text(widget.property.agentName, style: theme.textTheme.titleMedium),
                subtitle: Text('Your Trusted Real Estate Partner', style: theme.textTheme.bodyMedium),
                trailing: IconButton(
                  icon: Icon(Icons.chat_bubble_outline, color: theme.primaryColor, size: 28),
                  onPressed: _startChatWithAgent,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRelatedProperties(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Text("Related Properties",
              style: theme.textTheme.headlineLarge?.copyWith(fontSize: 20)),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 220,
          child: FutureBuilder<QuerySnapshot>(
            future: FirebaseFirestore.instance
                .collection('property')
                .where('location.city', isEqualTo: widget.property.city)
                .where('status', isNotEqualTo: 'sold')
                .limit(6)
                .get(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return const Center(
                    child: Text('No related properties found.'));
              }

              final relatedProperties = snapshot.data!.docs
                  .where((doc) => doc.id != widget.property.id)
                  .map((doc) => Property.fromFirestore(doc))
                  .take(5)
                  .toList();

              if (relatedProperties.isEmpty) {
                return const Center(
                    child: Text('No related properties found.'));
              }

              return ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(left: 24),
                itemCount: relatedProperties.length,
                itemBuilder: (context, index) =>
                    _buildRelatedPropertyCard(theme, relatedProperties[index]),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildRelatedPropertyCard(ThemeData theme, Property property) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
        builder: (context) => PropertyDetailScreen(
          property: property,
          heroTagPrefix: 'related',
        ),
      )),
      child: Container(
        width: 180,
        margin: const EdgeInsets.only(right: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Hero(
              tag: 'related_image_${property.id}',
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: CachedNetworkImage(
                  imageUrl: property.images.isNotEmpty
                      ? property.images.first
                      : 'https://placehold.co/600x400/grey/white?text=No+Image',
                  height: 120,
                  width: 180,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(property.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              property.featuresForUI.take(2).map((f) => f['label']).join(' | '),
              style: theme.textTheme.bodySmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar(ThemeData theme) {
    final bool isRented = widget.property.status == 'rented_out';

    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        height: 100,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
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
        child: isRented
            ? Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.red[700],
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Text('Currently Rented',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white)),
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Expanded(
                    flex: 2,
                    child: OutlinedButton.icon(
                      onPressed: _startChatWithAgent,
                      icon: const Icon(Icons.chat_bubble_outline),
                      label: const Text("Chat"),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: theme.primaryColor,
                        side: BorderSide(color: theme.primaryColor),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: ElevatedButton.icon(
                      onPressed: () => _showBookingBottomSheet(context),
                      icon: const Icon(Icons.event_available_outlined),
                      label: const Text("Request a Tour"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.primaryColor,
                        foregroundColor: theme.colorScheme.onPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _BookingFormSheet extends StatefulWidget {
  final Property property;
  final ScrollController scrollController;
  final BuildContext scaffoldContext;

  const _BookingFormSheet(
      {required this.property,
      required this.scrollController,
      required this.scaffoldContext});

  @override
  State<_BookingFormSheet> createState() => _BookingFormSheetState();
}

class _BookingFormSheetState extends State<_BookingFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _dateController = TextEditingController();
  final _timeController = TextEditingController();

  Future<void> _submitBooking() async {
    if (!_formKey.currentState!.validate()) return;

    const agentPhoneNumber = "+252633227084";
    final message =
        "Salaam, waxan rabaa inan dalbado booqasho guri, '${widget.property.title}'.\n"
        "Taariikhda: ${_dateController.text}\n"
        "Saacada: ${_timeController.text}\n"
        "Magacaygu waa: ${_nameController.text}\n"
        "Lambarkeygu waa: ${_phoneController.text}";
    final Uri whatsappUri = Uri.parse(
        "https://wa.me/$agentPhoneNumber?text=${Uri.encodeComponent(message)}");

    try {
      if (mounted) Navigator.of(context).pop();
      if (await canLaunchUrl(whatsappUri)) {
        await launchUrl(whatsappUri, mode: LaunchMode.externalApplication);
      } else {
        throw 'Could not launch $whatsappUri';
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(widget.scaffoldContext).showSnackBar(
            SnackBar(content: Text('Could not open WhatsApp. Error: $e')));
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _dateController.dispose();
    _timeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final inputDecoration = InputDecoration(
      filled: true,
      fillColor: theme.scaffoldBackgroundColor,
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
              color: theme.primaryColor.withOpacity(0.5), width: 1.0)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: theme.primaryColor, width: 2.0)),
      errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: theme.colorScheme.error, width: 1.5)),
      focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: theme.colorScheme.error, width: 2.0)),
      prefixIconColor: theme.primaryColor,
    );

    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.all(24.0),
      children: [
        Center(
            child: Container(
                height: 5,
                width: 40,
                decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(12)))),
        const SizedBox(height: 20),
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            alignment: Alignment.bottomLeft,
            children: [
              CachedNetworkImage(
                imageUrl: widget.property.images.isNotEmpty
                    ? widget.property.images.first
                    : '',
                height: 150,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
              Container(
                  height: 150,
                  decoration: BoxDecoration(
                      gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                        Colors.transparent,
                        Colors.black.withOpacity(0.8)
                      ]))),
              Padding(
                padding: const EdgeInsets.all(12.0),
                child: Text(widget.property.title,
                    style: theme.textTheme.titleLarge?.copyWith(
                        color: Colors.white, fontWeight: FontWeight.bold)),
              )
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text("Schedule a Tour", style: theme.textTheme.headlineMedium),
        const SizedBox(height: 8),
        Text("Select your preferred date and time to visit the property.",
            style: theme.textTheme.bodyMedium),
        const SizedBox(height: 24),
        Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                  controller: _nameController,
                  decoration: inputDecoration.copyWith(
                      labelText: 'Your Name',
                      prefixIcon: const Icon(Icons.person_outline)),
                  validator: (v) =>
                      v!.isEmpty ? 'Please enter your name' : null),
              const SizedBox(height: 16),
              TextFormField(
                  controller: _phoneController,
                  decoration: inputDecoration.copyWith(
                      labelText: 'Phone Number',
                      prefixIcon: const Icon(Icons.phone_outlined)),
                  keyboardType: TextInputType.phone,
                  validator: (v) =>
                      v!.isEmpty ? 'Please enter your phone' : null),
              const SizedBox(height: 16),
              TextFormField(
                controller: _dateController,
                decoration: inputDecoration.copyWith(
                    labelText: 'Preferred Date',
                    prefixIcon: const Icon(Icons.calendar_today_outlined)),
                readOnly: true,
                onTap: () async {
                  DateTime? date = await showDatePicker(
                      context: context,
                      initialDate: DateTime.now(),
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 90)));
                  if (date != null) {
                    _dateController.text =
                        DateFormat('yyyy-MM-dd').format(date);
                  }
                },
                validator: (v) => v!.isEmpty ? 'Please select a date' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _timeController,
                decoration: inputDecoration.copyWith(
                    labelText: 'Preferred Time',
                    prefixIcon: const Icon(Icons.access_time_outlined)),
                readOnly: true,
                onTap: () async {
                  TimeOfDay? time = await showTimePicker(
                      context: context, initialTime: TimeOfDay.now());
                  if (time != null) _timeController.text = time.format(context);
                },
                validator: (v) => v!.isEmpty ? 'Please select a time' : null,
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _submitBooking,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.primaryColor,
                    foregroundColor: theme.colorScheme.onPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Confirm Booking via WhatsApp'),
                ),
              )
            ],
          ),
        ),
      ],
    );
  }
}

class FullScreenMapScreen extends StatefulWidget {
  final Property property;
  const FullScreenMapScreen({super.key, required this.property});

  @override
  State<FullScreenMapScreen> createState() => _FullScreenMapScreenState();
}

class _FullScreenMapScreenState extends State<FullScreenMapScreen> {
  final Completer<GoogleMapController> _controller = Completer();
  String? _darkMapStyle;
  MapType _currentMapType = MapType.normal;

  @override
  void initState() {
    super.initState();
    _loadMapStyle();
  }

  Future<void> _loadMapStyle() async {
    _darkMapStyle = await rootBundle.loadString('assets/map_style_dark.json');
  }

  Future<void> _setMapStyle() async {
    final controller = await _controller.future;
    final theme = Theme.of(context);
    if (theme.brightness == Brightness.dark) {
      controller.setMapStyle(_darkMapStyle);
    } else {
      controller.setMapStyle(null);
    }
  }

  void _cycleMapType() {
    setState(() {
      _currentMapType = _currentMapType == MapType.normal
          ? MapType.satellite
          : MapType.normal;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.property.title),
        backgroundColor: theme.appBarTheme.backgroundColor,
      ),
      body: GoogleMap(
        mapType: _currentMapType,
        compassEnabled: true,
        zoomControlsEnabled: true,
        mapToolbarEnabled: true,
        myLocationEnabled: true,
        myLocationButtonEnabled: true,
        initialCameraPosition:
            CameraPosition(target: widget.property.coordinates!, zoom: 16),
        onMapCreated: (controller) {
          _controller.complete(controller);
          _setMapStyle();
        },
        markers: {
          Marker(
              markerId: MarkerId(widget.property.id),
              position: widget.property.coordinates!)
        },
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endTop,
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(top: 100.0),
        child: FloatingActionButton(
          onPressed: _cycleMapType,
          tooltip: 'Change Map Type',
          child: const Icon(Icons.layers),
        ),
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
    final theme = Theme.of(context);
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
      body: Stack(
        children: [
          PhotoViewGallery.builder(
            itemCount: imageUrls.length,
            pageController: pageController,
            builder: (context, index) {
              return PhotoViewGalleryPageOptions(
                imageProvider: CachedNetworkImageProvider(imageUrls[index]),
                minScale: PhotoViewComputedScale.contained,
                maxScale: PhotoViewComputedScale.covered * 2,
                heroAttributes: PhotoViewHeroAttributes(
                    tag: "${heroTagPrefix}_gallery_image_$index"),
              );
            },
            scrollPhysics: const BouncingScrollPhysics(),
            backgroundDecoration: const BoxDecoration(color: Colors.black),
          ),
          if (imageUrls.length > 1)
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: SmoothPageIndicator(
                  controller: pageController,
                  count: imageUrls.length,
                  effect: WormEffect(
                      dotColor: Colors.white54,
                      activeDotColor: theme.primaryColor),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
