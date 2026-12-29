import 'package:flutter/material.dart';

typedef Section = (bool allowed, IconData icon, String label, Widget Function() page);

/// Related screens behind one menu entry, switched at the bottom. Each screen keeps its own title bar and actions.
class SectionsPage extends StatefulWidget {
  const SectionsPage({super.key, required this.sections});
  final List<Section> sections;

  @override
  State<SectionsPage> createState() => _SectionsPageState();
}

class _SectionsPageState extends State<SectionsPage> {
  late final _sections = [
    for (final s in widget.sections)
      if (s.$1) s,
  ];
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final page = KeyedSubtree(key: ValueKey(_index), child: _sections[_index].$4());
    if (_sections.length < 2) return page;
    return Scaffold(
      body: page,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [for (final s in _sections) NavigationDestination(icon: Icon(s.$2), label: s.$3)],
      ),
    );
  }
}
