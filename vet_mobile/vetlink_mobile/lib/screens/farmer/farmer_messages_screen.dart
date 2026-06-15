import 'package:flutter/material.dart';

import '../../widgets/app_drawer.dart';
import '../shared/messaging_screen.dart';

class FarmerMessagesScreen extends StatelessWidget {
  const FarmerMessagesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const RoleMessagesScreen(drawer: AppDrawer());
  }
}
