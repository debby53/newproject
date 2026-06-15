import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/api_client.dart';

class LocationSelection {
  final int locationId;
  final String sectorName;
  final String districtName;

  const LocationSelection({
    required this.locationId,
    required this.sectorName,
    required this.districtName,
  });
}

class LocationSelector extends StatefulWidget {
  const LocationSelector({
    super.key,
    required this.apiClient,
    required this.onChanged,
    this.initialSelection,
  });

  final ApiClient apiClient;
  final ValueChanged<LocationSelection?> onChanged;
  final LocationSelection? initialSelection;

  @override
  State<LocationSelector> createState() => _LocationSelectorState();
}

class _LocationSelectorState extends State<LocationSelector> {
  bool _loading = true;
  String? _error;
  List<LocationNodeDTO> _provinces = <LocationNodeDTO>[];
  List<LocationNodeDTO> _districts = <LocationNodeDTO>[];
  List<LocationNodeDTO> _sectors = <LocationNodeDTO>[];
  bool _loadingDistricts = false;
  bool _loadingSectors = false;

  LocationNodeDTO? _selectedProvince;
  LocationNodeDTO? _selectedDistrict;
  LocationNodeDTO? _selectedSector;

  @override
  void initState() {
    super.initState();
    _loadProvinces();
  }

  Future<void> _loadProvinces() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final provinces = await widget.apiClient.getProvinces();
      if (!mounted) return;
      setState(() {
        _provinces = provinces;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _onProvinceChanged(LocationNodeDTO? province) async {
    setState(() {
      _selectedProvince = province;
      _selectedDistrict = null;
      _selectedSector = null;
      _districts = <LocationNodeDTO>[];
      _sectors = <LocationNodeDTO>[];
      _loadingDistricts = province != null;
      _loadingSectors = false;
      _error = null;
    });
    widget.onChanged(null);
    if (province == null) {
      return;
    }
    try {
      final districts = await widget.apiClient.getDistrictsByProvince(province.id);
      if (!mounted) return;
      setState(() {
        _districts = districts;
        _loadingDistricts = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loadingDistricts = false;
      });
    }
  }

  Future<void> _onDistrictChanged(LocationNodeDTO? district) async {
    setState(() {
      _selectedDistrict = district;
      _selectedSector = null;
      _sectors = <LocationNodeDTO>[];
      _loadingSectors = district != null;
      _error = null;
    });
    widget.onChanged(null);
    if (district == null) {
      return;
    }
    try {
      final sectors = await widget.apiClient.getSectorsByDistrict(district.id);
      if (!mounted) return;
      setState(() {
        _sectors = sectors;
        _loadingSectors = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loadingSectors = false;
      });
    }
  }

  void _onSectorChanged(LocationNodeDTO? sector) {
    setState(() => _selectedSector = sector);
    if (sector == null || _selectedDistrict == null) {
      widget.onChanged(null);
      return;
    }
    widget.onChanged(
      LocationSelection(
        locationId: sector.id,
        sectorName: sector.label,
        districtName: _selectedDistrict!.label,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _provinces.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: LinearProgressIndicator(),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(_error!, style: const TextStyle(color: Colors.red)),
          ),
        DropdownButtonFormField<LocationNodeDTO>(
          initialValue: _selectedProvince,
          decoration: const InputDecoration(
            labelText: 'Province',
            prefixIcon: Icon(Icons.map_outlined),
          ),
          items: _provinces
              .map((p) => DropdownMenuItem<LocationNodeDTO>(value: p, child: Text(p.label)))
              .toList(),
          onChanged: _onProvinceChanged,
          validator: (value) => value == null ? 'Province is required' : null,
        ),
        if (_selectedProvince != null) ...[
          const SizedBox(height: 12),
          if (_loadingDistricts)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: LinearProgressIndicator(),
            ),
          DropdownButtonFormField<LocationNodeDTO>(
            initialValue: _selectedDistrict,
            decoration: const InputDecoration(
              labelText: 'District',
              prefixIcon: Icon(Icons.location_city_outlined),
            ),
            items: _districts
                .map((d) => DropdownMenuItem<LocationNodeDTO>(value: d, child: Text(d.label)))
                .toList(),
            onChanged: _loadingDistricts ? null : _onDistrictChanged,
            validator: (value) => value == null ? 'District is required' : null,
          ),
        ],
        if (_selectedDistrict != null) ...[
          const SizedBox(height: 12),
          if (_loadingSectors)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: LinearProgressIndicator(),
            ),
          DropdownButtonFormField<LocationNodeDTO>(
            initialValue: _selectedSector,
            decoration: const InputDecoration(
              labelText: 'Sector',
              prefixIcon: Icon(Icons.place_outlined),
            ),
            items: _sectors
                .map((s) => DropdownMenuItem<LocationNodeDTO>(value: s, child: Text(s.label)))
                .toList(),
            onChanged: _loadingSectors ? null : _onSectorChanged,
            validator: (value) => value == null ? 'Sector is required' : null,
          ),
        ],
      ],
    );
  }
}
