import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../auth/data/profile_repository.dart';
import '../../auth/models/delivery_address.dart';
import '../../onboarding/data/places_repository.dart';
import 'profile_refresh.dart';

/// `/profile/addresses/new` and `/profile/addresses/:id/edit` — add or
/// edit a delivery address. The map point is found by geocoding what was
/// typed (as the onboarding screen does when its map isn't used). The
/// backend checks we deliver there and refuses otherwise.
class AddressFormScreen extends StatefulWidget {
  const AddressFormScreen({super.key, this.existing});

  /// Null to add a new address.
  final DeliveryAddress? existing;

  @override
  State<AddressFormScreen> createState() => _AddressFormScreenState();
}

class _AddressFormScreenState extends State<AddressFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _line1;
  late final TextEditingController _line2;
  late final TextEditingController _landmark;
  late final TextEditingController _city;
  late final TextEditingController _state;
  late final TextEditingController _pincode;
  bool _makeDefault = false;
  bool _saving = false;
  String? _error;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final a = widget.existing;
    _line1 = TextEditingController(
      text: a != null && a.lines.isNotEmpty ? a.lines[0] : '',
    );
    _line2 = TextEditingController(
      text: a != null && a.lines.length > 1
          ? a.lines.sublist(1).join(', ')
          : '',
    );
    _landmark = TextEditingController(text: a?.landmark ?? '');
    _city = TextEditingController(text: a?.city ?? '');
    _state = TextEditingController(text: a?.state ?? '');
    _pincode = TextEditingController(text: a?.pincode ?? '');
  }

  @override
  void dispose() {
    for (final c in [_line1, _line2, _landmark, _city, _state, _pincode]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Where the address is on the map. An edit that doesn't change the
  /// pincode keeps the saved point if geocoding fails; otherwise a failed
  /// lookup is an error (we can't check delivery without a location).
  Future<({double lat, double lng})?> _locate() async {
    final typed = [
      _line1.text,
      _line2.text,
      _city.text,
      _state.text,
      _pincode.text,
    ].map((s) => s.trim()).where((s) => s.isNotEmpty).join(', ');
    try {
      final geocoded = await context.read<PlacesRepository>().geocodeAddress(
        typed,
      );
      return (lat: geocoded.lat, lng: geocoded.lng);
    } catch (_) {
      final existing = widget.existing;
      if (existing != null && existing.pincode == _pincode.text.trim()) {
        return (lat: existing.lat, lng: existing.lng);
      }
      return null;
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final repo = context.read<ProfileRepository>();
    try {
      final point = await _locate();
      if (point == null) {
        setState(
          () => _error = "Couldn't find this address on the map. Check the pincode and try again.",
        );
        return;
      }
      final input = AddressInput(
        lines: [
          _line1.text.trim(),
          if (_line2.text.trim().isNotEmpty) _line2.text.trim(),
        ],
        landmark: _landmark.text.trim().isEmpty ? null : _landmark.text.trim(),
        city: _city.text.trim(),
        state: _state.text.trim(),
        pincode: _pincode.text.trim(),
        lat: point.lat,
        lng: point.lng,
      );
      if (_isEdit) {
        await repo.updateAddress(widget.existing!.id, input);
      } else {
        await repo.addAddress(input, makeDefault: _makeDefault);
      }
      if (!mounted) return;
      refreshSignedInProfile(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_isEdit ? 'Address updated' : 'Address added')),
      );
      context.pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Something went wrong. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _required(String? v, String what) =>
      (v ?? '').trim().isEmpty ? 'Enter $what' : null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit Address' : 'Add Address')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextFormField(
              key: const Key('addressForm.line1'),
              controller: _line1,
              decoration: const InputDecoration(
                labelText: 'House / Flat / Block No.',
              ),
              validator: (v) => _required(v, 'the house / flat'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('addressForm.line2'),
              controller: _line2,
              decoration: const InputDecoration(
                labelText: 'Street / Area (optional)',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('addressForm.landmark'),
              controller: _landmark,
              decoration: const InputDecoration(
                labelText: 'Landmark (optional)',
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    key: const Key('addressForm.city'),
                    controller: _city,
                    decoration: const InputDecoration(labelText: 'City'),
                    validator: (v) => _required(v, 'a city'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    key: const Key('addressForm.state'),
                    controller: _state,
                    decoration: const InputDecoration(labelText: 'State'),
                    validator: (v) => _required(v, 'a state'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('addressForm.pincode'),
              controller: _pincode,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(
                labelText: 'Pincode',
                counterText: '',
              ),
              validator: (v) => RegExp(r'^\d{6}$').hasMatch((v ?? '').trim())
                  ? null
                  : 'Enter a 6-digit pincode',
            ),
            if (!_isEdit)
              CheckboxListTile(
                key: const Key('addressForm.makeDefault'),
                contentPadding: EdgeInsets.zero,
                value: _makeDefault,
                onChanged: (v) => setState(() => _makeDefault = v ?? false),
                title: const Text('Make this my default delivery address'),
              ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              key: const Key('addressForm.save'),
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(_isEdit ? 'Save Address' : 'Add Address'),
            ),
          ],
        ),
      ),
    );
  }
}
