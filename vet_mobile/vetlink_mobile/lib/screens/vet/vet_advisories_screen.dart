import 'package:flutter/material.dart';

import '../shared/advisories_view.dart';

class VetAdvisoriesScreen extends StatelessWidget {
  const VetAdvisoriesScreen({super.key});

  @override
  Widget build(BuildContext context) => const AdvisoriesView(role: 'veterinarian');
}
