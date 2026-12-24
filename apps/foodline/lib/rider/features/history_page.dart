import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';

import '../data/models.dart';
import '../data/rider_repository.dart';

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => PollBloc<History>(context.read<RiderRepository>().history),
      child: Scaffold(
        appBar: AppBar(title: const Text('รายได้ค่าส่ง')),
        body: PollView<History>(
          builder: (context, h, _) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              Row(
                children: [
                  Expanded(
                    child: _Total(label: 'วันนี้', fee: h.todayFee, jobs: h.todayJobs),
                  ),
                  Expanded(
                    child: _Total(label: '7 วันล่าสุด', fee: h.weekFee, jobs: h.weekJobs),
                  ),
                ],
              ),
              if (h.jobs.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: Text('ยังไม่มีงานที่ส่งสำเร็จ')),
                ),
              for (final j in h.jobs)
                ListTile(
                  title: Text('${j.storeName} · #${j.orderId}'),
                  subtitle: Text('${dayAndClock(j.at)} · ${j.address}', maxLines: 2, overflow: TextOverflow.ellipsis),
                  trailing: Text(baht(j.fee), style: Theme.of(context).textTheme.titleMedium),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({required this.label, required this.fee, required this.jobs});
  final String label;
  final int fee;
  final int jobs;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(label),
            Text(baht(fee), style: t.headlineMedium),
            Text('$jobs งาน', style: t.bodySmall),
          ],
        ),
      ),
    );
  }
}
