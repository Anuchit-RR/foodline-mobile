import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';

import '../data/models.dart';
import '../data/rider_repository.dart';
import 'account_page.dart';
import 'history_page.dart';
import 'jobs_page.dart';

class RiderShell extends StatefulWidget {
  const RiderShell({super.key, required this.rider});
  final Rider rider;

  @override
  State<RiderShell> createState() => _RiderShellState();
}

class _RiderShellState extends State<RiderShell> with WidgetsBindingObserver {
  int _tab = 0;
  StreamSubscription<String>? _taps;
  StreamSubscription<void>? _messages;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final push = context.read<PushService>();
    _taps = push.taps.listen((_) {
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
      setState(() => _tab = 0);
      _refreshProfile();
    });
    // Approval / suspension news also arrives as a push.
    _messages = push.messages.listen((_) => _refreshProfile());
  }

  void _refreshProfile() => context.read<AuthBloc<Rider>>().add(AuthProfileRefreshed());

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshProfile();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _taps?.cancel();
    _messages?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rider = widget.rider;
    if (!rider.isActive) return _PendingPage(rider: rider);
    return BlocProvider(
      // Fast while waiting for work; slower when off, in case a job is still running.
      key: ValueKey(rider.isOnline),
      create: (context) => PollBloc<JobsView>(context.read<RiderRepository>().jobs, interval: Duration(seconds: rider.isOnline ? 10 : 30)),
      child: Scaffold(
        body: IndexedStack(
          index: _tab,
          children: [
            JobsPage(rider: rider),
            if (_tab == 1) const HistoryPage() else const SizedBox.shrink(),
            AccountPage(rider: rider),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) {
            setState(() => _tab = i);
            // The account tab shows delivery totals, which move with every job.
            if (i == 2) _refreshProfile();
          },
          destinations: const [
            NavigationDestination(icon: Icon(Icons.delivery_dining), label: 'งาน'),
            NavigationDestination(icon: Icon(Icons.receipt_long), label: 'รายได้'),
            NavigationDestination(icon: Icon(Icons.person), label: 'บัญชี'),
          ],
        ),
      ),
    );
  }
}

class _PendingPage extends StatelessWidget {
  const _PendingPage({required this.rider});
  final Rider rider;

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthBloc<Rider>>();
    final (icon, text) = switch (rider.status) {
      'pending_review' => (Icons.hourglass_top, 'สมัครเรียบร้อย กำลังรอการอนุมัติ'),
      'suspended' => (Icons.pause_circle, 'บัญชีถูกระงับชั่วคราว'),
      _ => (Icons.block, 'บัญชีไม่ผ่านการอนุมัติ'),
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(rider.name),
        actions: [IconButton(tooltip: 'ออกจากระบบ', icon: const Icon(Icons.logout), onPressed: () => auth.add(AuthLogoutRequested()))],
      ),
      body: MessageView(icon: icon, message: rider.suspendedReason == null ? text : '$text\n${rider.suspendedReason}', onRetry: () => auth.add(AuthProfileRefreshed())),
    );
  }
}
