import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class EditHotelPage extends StatefulWidget {
  final String hotelId;
  final Map<String, dynamic> initialData;

  const EditHotelPage({
    super.key,
    required this.hotelId,
    required this.initialData,
  });

  @override
  State<EditHotelPage> createState() => _EditHotelPageState();
}

class _EditHotelPageState extends State<EditHotelPage> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _cityController;
  late TextEditingController _ratingController;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    final data = widget.initialData;
    final location = data['location'] as Map<String, dynamic>? ?? {};

    _nameController = TextEditingController(text: data['name'] ?? '');
    _cityController = TextEditingController(text: location['city'] ?? '');
    _ratingController =
        TextEditingController(text: (data['rating'] ?? 0.0).toString());
  }

  @override
  void dispose() {
    _nameController.dispose();
    _cityController.dispose();
    _ratingController.dispose();
    super.dispose();
  }

  Future<void> _updateHotel() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      final double rating = double.tryParse(_ratingController.text) ?? 0.0;
      await FirebaseFirestore.instance
          .collection('hotels')
          .doc(widget.hotelId)
          .update({
        'name': _nameController.text.trim(),
        'location.city': _cityController.text.trim(),
        'rating': rating > 5.0 ? 5.0 : rating, // cap rating at 5
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Hotel updated successfully!'),
          backgroundColor: Colors.green,
        ));
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("Error updating hotel: $e")));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Edit Hotel"),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16.0),
          children: [
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: "Hotel Name"),
              validator: (v) => v!.isEmpty ? "Name is required" : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _cityController,
              decoration: const InputDecoration(labelText: "City"),
              validator: (v) => v!.isEmpty ? "City is required" : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _ratingController,
              decoration:
                  const InputDecoration(labelText: "Rating (0.0 - 5.0)"),
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              validator: (v) {
                if (v!.isEmpty) return "Rating is required";
                final val = double.tryParse(v);
                if (val == null || val < 0 || val > 5) {
                  return "Please enter a valid rating between 0 and 5.";
                }
                return null;
              },
            ),
          ],
        ),
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(16.0),
        child: ElevatedButton(
          onPressed: _isLoading ? null : _updateHotel,
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text("Save Changes"),
        ),
      ),
    );
  }
}
