import 'package:flutter/material.dart';

import '../shared/advisories_view.dart';

class FarmerAdvisoriesScreen extends StatelessWidget {
  const FarmerAdvisoriesScreen({super.key});

  @override
  Widget build(BuildContext context) => const AdvisoriesView(role: 'farmer');
}
