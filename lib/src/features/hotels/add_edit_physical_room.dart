// lib/src/features/hotels/screens/add_edit_physical_room.dart
//
// ✅ NEW SCREEN. Creates/edits ONE physical room (e.g. "101") and links it
// to an existing Room Type. Deliberately small — price, images, description
// etc. stay on the Room Type and are never re-entered here.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:guriup/src/features/hotels/model/room_model.dart';
import 'package:guriup/src/features/hotels/models/booking_service.dart';

class AddEditPhysicalRoomScreen extends StatefulWidget {
  final String hotelId;
  final PhysicalRoom? existingRoom; // null = creating a new room

  const AddEditPhysicalRoomScreen({
    super.key,
    required this.hotelId,
    this.existingRoom,
  });

  @override
  State<AddEditPhysicalRoomScreen> createState() =>
      _AddEditPhysicalRoomScreenState();
}

class _AddEditPhysicalRoomScreenState extends State<AddEditPhysicalRoomScreen> {
  final _formKey = GlobalKey<FormState>();
  final _roomNumberController = TextEditingController();
  final _floorController = TextEditingController();
  final _buildingController = TextEditingController();
  final _notesController = TextEditingController();

  String? _selectedRoomTypeId;
  String _selectedRoomTypeName = '';
  String _operationalStatus = 'active';
  String _housekeepingStatus = 'clean';
  bool _isSaving = false;

  bool get _isEditing => widget.existingRoom != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingRoom;
    if (existing != null) {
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
    if (!_formKey.currentState!.validate()) return;
    if (_selectedRoomTypeId == null) {
      _showSnack('Please choose which Room Type this room belongs to.', isError: true);
      return;
    }

    setState(() => _isSaving = true);
    final now = DateTime.now();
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
            updates: room.toFirestore(),
          )
        : await BookingService.createPhysicalRoom(hotelId: widget.hotelId, room: room);

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (result.isSuccess) {
      _showSnack(result.message);
      Navigator.of(context).pop(true);
    } else {
      _showSnack(result.message, isError: true);
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade600 : Colors.green.shade600,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      backgroundColor: colors.surface,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 150,
            pinned: true,
            backgroundColor: colors.primary,
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.only(left: 20, bottom: 16),
              title: Text(
                _isEditing ? 'Edit Room' : 'Add Physical Room',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
              ),
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [colors.primary, colors.primary.withOpacity(0.75)],
                  ),
                ),
                child: Align(
                  alignment: Alignment.bottomRight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 12, bottom: 40),
                    child: Icon(Icons.meeting_room_rounded,
                        size: 90, color: Colors.white.withOpacity(0.18)),
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _SectionLabel(icon: Icons.category_rounded, text: 'Room Type'),
                    const SizedBox(height: 10),
                    _RoomTypeDropdown(
                      hotelId: widget.hotelId,
                      selectedRoomTypeId: _selectedRoomTypeId,
                      onChanged: (id, name) {
                        setState(() {
                          _selectedRoomTypeId = id;
                          _selectedRoomTypeName = name;
                        });
                      },
                    ),
                    const SizedBox(height: 28),
                    const _SectionLabel(icon: Icons.tag_rounded, text: 'Room Identity'),
                    const SizedBox(height: 10),
                    _ModernField(
                      controller: _roomNumberController,
                      label: 'Room Number *',
                      hint: 'e.g. 101',
                      icon: Icons.pin_rounded,
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Room number is required' : null,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _ModernField(
                            controller: _floorController,
                            label: 'Floor',
                            hint: 'e.g. 1',
                            icon: Icons.layers_rounded,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: _ModernField(
                            controller: _buildingController,
                            label: 'Building / Wing',
                            hint: 'e.g. Main',
                            icon: Icons.apartment_rounded,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    const _SectionLabel(icon: Icons.toggle_on_rounded, text: 'Operational Status'),
                    const SizedBox(height: 10),
                    _StatusChips(
                      options: const {
                        'active': 'Active',
                        'out_of_order': 'Out of Order',
                        'out_of_service': 'Out of Service',
                      },
                      selected: _operationalStatus,
                      colorFor: (key) {
                        if (key == 'active') return Colors.green;
                        if (key == 'out_of_order') return Colors.orange;
                        return Colors.red;
                      },
                      onSelect: (key) => setState(() => _operationalStatus = key),
                    ),
                    const SizedBox(height: 24),
                    const _SectionLabel(icon: Icons.cleaning_services_rounded, text: 'Housekeeping'),
                    const SizedBox(height: 10),
                    _StatusChips(
                      options: const {
                        'clean': 'Clean',
                        'dirty': 'Dirty',
                        'inspected': 'Inspected',
                      },
                      selected: _housekeepingStatus,
                      colorFor: (key) {
                        if (key == 'clean') return Colors.teal;
                        if (key == 'dirty') return Colors.brown;
                        return Colors.blue;
                      },
                      onSelect: (key) => setState(() => _housekeepingStatus = key),
                    ),
                    const SizedBox(height: 28),
                    const _SectionLabel(icon: Icons.notes_rounded, text: 'Internal Notes'),
                    const SizedBox(height: 10),
                    _ModernField(
                      controller: _notesController,
                      label: 'Notes (optional)',
                      hint: 'e.g. Near elevator, connecting door to 102...',
                      icon: Icons.sticky_note_2_rounded,
                      maxLines: 3,
                    ),
                    const SizedBox(height: 36),
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: FilledButton.icon(
                        onPressed: _isSaving ? null : _handleSave,
                        style: FilledButton.styleFrom(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        icon: _isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : Icon(_isEditing ? Icons.save_rounded : Icons.add_rounded),
                        label: Text(
                          _isSaving ? 'Saving...' : (_isEditing ? 'Save Changes' : 'Add Room'),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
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
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final IconData icon;
  final String text;
  const _SectionLabel({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 18, color: colors.primary),
        const SizedBox(width: 8),
        Text(text,
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
                color: colors.onSurface.withOpacity(0.7))),
      ],
    );
  }
}

class _ModernField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final int maxLines;
  final String? Function(String?)? validator;

  const _ModernField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    this.maxLines = 1,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fill = theme.brightness == Brightness.dark
        ? Colors.white.withOpacity(0.06)
        : Colors.black.withOpacity(0.035);

    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, color: theme.colorScheme.primary, size: 20),
        filled: true,
        fillColor: fill,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: theme.colorScheme.primary, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
      ),
    );
  }
}

class _StatusChips extends StatelessWidget {
  final Map<String, String> options;
  final String selected;
  final Color Function(String key) colorFor;
  final ValueChanged<String> onSelect;

  const _StatusChips({
    required this.options,
    required this.selected,
    required this.colorFor,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: options.entries.map((entry) {
        final isSelected = entry.key == selected;
        final color = colorFor(entry.key);
        return GestureDetector(
          onTap: () => onSelect(entry.key),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected ? color.withOpacity(0.15) : Colors.grey.withOpacity(0.08),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: isSelected ? color : Colors.transparent, width: 1.4),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isSelected)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Icon(Icons.check_circle_rounded, size: 15, color: color),
                  ),
                Text(entry.value,
                    style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: isSelected ? color : Colors.grey.shade700)),
              ],
            ),
          ),
        );
      }).toList(),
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
    final theme = Theme.of(context);
    final fill = theme.brightness == Brightness.dark
        ? Colors.white.withOpacity(0.06)
        : Colors.black.withOpacity(0.035);

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('hotels')
          .doc(hotelId)
          .collection('rooms')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LinearProgressIndicator();
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.orange.withOpacity(0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.orange.withOpacity(0.3)),
            ),
            child: const Text(
              'No Room Types yet — create a Room Type first, then add physical rooms to it.',
              style: TextStyle(fontSize: 13),
            ),
          );
        }

        final docs = snapshot.data!.docs;

        return Container(
          decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: DropdownButtonHideUnderline(
            child: DropdownButtonFormField<String>(
              value: selectedRoomTypeId,
              isExpanded: true,
              icon: Icon(Icons.expand_more_rounded, color: theme.colorScheme.primary),
              decoration: const InputDecoration(
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: 14),
              ),
              hint: const Text('Choose a Room Type'),
              items: docs.map((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final name = data['roomTypeName'] ?? 'Unnamed Room Type';
                return DropdownMenuItem<String>(
                  value: doc.id,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.bed_rounded, size: 18, color: theme.colorScheme.primary),
                      const SizedBox(width: 10),
                      Flexible(child: Text(name, overflow: TextOverflow.ellipsis)),
                    ],
                  ),
                );
              }).toList(),
              onChanged: (id) {
                if (id == null) return;
                final doc = docs.firstWhere((d) => d.id == id);
                final data = doc.data() as Map<String, dynamic>;
                onChanged(id, data['roomTypeName'] ?? 'Unnamed Room Type');
              },
            ),
          ),
        );
      },
    );
  }
}