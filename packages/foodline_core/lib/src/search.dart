/// Type-to-search in the app bar.
library;

import 'dart:async';

import 'package:flutter/material.dart';

/// True when every word typed appears somewhere in [fields].
bool matchesSearch(String query, Iterable<Object?> fields) {
  if (query.trim().isEmpty) return true;
  final text = fields.whereType<Object>().join(' ').toLowerCase();
  return query.trim().toLowerCase().split(RegExp(r'\s+')).every(text.contains);
}

/// An app bar with a magnifier that turns the title into a search box.
class SearchAppBar extends StatefulWidget implements PreferredSizeWidget {
  const SearchAppBar({super.key, required this.title, required this.onSearch, this.actions = const [], this.delay = Duration.zero});
  final Widget title;
  final ValueChanged<String> onSearch;
  final List<Widget> actions;

  /// Wait this long after the last key, for searches that go to the server.
  final Duration delay;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  State<SearchAppBar> createState() => _SearchAppBarState();
}

class _SearchAppBarState extends State<SearchAppBar> {
  final _text = TextEditingController();
  Timer? _timer;
  bool _open = false;

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _changed(String value) {
    _timer?.cancel();
    if (widget.delay == Duration.zero) return widget.onSearch(value.trim());
    _timer = Timer(widget.delay, () => widget.onSearch(value.trim()));
  }

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: _open
          ? TextField(
              key: const Key('search'),
              controller: _text,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: _changed,
              decoration: const InputDecoration(hintText: 'ค้นหา…', isDense: true),
            )
          : widget.title,
      actions: [
        IconButton(
          tooltip: _open ? 'ปิดการค้นหา' : 'ค้นหา',
          icon: Icon(_open ? Icons.close : Icons.search),
          onPressed: () => setState(() {
            _open = !_open;
            if (!_open) {
              _timer?.cancel();
              _text.clear();
              widget.onSearch('');
            }
          }),
        ),
        if (!_open) ...widget.actions,
      ],
    );
  }
}
