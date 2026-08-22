// lib/src/features/hotels/screens/add_edit_physical_room.dart

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:guriup/src/core/services/hotel_api_service.dart';
import 'package:guriup/src/features/hotels/model/room_model.dart';
import 'package:guriup/src/features/hotels/models/booking_service.dart';

class AddEditPhysicalRoomScreen extends StatefulWidget {
  final String hotelId;
  final PhysicalRoom? existingRoom;

  const AddEditPhysicalRoomScreen({
    super.key,
    required this.hotelId,
    this.existingRoom,
  });

  @override
  State<AddEditPhysicalRoomScreen> createState() =>
      _AddEditPhysicalRoomScreenState();
}

class _AddEditPhysicalRoomScreenState extends State<AddEditPhysicalRoomScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  
  // Exact DB Fields matching React version
  final _roomNumberController = TextEditingController();
  final _floorController = TextEditingController();
  final _buildingController = TextEditingController();
  final _notesController = TextEditingController();

  String? _selectedRoomTypeId;
  String _selectedRoomTypeName = '';
  String _operationalStatus = 'active';
  String _housekeepingStatus = 'clean';
  
  bool _isSaving = false;
  bool _showSuccess = false;

  bool get _isEditing => widget.existingRoom != null;

  @override
  void initState() {
    super.initState();
    if (widget.existingRoom != null) {
      final existing = widget.existingRoom!;
      _roomNumberController.text = existing.roomNumber;
      _floorController.text = existing.floor;
      _buildingController.text = existing.building;
      _notesController.text = existing.notes;
      _selectedRoomTypeId = existing.roomTypeId;
      _selectedRoomTypeName = existing.roomTypeName;
      _operationalStatus = existing.operationalStatus;
      _housekeepingStatus = existing.housekeepingStatus;
    }
  }

  @override
  void dispose() {
    _roomNumberController.dispose();
    _floorController.dispose();
    _buildingController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (_selectedRoomTypeId == null || _selectedRoomTypeId!.isEmpty) {
      _showError('Please choose a Room Type.');
      return;
    }
    
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    final now = DateTime.now();
    
    // DB Payload strictly matching React logic
    final room = PhysicalRoom(
      id: widget.existingRoom?.id ?? '',
      hotelId: widget.hotelId,
      roomTypeId: _selectedRoomTypeId!,
      roomTypeName: _selectedRoomTypeName,
      roomNumber: _roomNumberController.text.trim(),
      floor: _floorController.text.trim(),
      building: _buildingController.text.trim(),
      notes: _notesController.text.trim(),
      operationalStatus: _operationalStatus,
      housekeepingStatus: _housekeepingStatus,
      createdAt: widget.existingRoom?.createdAt ?? now,
      updatedAt: now,
    );

    final result = _isEditing
        ? await BookingService.updatePhysicalRoom(
            hotelId: widget.hotelId,
            physicalRoomId: widget.existingRoom!.id,
            updates: room.toJson(), // ✅ Changed to toJson()
          )
        : await BookingService.createPhysicalRoom(
            hotelId: widget.hotelId, room: room);

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (result.isSuccess) {
      setState(() => _showSuccess = true);
      await Future.delayed(const Duration(milliseconds: 1500));
      if (mounted) Navigator.of(context).pop(true);
    } else {
      _showError(result.message);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.info_outline_rounded, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(child: Text(message, style: const TextStyle(fontWeight: FontWeight.bold))),
          ],
        ),
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.all(20),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC), // slate-50
      body: Stack(
        children: [
          // MAIN SCROLL CONTENT
          CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 120,
                pinned: true,
                elevation: 0,
                backgroundColor: const Color(0xFFF8FAFC),
                surfaceTintColor: Colors.transparent,
                flexibleSpace: FlexibleSpaceBar(
                  titlePadding: const EdgeInsets.only(left: 60, bottom: 16, right: 20),
                  title: Text(
                    _isEditing ? 'Edit Physical Room' : 'Add Physical Room',
                    style: const TextStyle(
                      color: Color(0xFF0F172A), // slate-900
                      fontWeight: FontWeight.w900,
                      fontSize: 20,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFF0F172A), size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 120),
                sliver: SliverToBoxAdapter(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        // MODERN INLINE HEADER REPLICA
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(32),
                            border: Border.all(color: const Color(0xFFE2E8F0).withOpacity(0.8)),
                            boxShadow: [
                              BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4)),
                            ],
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEEF2FF), // indigo-50
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: const Color(0xFFE0E7FF).withOpacity(0.5)),
                                  boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4)],
                                ),
                                child: const Icon(Icons.door_front_door_rounded, color: Color(0xFF4F46E5), size: 28),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _isEditing ? 'Edit Physical Room' : 'Add Physical Room',
                                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFF0F172A)),
                                    ),
                                    const SizedBox(height: 4),
                                    const Text(
                                      'Assign a real room number to your existing room types.',
                                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 32),

                        // 1. ROOM TYPE ASSIGNMENT
                        _ModernFormCard(
                          number: '1',
                          title: 'Room Type Assignment',
                          description: 'Which category does this physical room belong to?',
                          child: _RoomTypeDropdown(
                            hotelId: widget.hotelId,
                            selectedRoomTypeId: _selectedRoomTypeId,
                            onChanged: (id, name) {
                              setState(() {
                                _selectedRoomTypeId = id;
                                _selectedRoomTypeName = name;
                              });
                            },
                          ),
                        ),
                        const SizedBox(height: 32),

                        // 2. ROOM IDENTITY
                        _ModernFormCard(
                          number: '2',
                          title: 'Room Identity',
                          description: 'The specific number and location in the hotel.',
                          child: Column(
                            children: [
                              _FieldWrapper(
                                label: 'Room Number *',
                                child: _ModernInput(
                                  controller: _roomNumberController,
                                  hint: 'e.g. 101',
                                  icon: Icons.tag_rounded,
                                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                                ),
                              ),
                              const SizedBox(height: 24),
                              Row(
                                children: [
                                  Expanded(
                                    child: _FieldWrapper(
                                      label: 'Floor',
                                      child: _ModernInput(
                                        controller: _floorController,
                                        hint: 'e.g. 1',
                                        icon: Icons.layers_rounded,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 20),
                                  Expanded(
                                    child: _FieldWrapper(
                                      label: 'Building / Wing',
                                      child: _ModernInput(
                                        controller: _buildingController,
                                        hint: 'e.g. Main',
                                        icon: Icons.apartment_rounded,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 32),

                        // 3. STATUS & HOUSEKEEPING
                        _ModernFormCard(
                          number: '3',
                          title: 'Status & Housekeeping',
                          description: 'Current condition of the physical room.',
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final isWide = constraints.maxWidth > 400;
                              final children = [
                                Expanded(
                                  flex: isWide ? 1 : 0,
                                  child: _FieldWrapper(
                                    label: 'Operational Status',
                                    child: Column(
                                      children: [
                                        _StatusBtn(
                                          active: _operationalStatus == 'active',
                                          label: 'Active',
                                          icon: Icons.check_circle_rounded,
                                          activeColor: const Color(0xFF10B981), // emerald-500
                                          activeBg: const Color(0xFFD1FAE5), // emerald-100
                                          activeText: const Color(0xFF065F46), // emerald-800
                                          onTap: () => setState(() => _operationalStatus = 'active'),
                                        ),
                                        const SizedBox(height: 12),
                                        _StatusBtn(
                                          active: _operationalStatus == 'out_of_order',
                                          label: 'Out of Order',
                                          icon: Icons.gpp_maybe_rounded,
                                          activeColor: const Color(0xFFF59E0B), // amber-500
                                          activeBg: const Color(0xFFFEF3C7), // amber-100
                                          activeText: const Color(0xFF92400E), // amber-800
                                          onTap: () => setState(() => _operationalStatus = 'out_of_order'),
                                        ),
                                        const SizedBox(height: 12),
                                        _StatusBtn(
                                          active: _operationalStatus == 'out_of_service',
                                          label: 'Out of Service',
                                          icon: Icons.error_outline_rounded,
                                          activeColor: const Color(0xFFF43F5E), // rose-500
                                          activeBg: const Color(0xFFFFE4E6), // rose-100
                                          activeText: const Color(0xFF9F1239), // rose-800
                                          onTap: () => setState(() => _operationalStatus = 'out_of_service'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (isWide) const SizedBox(width: 24) else const SizedBox(height: 32),
                                Expanded(
                                  flex: isWide ? 1 : 0,
                                  child: _FieldWrapper(
                                    label: 'Housekeeping Status',
                                    child: Column(
                                      children: [
                                        _StatusBtn(
                                          active: _housekeepingStatus == 'clean',
                                          label: 'Clean',
                                          icon: Icons.auto_awesome_rounded,
                                          activeColor: const Color(0xFF14B8A6), // teal-500
                                          activeBg: const Color(0xFFCCFBF1), // teal-100
                                          activeText: const Color(0xFF115E59), // teal-800
                                          onTap: () => setState(() => _housekeepingStatus = 'clean'),
                                        ),
                                        const SizedBox(height: 12),
                                        _StatusBtn(
                                          active: _housekeepingStatus == 'dirty',
                                          label: 'Dirty',
                                          icon: Icons.format_paint_rounded,
                                          activeColor: const Color(0xFFF97316), // orange-500
                                          activeBg: const Color(0xFFFFEDD5), // orange-100
                                          activeText: const Color(0xFF9A3412), // orange-800
                                          onTap: () => setState(() => _housekeepingStatus = 'dirty'),
                                        ),
                                        const SizedBox(height: 12),
                                        _StatusBtn(
                                          active: _housekeepingStatus == 'inspected',
                                          label: 'Inspected',
                                          icon: Icons.verified_rounded,
                                          activeColor: const Color(0xFF3B82F6), // blue-500
                                          activeBg: const Color(0xFFDBEAFE), // blue-100
                                          activeText: const Color(0xFF1E40AF), // blue-800
                                          onTap: () => setState(() => _housekeepingStatus = 'inspected'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ];

                              return isWide
                                  ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: children)
                                  : Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
                            }
                          ),
                        ),
                        const SizedBox(height: 32),

                        // 4. INTERNAL NOTES
                        _ModernFormCard(
                          number: '4',
                          title: 'Internal Notes',
                          description: 'Private notes for staff and housekeeping.',
                          child: _FieldWrapper(
                            label: 'Room Notes',
                            child: _ModernInput(
                              controller: _notesController,
                              hint: 'e.g. Near elevator, connecting door to 102...',
                              icon: Icons.sticky_note_2_rounded,
                              maxLines: 3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          // SUCCESS ANIMATION OVERLAY
          if (_showSuccess)
            Positioned(
              top: 60,
              left: 20,
              right: 20,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: const Duration(milliseconds: 400),
                curve: Curves.elasticOut,
                builder: (context, value, child) {
                  return Transform.translate(
                    offset: Offset(0, -50 * (1 - value)),
                    child: Opacity(
                      opacity: value.clamp(0.0, 1.0),
                      child: child,
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: const Color(0xFF34D399)),
                    boxShadow: [BoxShadow(color: const Color(0xFF10B981).withOpacity(0.4), blurRadius: 20, offset: const Offset(0, 10))],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.check_circle_outline_rounded, color: Colors.white, size: 28),
                      const SizedBox(width: 12),
                      Text(
                        _isEditing ? 'Successfully Updated!' : 'Successfully Added!',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // FLOATING ACTION DOCK
          Positioned(
            bottom: 24,
            left: 0,
            right: 0,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutCubic,
              builder: (context, value, child) {
                return Transform.translate(
                  offset: Offset(0, 50 * (1 - value)),
                  child: Opacity(
                    opacity: value,
                    child: child,
                  ),
                );
              },
              child: Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.9),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: const Color(0xFFE2E8F0).withOpacity(0.9)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.15),
                            blurRadius: 50,
                            offset: const Offset(0, 20),
                          )
                        ],
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: _isSaving ? null : _handleSave,
                          borderRadius: BorderRadius.circular(16),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2563EB), // blue-600
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF3B82F6).withOpacity(0.4),
                                  blurRadius: 16,
                                  offset: const Offset(0, 8),
                                )
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_isSaving)
                                  const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                                  )
                                else
                                  Icon(_isEditing ? Icons.save_rounded : Icons.add_rounded, color: Colors.white, size: 20),
                                const SizedBox(width: 10),
                                Text(
                                  _isSaving ? 'Saving...' : (_isEditing ? 'Save Physical Room' : 'Add Physical Room'),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// UI WRAPPERS & COMPONENTS
// ============================================================================

class _ModernFormCard extends StatelessWidget {
  final String number;
  final String title;
  final String description;
  final Widget child;

  const _ModernFormCard({
    required this.number,
    required this.title,
    required this.description,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(32), // 2rem
        border: Border.all(color: const Color(0xFFE2E8F0).withOpacity(0.8)), // slate-200
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF2FF), // indigo-50
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE0E7FF).withOpacity(0.5)),
                  boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4)],
                ),
                child: Center(
                  child: Text(
                    number,
                    style: const TextStyle(color: Color(0xFF4F46E5), fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF0F172A), letterSpacing: -0.5)),
                    const SizedBox(height: 4),
                    Text(description, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF64748B))),
                  ],
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Divider(color: Color(0xFFF1F5F9), thickness: 1.5, height: 1),
          ),
          child,
        ],
      ),
    );
  }
}

class _FieldWrapper extends StatelessWidget {
  final String label;
  final Widget child;

  const _FieldWrapper({required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              color: Color(0xFF64748B), // slate-500
              letterSpacing: 1.2,
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _ModernInput extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final int maxLines;
  final String? Function(String?)? validator;

  const _ModernInput({
    required this.controller,
    required this.hint,
    required this.icon,
    this.maxLines = 1,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      validator: validator,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontWeight: FontWeight.w600),
        prefixIcon: Padding(
          padding: EdgeInsets.only(left: 16, right: 12, bottom: maxLines > 1 ? 40 : 0),
          child: Icon(icon, color: const Color(0xFF94A3B8), size: 20), // slate-400
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 48),
        filled: true,
        fillColor: const Color(0xFFF8FAFC), // slate-50
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)), // slate-200
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF3B82F6), width: 2), // blue-500
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFEF4444), width: 2), // red-500
        ),
      ),
    );
  }
}

class _StatusBtn extends StatelessWidget {
  final bool active;
  final String label;
  final IconData icon;
  final Color activeColor;
  final Color activeBg;
  final Color activeText;
  final VoidCallback onTap;

  const _StatusBtn({
    required this.active,
    required this.label,
    required this.icon,
    required this.activeColor,
    required this.activeBg,
    required this.activeText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            color: active ? activeBg : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: active ? activeColor : Colors.transparent,
              width: 2,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: active ? activeColor : const Color(0xFF94A3B8),
              ),
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: active ? activeText : const Color(0xFF475569), // slate-600
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoomTypeDropdown extends StatelessWidget {
  final String hotelId;
  final String? selectedRoomTypeId;
  final void Function(String id, String name) onChanged;

  const _RoomTypeDropdown({
    required this.hotelId,
    required this.selectedRoomTypeId,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ApiResponse<List<Map<String, dynamic>>>>(
      future: HotelApiService().getRooms(hotelId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        if (!snapshot.hasData || !snapshot.data!.isSuccess || snapshot.data!.data == null || snapshot.data!.data!.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB), // amber-50
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFFDE68A)), // amber-200
              boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 2, offset: Offset(0, 1))],
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline_rounded, color: Color(0xFF92400E)), // amber-800
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'No Room Types found. You must create a Room Type before adding physical rooms.',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.amber.shade900),
                  ),
                ),
              ],
            ),
          );
        }

        final docs = snapshot.data!.data!;

        return _FieldWrapper(
          label: 'Select Room Type *',
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC), // slate-50
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)), // slate-200
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: selectedRoomTypeId,
                isExpanded: true,
                icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFF94A3B8)),
                hint: const Text(
                  'Choose a Room Type...',
                  style: TextStyle(color: Color(0xFF94A3B8), fontWeight: FontWeight.w600, fontSize: 14),
                ),
                items: docs.map((data) {
                  final id = data['_id'] ?? data['id'] ?? '';
                  final name = data['roomTypeName'] ?? 'Unnamed Room Type';
                  return DropdownMenuItem<String>(
                    value: id,
                    child: Text(
                      name,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                    ),
                  );
                }).toList(),
                onChanged: (id) {
                  if (id == null) return;
                  final data = docs.firstWhere((d) => (d['_id'] ?? d['id']) == id);
                  onChanged(id, data['roomTypeName'] ?? 'Unnamed Room Type');
                },
              ),
            ),
          ),
        );
      },
    );
  }
}