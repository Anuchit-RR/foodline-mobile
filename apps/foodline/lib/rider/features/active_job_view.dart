import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';
import 'package:image_picker/image_picker.dart';

import '../../chat_page.dart';
import '../data/models.dart';
import '../data/rider_repository.dart';

class ActiveJobView extends StatefulWidget {
  const ActiveJobView({super.key, required this.job, required this.busy});
  final ActiveJob job;
  final bool busy;

  @override
  State<ActiveJobView> createState() => _ActiveJobViewState();
}

class _ActiveJobViewState extends State<ActiveJobView> {
  /// Items ticked off at the counter, so nothing is left behind.
  final _checked = <int>{};
  bool _uploading = false;

  Future<void> _photo() async {
    final repo = context.read<RiderRepository>();
    final bloc = context.read<PollBloc<JobsView>>();
    final photo = await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 1280, imageQuality: 70);
    if (photo == null || !mounted) return;
    setState(() => _uploading = true);
    try {
      await repo.addProof(widget.job.id, photo.path);
      bloc.add(PollRequested());
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  void didUpdateWidget(ActiveJobView old) {
    super.didUpdateWidget(old);
    if (old.job.id != widget.job.id) _checked.clear();
  }

  bool get _mustCheck => widget.job.step == JobStep.atStore && _checked.length < widget.job.items.length;

  void _advance() {
    final job = widget.job;
    final repo = context.read<RiderRepository>();
    if (_mustCheck) return;
    context.read<PollBloc<JobsView>>().add(
      PollActionRequested('step', () async {
        await repo.progress(job.id, job.step.action);
      }, success: job.step == JobStep.pickedUp ? 'ส่งสำเร็จ รับค่าส่ง ${baht(job.fee)}' : null),
    );
  }

  @override
  Widget build(BuildContext context) {
    final job = widget.job;
    final theme = Theme.of(context);
    final api = context.read<RiderRepository>().api;
    final toCustomer = job.step == JobStep.pickedUp;
    return Column(
      children: [
        LinearProgressIndicator(value: (job.step.index + 1) / (JobStep.values.length + 1), minHeight: 6),
        Expanded(
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Row(
                  children: [
                    Expanded(child: Text(job.step.title, style: theme.textTheme.titleLarge)),
                    Text(baht(job.fee), style: theme.textTheme.titleLarge?.copyWith(color: theme.colorScheme.primary)),
                  ],
                ),
              ),
              _Place(
                icon: Icons.storefront,
                title: job.storeName,
                subtitle: job.storeAddress,
                highlighted: !toCustomer,
                onNavigate: () => navigateTo(lat: job.storeLat, lng: job.storeLng, address: job.storeAddress ?? job.storeName),
              ),
              _Place(
                icon: Icons.home,
                title: job.customerName ?? 'ลูกค้า',
                subtitle: job.address,
                highlighted: toCustomer,
                onCall: job.customerPhone == null ? null : () => callPhone(job.customerPhone!),
                onNavigate: () => navigateTo(lat: job.lat, lng: job.lng, address: job.address),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.chat),
                      label: const Text('แชทกับร้านและลูกค้า'),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => ChatPage(title: 'ออเดอร์ #${job.orderId}', me: 'rider', api: api, path: '/api/rider-app/jobs/${job.id}/messages'),
                        ),
                      ),
                    ),
                    if (toCustomer)
                      OutlinedButton.icon(
                        icon: Icon(job.hasProof ? Icons.check_circle : Icons.photo_camera),
                        label: Text(job.hasProof ? 'แนบรูปแล้ว' : (_uploading ? 'กำลังอัปโหลด…' : 'ถ่ายรูปยืนยันการส่ง')),
                        onPressed: job.hasProof || _uploading ? null : _photo,
                      ),
                  ],
                ),
              ),
              Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: Text('ออเดอร์ #${job.orderId} · ${baht(job.total)}', style: theme.textTheme.titleMedium),
                    ),
                    for (final (i, item) in job.items.indexed)
                      job.step == JobStep.atStore
                          ? CheckboxListTile(
                              value: _checked.contains(i),
                              onChanged: (v) => setState(() => v == true ? _checked.add(i) : _checked.remove(i)),
                              title: Text('${item.qty} × ${item.name}'),
                              subtitle: item.remark == null ? null : Text(item.remark!),
                            )
                          : ListTile(dense: true, title: Text('${item.qty} × ${item.name}'), subtitle: item.remark == null ? null : Text(item.remark!)),
                    if (job.remark != null) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: Text('หมายเหตุ: ${job.remark}')),
                  ],
                ),
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(12),
            // Said on the button itself: a pop-up message would cover it.
            child: SwipeButton(
              key: ValueKey(job.step),
              label: _mustCheck ? 'ติ๊กตรวจอาหารให้ครบก่อน (${_checked.length}/${job.items.length})' : job.step.swipeLabel,
              color: _mustCheck ? theme.colorScheme.outline : null,
              busy: widget.busy,
              onConfirmed: _advance,
            ),
          ),
        ),
      ],
    );
  }
}

class _Place extends StatelessWidget {
  const _Place({required this.icon, required this.title, this.subtitle, required this.highlighted, this.onCall, required this.onNavigate});
  final IconData icon;
  final String title;
  final String? subtitle;
  final bool highlighted;
  final VoidCallback? onCall;
  final VoidCallback onNavigate;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: highlighted ? Theme.of(context).colorScheme.primaryContainer : null,
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
        leading: Icon(icon),
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle!),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (onCall != null) IconButton.filledTonal(tooltip: 'โทร', onPressed: onCall, icon: const Icon(Icons.call)),
            IconButton.filled(tooltip: 'นำทาง', color: Theme.of(context).colorScheme.onPrimary, onPressed: onNavigate, icon: const Icon(Icons.navigation)),
          ],
        ),
      ),
    );
  }
}
