import 'package:flutter/material.dart';

/// Lets the sign-in screens go back to the "who are you" choice. Absent when a role is run on its own (tests).
class RoleScope extends InheritedWidget {
  const RoleScope({super.key, required this.change, required super.child});
  final VoidCallback change;

  static RoleScope? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<RoleScope>();

  @override
  bool updateShouldNotify(RoleScope oldWidget) => false;
}

class ChangeRoleButton extends StatelessWidget {
  const ChangeRoleButton({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = RoleScope.maybeOf(context);
    if (scope == null) return const SizedBox.shrink();
    return TextButton.icon(onPressed: scope.change, icon: const Icon(Icons.swap_horiz), label: const Text('ไม่ใช่ประเภทนี้? เปลี่ยนผู้ใช้งาน'));
  }
}
