// lib/src/features/hotels/screens/mybookings.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:guriup/src/features/hotels/models/booking_models.dart';
import 'package:guriup/src/features/hotels/models/hotel_model.dart'; // Ensure correct path
// import 'package:guriup/src/features/hotels/screens/hotelview.dart'; // Uncomment and fix path to your HotelDetailScreen
import 'package:intl/intl.dart';
import 'package:guriup/src/core/services/hotel_api_service.dart';

/// Mock adapter to allow Hotel.fromFirestore() to parse API JSON Maps safely
class FakeDocumentSnapshot implements DocumentSnapshot {
  final Map<String, dynamic> _data;
  FakeDocumentSnapshot(this._data);

  @override
  // Safely converts ints to strings if the API returns an integer ID
  String get id => _data['_id']?.toString() ?? _data['id']?.toString() ?? '';
  @override
  Map<String, dynamic> data() => _data;
  @override
  bool get exists => true;
  @override
  dynamic get(Object field) => _data[field.toString()];
  @override
  dynamic operator [](Object field) => _data[field.toString()];
  @override
  SnapshotMetadata get metadata => throw UnimplementedError();
  @override
  DocumentReference get reference => throw UnimplementedError();
}

class MyBookingsScreen extends StatefulWidget {
  const MyBookingsScreen({super.key});

  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen> {
  DateTime? _parseDate(dynamic dateVal) {
    if (dateVal == null) return null;
    if (dateVal is Timestamp) return dateVal.toDate();
    if (dateVal is String) return DateTime.tryParse(dateVal);
    if (dateVal is int) return DateTime.fromMillisecondsSinceEpoch(dateVal);
    return null;
  }

  Booking? _safeParseBooking(Map<String, dynamic> rawData) {
    try {
      final Map<String, dynamic> normalized = Map<String, dynamic>.from(rawData);
      
      // Map potential API snake_case to Firebase camelCase and provide safe defaults
      normalized['hotelName'] = normalized['hotelName'] ?? normalized['hotel_name'] ?? 'Hotel';
      normalized['roomName'] = normalized['roomName'] ?? normalized['room_name'] ?? 'Room';
      normalized['paymentStatus'] = normalized['paymentStatus'] ?? normalized['payment_status'] ?? 'pending';
      normalized['userName'] = normalized['userName'] ?? normalized['user_name'] ?? 'Guest';
      normalized['userPhone'] = normalized['userPhone'] ?? normalized['user_phone'] ?? '';
      normalized['adults'] = normalized['adults'] ?? 1;
      normalized['children'] = normalized['children'] ?? 0;
      normalized['roomsBooked'] = normalized['roomsBooked'] ?? normalized['rooms_booked'] ?? 1;
      normalized['totalAmount'] = (normalized['totalAmount'] ?? normalized['total_amount'] ?? 0).toDouble();
      normalized['isCancelled'] = normalized['isCancelled'] ?? normalized['is_cancelled'] ?? false;

      // Convert API string dates to Firestore Timestamps to prevent .toDate() crashes
      final checkIn = _parseDate(normalized['checkInDate'] ?? normalized['check_in_date']);
      final checkOut = _parseDate(normalized['checkOutDate'] ?? normalized['check_out_date']);
      if (checkIn != null) normalized['checkInDate'] = Timestamp.fromDate(checkIn);
      if (checkOut != null) normalized['checkOutDate'] = Timestamp.fromDate(checkOut);

      return Booking.fromFirestore(FakeDocumentSnapshot(normalized));
    } catch (e) {
      debugPrint("Error parsing single booking: $e");
      return null; // Skips corrupted bookings instead of crashing the whole screen
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'My Bookings',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: theme.scaffoldBackgroundColor,
        foregroundColor: theme.textTheme.bodyLarge?.color,
      ),
      body: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, authSnapshot) {
          if (authSnapshot.connectionState == ConnectionState.waiting) {
            return Center(
                child: CircularProgressIndicator(color: theme.primaryColor));
          }

          if (!authSnapshot.hasData || authSnapshot.data == null) {
            return Center(
              child: Text(
                "Please log in to see your bookings.",
                style: GoogleFonts.poppins(color: Colors.grey),
              ),
            );
          }

          final String currentUserId = authSnapshot.data!.uid;

          return FutureBuilder<ApiResponse<List<Map<String, dynamic>>>>(
            future: HotelApiService().getBookings(userId: currentUserId),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return Center(
                    child:
                        CircularProgressIndicator(color: theme.primaryColor));
              }
              if (snapshot.hasError) {
                return Center(
                    child: Text("Error: ${snapshot.error}",
                        style: GoogleFonts.poppins(color: Colors.red)));
              }
              final rawList = snapshot.data?.data;
              if (snapshot.data == null || !snapshot.data!.isSuccess || rawList == null || rawList.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: theme.primaryColor.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.calendar_today_rounded, size: 60, color: theme.primaryColor),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'No Bookings Yet',
                        style: GoogleFonts.poppins(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: theme.textTheme.bodyLarge?.color,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Your upcoming stays will appear here.',
                        style: GoogleFonts.poppins(color: Colors.grey, fontSize: 14),
                      ),
                    ],
                  ),
                );
              }

              // Maps safely and removes any null (corrupted) bookings
              final bookings = rawList
                  .map((data) => _safeParseBooking(data))
                  .whereType<Booking>()
                  .toList();
                  
              if (bookings.isEmpty) {
                 return Center(
                  child: Text("No valid bookings found.", style: GoogleFonts.poppins(color: Colors.grey)),
                 );
              }

              return ListView.separated(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.all(20.0),
                itemCount: bookings.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 16),
                itemBuilder: (context, index) {
                  return _BookingHistoryCard(booking: bookings[index]);
                },
              );
            },
          );
        },
      ),
    );
  }
}

// ===========================================================================
// MAIN LIST CARD
// ===========================================================================
class _BookingHistoryCard extends StatelessWidget {
  final Booking booking;
  const _BookingHistoryCard({required this.booking});

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'paid':
      case 'confirmed':
        return const Color(0xFF10B981);
      case 'pending':
        return const Color(0xFFF59E0B);
      case 'cancelled':
        return const Color(0xFFEF4444);
      default:
        return Colors.grey;
    }
  }

  String _formatDate(DateTime date) => DateFormat('MMM d').format(date);
  String _formatYear(DateTime date) => DateFormat('yyyy').format(date);

  void _openDetailScreen(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => BookingDetailScreen(booking: booking)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColor = _getStatusColor(
        booking.isCancelled ? 'cancelled' : booking.paymentStatus);
    final isDark = theme.brightness == Brightness.dark;

    return GestureDetector(
      onTap: () => _openDetailScreen(context),
      child: Container(
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          booking.hotelName,
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: theme.textTheme.bodyLarge?.color,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(Icons.bed_outlined,
                                size: 16, color: Colors.grey.shade500),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                booking.roomName,
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  color: Colors.grey.shade500,
                                  fontWeight: FontWeight.w500,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: statusColor.withOpacity(0.2)),
                    ),
                    child: Text(
                      booking.isCancelled
                          ? 'CANCELLED'
                          : booking.paymentStatus.toUpperCase(),
                      style: GoogleFonts.poppins(
                        color: statusColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return Flex(
                    direction: Axis.horizontal,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    mainAxisSize: MainAxisSize.max,
                    children: List.generate(
                      (constraints.constrainWidth() / 10).floor(),
                      (index) => SizedBox(
                        width: 5,
                        height: 1,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                              color: theme.dividerColor.withOpacity(0.5)),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  _buildDateColumn(theme, "Check In", booking.checkInDate,
                      CrossAxisAlignment.start),
                  Expanded(
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: theme.scaffoldBackgroundColor,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.arrow_forward_rounded,
                            size: 16, color: theme.disabledColor),
                      ),
                    ),
                  ),
                  _buildDateColumn(theme, "Check Out", booking.checkOutDate,
                      CrossAxisAlignment.end),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor.withOpacity(0.5),
                borderRadius:
                    const BorderRadius.vertical(bottom: Radius.circular(24)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.people_outline_rounded,
                          size: 18, color: theme.primaryColor),
                      const SizedBox(width: 8),
                      Text(
                        '${booking.adults + booking.children} Guests',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: theme.textTheme.bodyMedium?.color,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    '\$${booking.totalAmount.toStringAsFixed(2)}',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: theme.primaryColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDateColumn(
      ThemeData theme, String label, DateTime date, CrossAxisAlignment align) {
    return Column(
      crossAxisAlignment: align,
      children: [
        Text(
          label.toUpperCase(),
          style: GoogleFonts.poppins(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade500,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _formatDate(date),
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: theme.textTheme.bodyLarge?.color,
          ),
        ),
        Text(
          _formatYear(date),
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: Colors.grey.shade500,
          ),
        ),
      ],
    );
  }
}

// ===========================================================================
// SINGLE BOOKING DETAIL SCREEN
// ===========================================================================
class BookingDetailScreen extends StatefulWidget {
  final Booking booking;
  const BookingDetailScreen({super.key, required this.booking});

  @override
  State<BookingDetailScreen> createState() => _BookingDetailScreenState();
}

class _BookingDetailScreenState extends State<BookingDetailScreen> {
  bool _isLoadingHotel = false;
  bool _isCancelling = false;

  Future<void> _viewHotel() async {
    setState(() => _isLoadingHotel = true);
    try {
      final response = await HotelApiService().getHotelById(widget.booking.hotelId);
      if (!response.isSuccess || response.data == null) {
        throw Exception("Hotel no longer exists.");
      }

      final hotel = Hotel.fromFirestore(FakeDocumentSnapshot(response.data!));

      if (!mounted) return;
      // ✅ REPLACE WITH YOUR ACTUAL HOTEL DETAIL SCREEN ROUTE
      // Navigator.push(context, MaterialPageRoute(builder: (_) => HotelDetailScreen(hotel: hotel)));

      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Routing to Hotel View...")));
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("Error loading hotel: $e")));
    } finally {
      if (mounted) setState(() => _isLoadingHotel = false);
    }
  }

  Future<void> _cancelBooking() async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text("Cancel Booking",
            style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
        content: Text(
            "Are you sure you want to cancel this booking? This action cannot be undone.",
            style: GoogleFonts.poppins()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text("Keep Booking",
                style: GoogleFonts.poppins(color: Colors.grey[600])),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: Text("Yes, Cancel",
                style: GoogleFonts.poppins(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isCancelling = true);
    try {
      final response = await HotelApiService().cancelBooking(widget.booking.id, widget.booking.hotelId);
      if (!response.isSuccess) throw Exception(response.message);
      
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text("Booking cancelled successfully."),
        backgroundColor: Colors.green,
      ));
      Navigator.pop(context); // Go back to the list
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("Failed to cancel: $e")));
    } finally {
      if (mounted) setState(() => _isCancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;
    final isDark = theme.brightness == Brightness.dark;

    // Live representation so UI reflects correctly if we are in this screen
    final bool isCancelled = widget.booking.isCancelled;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text("Booking Details",
            style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
        centerTitle: true,
        elevation: 0,
        backgroundColor: theme.scaffoldBackgroundColor,
        foregroundColor: textColor,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. HEADER
            Center(
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: isCancelled
                      ? Colors.red.withOpacity(0.1)
                      : const Color(0xFF1565C0).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isCancelled
                      ? Icons.cancel_outlined
                      : Icons.check_circle_outline,
                  size: 64,
                  color: isCancelled ? Colors.red : const Color(0xFF1565C0),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Center(
              child: Text(
                isCancelled ? "Booking Cancelled" : "Booking Confirmed",
                style: GoogleFonts.poppins(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: textColor),
              ),
            ),
            Center(
              child: Text(
                "ID: ${widget.booking.id}",
                style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey),
              ),
            ),
            const SizedBox(height: 32),

            // 2. HOTEL INFO
            _buildSectionTitle("Hotel Details", textColor),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: theme.dividerColor.withOpacity(0.5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.booking.hotelName,
                      style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: textColor)),
                  const SizedBox(height: 8),
                  Text("Room: ${widget.booking.roomName}",
                      style: GoogleFonts.poppins(
                          fontSize: 14, color: Colors.grey[600])),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // 3. STAY DETAILS
            _buildSectionTitle("Stay Information", textColor),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: theme.dividerColor.withOpacity(0.5)),
              ),
              child: Column(
                children: [
                  _buildDetailRow(
                      "Check-In",
                      DateFormat('EEEE, MMM d, yyyy')
                          .format(widget.booking.checkInDate),
                      textColor),
                  const Divider(height: 24),
                  _buildDetailRow(
                      "Check-Out",
                      DateFormat('EEEE, MMM d, yyyy')
                          .format(widget.booking.checkOutDate),
                      textColor),
                  const Divider(height: 24),
                  _buildDetailRow(
                      "Guests",
                      "${widget.booking.adults} Adults, ${widget.booking.children} Children",
                      textColor),
                  const Divider(height: 24),
                  _buildDetailRow("Rooms Booked",
                      "${widget.booking.roomsBooked}", textColor),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // 4. GUEST INFO
            _buildSectionTitle("Guest Details", textColor),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: theme.dividerColor.withOpacity(0.5)),
              ),
              child: Column(
                children: [
                  _buildDetailRow("Name", widget.booking.userName, textColor),
                  const Divider(height: 24),
                  _buildDetailRow("Phone", widget.booking.userPhone, textColor),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // 5. PAYMENT SUMMARY
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFF1565C0).withOpacity(isDark ? 0.2 : 0.05),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("Total Amount",
                      style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: textColor)),
                  Text("\$${widget.booking.totalAmount.toStringAsFixed(2)}",
                      style: GoogleFonts.poppins(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: const Color(0xFF1565C0))),
                ],
              ),
            ),
            const SizedBox(height: 40),

            // 6. ACTION BUTTONS
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isLoadingHotel ? null : _viewHotel,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1565C0),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                child: _isLoadingHotel
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2))
                    : Text("View Hotel",
                        style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white)),
              ),
            ),
            const SizedBox(height: 16),

            if (!isCancelled)
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: _isCancelling ? null : _cancelBooking,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                  child: _isCancelling
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                              color: Colors.red, strokeWidth: 2))
                      : Text("Cancel Booking",
                          style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.redAccent)),
                ),
              ),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title, Color textColor) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Text(
        title,
        style: GoogleFonts.poppins(
            fontSize: 18, fontWeight: FontWeight.w900, color: textColor),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, Color textColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey)),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: GoogleFonts.poppins(
                fontSize: 14, fontWeight: FontWeight.w600, color: textColor),
          ),
        ),
      ],
    );
  }
}