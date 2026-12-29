import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';
import 'package:geolocator/geolocator.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../data/models.dart';
import '../data/rider_repository.dart';
import '../location_reporter.dart';
import 'active_job_view.dart';

class JobsPage extends StatefulWidget {
  const JobsPage({super.key, required this.rider});
  final Rider rider;

  @override
  State<JobsPage> createState() => _JobsPageState();
}

class _JobsPageState extends State<JobsPage> {
  final _alarm = Alarm();
  StreamSubscription<void>? _pushes;
  Set<int> _seenOffers = {};
  bool _switching = false;
  late final _location = LocationReporter(context.read<RiderRepository>().sendLocation);

  @override
  void initState() {
    super.initState();
    // Keep the screen on while waiting for work.
    WakelockPlus.toggle(enable: widget.rider.isOnline).catchError((_) {});
    _pushes = context.read<PushService>().messages.listen((_) {
      if (mounted) context.read<PollBloc<JobsView>>().add(PollRequested());
    });
  }

  @override
  void didUpdateWidget(JobsPage old) {
    super.didUpdateWidget(old);
    if (old.rider.isOnline != widget.rider.isOnline) WakelockPlus.toggle(enable: widget.rider.isOnline).catchError((_) {});
  }

  @override
  void dispose() {
    _pushes?.cancel();
    _alarm.stop();
    _location.stop();
    super.dispose();
  }

  Future<void> _setOnline(bool online) async {
    int? zone = widget.rider.currentZoneId;
    if (online) {
      final zones = widget.rider.zones;
      zone = zones.length == 1
          ? zones.first.id
          : await showModalBottomSheet<int>(
              context: context,
              builder: (c) => SafeArea(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    PushPermissionCard(push: context.read<PushService>(), openSettings: Geolocator.openAppSettings),
                    const ListTile(title: Text('ตอนนี้อยู่โซนไหน')),
                    for (final z in zones) ListTile(leading: const Icon(Icons.place), title: Text(z.name), onTap: () => Navigator.pop(c, z.id)),
                  ],
                ),
              ),
            );
      if (zone == null) return;
    }
    if (!mounted) return;
    setState(() => _switching = true);
    final auth = context.read<AuthBloc<Rider>>();
    try {
      await context.read<RiderRepository>().setOnline(online, zone);
      auth.add(AuthProfileRefreshed());
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _switching = false);
    }
  }

  void _ringForNewOffers(JobsView view) {
    final ids = view.offers.map((o) => o.jobId).toSet();
    // With push on, the notification already makes the sound.
    if (ids.difference(_seenOffers).isNotEmpty && view.current == null && !context.read<PushService>().isAvailable) {
      _alarm.play();
    }
    if (ids.isEmpty) _alarm.stop();
    _seenOffers = ids;
  }

  @override
  Widget build(BuildContext context) {
    final rider = widget.rider;
    final scheme = Theme.of(context).colorScheme;
    return BlocListener<PollBloc<JobsView>, PollState<JobsView>>(
      listener: (context, s) {
        if (s.data case final view?) {
          _ringForNewOffers(view);
          _location.follow(view.current?.id).then((allowed) {
            if (!allowed && context.mounted) showMessage(context, 'เปิดสิทธิ์ตำแหน่ง เพื่อให้ร้านและลูกค้าติดตามการส่งได้');
          });
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: BlocBuilder<PollBloc<JobsView>, PollState<JobsView>>(builder: (context, s) => Text(s.data?.current != null ? 'กำลังส่งงาน' : (rider.isOnline ? 'ออนไลน์ · รอรับงาน' : 'ออฟไลน์'))),
          backgroundColor: rider.isOnline ? scheme.primaryContainer : null,
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Switch(key: const Key('online'), value: rider.isOnline, onChanged: _switching ? null : _setOnline),
            ),
          ],
        ),
        body: PollView<JobsView>(
          builder: (context, view, busy) {
            final current = view.current;
            if (current != null) return ActiveJobView(job: current, busy: busy.contains('step'));
            if (view.offers.isEmpty) {
              return MessageView(
                icon: rider.isOnline ? Icons.radar : Icons.bedtime,
                message: rider.isOnline ? 'ยังไม่มีงานใหม่\nเปิดแจ้งเตือนไว้ จะเรียกทันทีที่มีงาน' : 'เปิดสวิตช์ด้านบนเพื่อเริ่มรับงาน',
              );
            }
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [for (final o in view.offers) OfferCard(offer: o, busy: busy.contains('job-${o.jobId}'))],
            );
          },
        ),
      ),
    );
  }
}

class OfferCard extends StatelessWidget {
  const OfferCard({super.key, required this.offer, required this.busy});
  final Offer offer;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final repo = context.read<RiderRepository>();
    final bloc = context.read<PollBloc<JobsView>>();
    final facts = [if (offer.distanceKm != null) '${offer.distanceKm} กม.', '${offer.itemCount} ชิ้น', if (offer.zoneName != null) offer.zoneName!, timeAgo(offer.sentAt)];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text(offer.storeName, style: theme.textTheme.titleLarge)),
                Text(
                  baht(offer.fee),
                  style: theme.textTheme.headlineMedium?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(facts.join(' · '), style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.place, size: 18),
                const SizedBox(width: 6),
                Expanded(child: Text(offer.address)),
              ],
            ),
            const SizedBox(height: 12),
            SwipeButton(label: 'เลื่อนเพื่อรับงาน', busy: busy, onConfirmed: () => bloc.add(PollActionRequested('job-${offer.jobId}', () => repo.claim(offer.jobId)))),
            Center(
              child: TextButton(onPressed: busy ? null : () => bloc.add(PollActionRequested('job-${offer.jobId}', () => repo.decline(offer.jobId))), child: const Text('ไม่รับงานนี้')),
            ),
          ],
        ),
      ),
    );
  }
}
