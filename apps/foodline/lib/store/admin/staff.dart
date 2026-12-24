import 'package:flutter/material.dart';
import 'package:foodline_core/foodline_core.dart';

import 'kit.dart';

String _person(Json row) {
  final employee = asJson(row['employee']);
  final admin = asJson(row['admin']);
  return asStringOrNull(employee['displayName']) ?? asStringOrNull(admin['displayName']) ?? asStringOrNull(admin['email']) ?? '-';
}

String _time(Object? iso) => asDate(iso) == null ? '…' : clock(asDate(iso)!);

Future<List<Json>> _employees(ApiClient api, int shopId) => getList(api, '/api/employees', query: {'storeId': shopId});

F _who(List<Json> employees) => F(
  'employeeId',
  'พนักงาน',
  type: FType.choice,
  required: true,
  options: [
    for (final e in employees)
      if (e['status'] != 'inactive') (asInt(e['id']), asString(e['displayName'])),
  ],
);

class EmployeesPage extends StatelessWidget {
  const EmployeesPage({super.key, required this.shopId});
  final int shopId;

  List<F> _fields({required bool isNew}) => [
    const F('displayName', 'ชื่อ', required: true),
    const F('phone', 'เบอร์โทร'),
    const F('jobTitle', 'ตำแหน่ง'),
    F('pin', isNew ? 'PIN ลงเวลา (4-6 หลัก)' : 'PIN ใหม่ (เว้นว่าง = คงเดิม)', type: FType.password, required: isNew),
    const F('wageType', 'ค่าจ้างแบบ', type: FType.choice, options: [(null, 'ไม่ระบุ'), ('hourly', 'รายชั่วโมง'), ('monthly', 'รายเดือน')]),
    const F('wageRate', 'อัตราค่าจ้าง (บาท)', type: FType.decimal),
    if (!isNew) const F('status', 'สถานะ', type: FType.choice, required: true, options: [('active', 'ทำงานอยู่'), ('inactive', 'ปิดใช้งาน')]),
  ];

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    return DataPage<List<Json>>(
      title: 'พนักงาน',
      load: () => _employees(api, shopId),
      addLabel: 'เพิ่มพนักงาน',
      onAdd: (context, list, _) => list.form(context, title: 'เพิ่มพนักงาน', fields: _fields(isNew: true), onSubmit: (v) async => api.post('/api/employees', {...v, 'storeId': shopId})),
      children: (context, people, list) => [
        if (people.isEmpty) const Empty('ยังไม่มีพนักงาน'),
        for (final e in people)
          Row2(
            leading: const IconBadge(Icons.badge),
            title: asString(e['displayName']),
            pill: e['status'] == 'inactive' ? 'ปิดใช้งาน' : null,
            subtitle: [
              asStringOrNull(e['jobTitle']),
              asStringOrNull(e['phone']),
              if (e['wageRate'] != null) '${e['wageRate']} ${e['wageType'] == 'monthly' ? 'บาท/เดือน' : 'บาท/ชม.'}',
            ].whereType<String>().join(' · '),
            onTap: () => list.form(
              context,
              title: 'แก้ไขพนักงาน',
              fields: _fields(isNew: false),
              initial: e,
              onSubmit: (v) async {
                await api.patch('/api/employees/${e['id']}', {...v}..removeWhere((k, value) => k == 'pin' && value == null));
              },
            ),
            trailing: IconButton(
              tooltip: 'ลบพนักงาน',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => list.confirmRun(
                context,
                'emp-${e['id']}',
                () async => api.delete('/api/employees/${e['id']}'),
                title: 'ลบ ${e['displayName']}?',
                body: 'ถ้ามีประวัติการทำงาน ระบบจะปิดใช้งานแทนการลบ',
                ok: 'ลบ',
              ),
            ),
          ),
      ],
    );
  }
}

/// Punch records for a chosen period, with approvals and corrections.
class TimeRecordsPage extends StatefulWidget {
  const TimeRecordsPage({super.key, required this.shopId});
  final int shopId;

  @override
  State<TimeRecordsPage> createState() => _TimeRecordsPageState();
}

class _TimeRecordsPageState extends State<TimeRecordsPage> {
  late DateTime _from = DateTime.now().subtract(const Duration(days: 7));
  late DateTime _to = DateTime.now();

  Future<void> _pick() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: DateTimeRange(start: _from, end: _to),
    );
    if (range != null) {
      setState(() {
        _from = range.start;
        _to = range.end;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    const page = 30;
    return PagedPage<Json>(
      key: ValueKey('${isoDay(_from)}${isoDay(_to)}'),
      title: 'เวลา ${thaiDate(isoDay(_from)).substring(0, 5)} – ${thaiDate(isoDay(_to)).substring(0, 5)}',
      load: (before, _) async {
        final records = await getList(api, '/api/attendance', query: {'storeId': widget.shopId, 'from': isoDay(_from), 'to': isoDay(_to), 'limit': page, 'before': ?before});
        return (items: records, next: records.length < page ? null : asInt(records.last['id']));
      },
      matches: (r, q) => matchesSearch(q, [_person(r), thaiDate(r['clockInAt']), asStringOrNull(r['note'])]),
      empty: const Empty('ไม่มีบันทึกในช่วงนี้'),
      actions: (context, list) => [IconButton(tooltip: 'เลือกช่วงวันที่', icon: const Icon(Icons.date_range), onPressed: _pick)],
      itemBuilder: (context, r, list) => _record(context, api, list, r),
    );
  }

  Widget _record(BuildContext context, ApiClient api, ListActions list, Json r) {
    final asking = r['requestedAt'] != null;
    final newEntry = asking && r['pendingClockInAt'] == null && r['approvedAt'] == null;
    final canApprove = r['status'] != 'open' && r['approvedAt'] == null;
    final path = '/api/attendance/${r['id']}';
    void patch(Json body) => list.run(path, () async => api.patch(path, body));
    return Row2(
      title: _person(r),
      pill: asking ? 'รออนุมัติคำขอ' : (asBool(r['isLate']) ? 'มาสาย' : (r['approvedAt'] != null ? 'อนุมัติแล้ว' : null)),
      pillColor: asking || asBool(r['isLate']) ? Brand.of(context).warning : Brand.of(context).success,
      subtitle: [
        '${thaiDate(r['clockInAt'])}  ${_time(r['clockInAt'])} – ${_time(r['clockOutAt'])}',
        if (r['pendingClockInAt'] != null) 'ขอแก้เป็น ${_time(r['pendingClockInAt'])} – ${_time(r['pendingClockOutAt'])}',
        asStringOrNull(r['pendingNote']) ?? asStringOrNull(r['note']),
      ].whereType<String>().join('\n'),
      trailing: PopupMenuButton<String>(
        onSelected: (action) {
          switch (action) {
            case 'approve':
              patch({'approve': true});
            case 'yes':
              patch(newEntry ? {'approveNewEntry': true} : {'approveRequest': true});
            case 'no':
              patch(newEntry ? {'rejectNewEntry': true} : {'rejectRequest': true});
            case 'edit':
              list.form(
                context,
                title: 'แก้เวลาของ ${_person(r)}',
                initial: r,
                fields: const [
                  F('clockInAt', 'เวลาเข้า', type: FType.dateTime, required: true),
                  F('clockOutAt', 'เวลาออก', type: FType.dateTime),
                  F('note', 'หมายเหตุ'),
                  F('editNote', 'เหตุผลที่แก้', required: true),
                ],
                onSubmit: (v) async => api.patch(path, {...v}..removeWhere((k, value) => k == 'clockOutAt' && value == null)),
              );
            case 'delete':
              list.confirmRun(context, path, () async => api.delete(path), title: 'ลบบันทึกเวลานี้?', ok: 'ลบ');
          }
        },
        itemBuilder: (_) => [
          if (asking) const PopupMenuItem(value: 'yes', child: Text('อนุมัติคำขอ')),
          if (asking) const PopupMenuItem(value: 'no', child: Text('ปฏิเสธคำขอ')),
          if (!asking && canApprove) const PopupMenuItem(value: 'approve', child: Text('อนุมัติ')),
          const PopupMenuItem(value: 'edit', child: Text('แก้เวลา')),
          const PopupMenuItem(value: 'delete', child: Text('ลบ')),
        ],
      ),
    );
  }
}

/// Monthly hours, lateness, leave and estimated pay.
class TimeSummaryPage extends StatefulWidget {
  const TimeSummaryPage({super.key, required this.shopId});
  final int shopId;

  @override
  State<TimeSummaryPage> createState() => _TimeSummaryPageState();
}

class _TimeSummaryPageState extends State<TimeSummaryPage> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  String get _key => '${_month.year}-${_month.month.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    return DataPage<List<Json>>(
      key: ValueKey(_key),
      title: 'สรุปเวลา $_key',
      load: () => getList(api, '/api/attendance/summary', query: {'storeId': widget.shopId, 'month': _key}),
      actions: (context, list) => [
        IconButton(tooltip: 'เดือนก่อน', icon: const Icon(Icons.chevron_left), onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1))),
        IconButton(tooltip: 'เดือนถัดไป', icon: const Icon(Icons.chevron_right), onPressed: () => setState(() => _month = DateTime(_month.year, _month.month + 1))),
      ],
      children: (context, people, list) => [
        if (people.isEmpty) const Empty('ไม่มีข้อมูลเดือนนี้'),
        for (final p in people)
          Row2(
            title: asStringOrNull(p['displayName']) ?? asStringOrNull(p['name']) ?? '-',
            subtitle: [
              'ทำงาน ${(asInt(p['totalMinutes']) / 60).toStringAsFixed(1)} ชม.',
              if (p['lateCount'] != null) 'สาย ${asInt(p['lateCount'])} ครั้ง',
              'ลา ${asInt(p['leaveTotal'])} วัน',
              if (p['estimatedPayout'] != null) 'ค่าจ้างประมาณ ${baht(asInt(p['estimatedPayout']))}',
            ].join(' · '),
          ),
      ],
    );
  }
}

const _days = [(1, 'จ.'), (2, 'อ.'), (3, 'พ.'), (4, 'พฤ.'), (5, 'ศ.'), (6, 'ส.'), (0, 'อา.')];

class ShiftsPage extends StatelessWidget {
  const ShiftsPage({super.key, required this.shopId});
  final int shopId;

  static const _times = [F('startTime', 'เริ่มงาน', type: FType.time, required: true), F('endTime', 'เลิกงาน', type: FType.time, required: true), F('note', 'หมายเหตุ')];

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    final today = isoDay(DateTime.now());
    return DataPage<({List<Json> shifts, List<Json> repeats, List<Json> people})>(
      title: 'กะทำงาน',
      load: () async => (
        shifts: await getList(api, '/api/shifts', query: {'storeId': shopId, 'from': today, 'to': isoDay(DateTime.now().add(const Duration(days: 14)))}),
        repeats: await getList(api, '/api/recurring-shifts', query: {'storeId': shopId}),
        people: await _employees(api, shopId),
      ),
      addLabel: 'เพิ่มกะ',
      onAdd: (context, list, data) => list.form(
        context,
        title: 'เพิ่มกะ',
        fields: [
          _who(data?.people ?? const []),
          const F('shiftDate', 'วันที่', type: FType.date, required: true),
          ..._times,
        ],
        onSubmit: (v) async => api.post('/api/shifts', {...v, 'storeId': shopId}),
      ),
      children: (context, data, list) => [
        SectionTitle(
          'กะประจำทุกสัปดาห์',
          trailing: TextButton(
            onPressed: () => list.form(
              context,
              title: 'เพิ่มกะประจำ',
              fields: [
                _who(data.people),
                const F('daysOfWeek', 'วัน', type: FType.multi, required: true, options: _days),
                ..._times,
              ],
              onSubmit: (v) async => api.post('/api/recurring-shifts', {...v, 'storeId': shopId}),
            ),
            child: const Text('เพิ่มกะประจำ'),
          ),
        ),
        for (final r in data.repeats)
          Row2(
            title: _person(r),
            pill: asBool(r['isActive'], true) ? null : 'หยุดใช้',
            subtitle:
                '${[for (final d in _days)
                  if ((r['daysOfWeek'] as List? ?? const []).contains(d.$1)) d.$2].join(' ')}  ${r['startTime']} – ${r['endTime']}',
            onTap: () => list.form(
              context,
              title: 'แก้ไขกะประจำ',
              fields: const [
                F('daysOfWeek', 'วัน', type: FType.multi, required: true, options: _days),
                ..._times,
                F('isActive', 'ใช้งาน', type: FType.toggle),
              ],
              initial: r,
              onSubmit: (v) async => api.patch('/api/recurring-shifts/${r['id']}', v),
            ),
            trailing: IconButton(
              tooltip: 'ลบกะประจำ',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => list.confirmRun(context, 'repeat-${r['id']}', () async => api.delete('/api/recurring-shifts/${r['id']}'), title: 'ลบกะประจำนี้?', ok: 'ลบ'),
            ),
          ),
        const SectionTitle('14 วันข้างหน้า'),
        if (data.shifts.isEmpty) const Empty('ยังไม่มีกะ'),
        for (final s in data.shifts)
          Row2(
            title: _person(s),
            subtitle: '${thaiDate(s['shiftDate'])}  ${s['startTime']} – ${s['endTime']}${s['note'] == null ? '' : ' · ${s['note']}'}',
            onTap: () => list.form(context, title: 'แก้ไขกะ', fields: _times, initial: s, onSubmit: (v) async => api.patch('/api/shifts/${s['id']}', v)),
            trailing: IconButton(
              tooltip: 'ลบกะ',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => list.confirmRun(context, 'shift-${s['id']}', () async => api.delete('/api/shifts/${s['id']}'), title: 'ลบกะนี้?', ok: 'ลบ'),
            ),
          ),
      ],
    );
  }
}

const _leaveTypes = [('sick', 'ลาป่วย'), ('personal', 'ลากิจ'), ('vacation', 'พักร้อน'), ('other', 'อื่นๆ')];

class LeavesPage extends StatelessWidget {
  const LeavesPage({super.key, required this.shopId});
  final int shopId;

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    return DataPage<({List<Json> leaves, List<Json> people})>(
      title: 'วันลา',
      load: () async => (leaves: await getList(api, '/api/leaves', query: {'storeId': shopId}), people: await _employees(api, shopId)),
      addLabel: 'บันทึกวันลา',
      onAdd: (context, list, data) => list.form(
        context,
        title: 'บันทึกวันลา',
        fields: [
          _who(data?.people ?? const []),
          const F('leaveType', 'ประเภท', type: FType.choice, required: true, initial: 'sick', options: _leaveTypes),
          const F('startDate', 'ตั้งแต่', type: FType.date, required: true),
          const F('endDate', 'ถึง', type: FType.date, required: true),
          const F('reason', 'เหตุผล'),
        ],
        onSubmit: (v) async => api.post('/api/leaves', {...v, 'storeId': shopId}),
      ),
      children: (context, data, list) => [
        if (data.leaves.isEmpty) const Empty('ยังไม่มีการลา'),
        for (final l in data.leaves)
          Row2(
            title: _person(l),
            pill: switch (l['status']) {
              'pending' => 'รออนุมัติ',
              'rejected' => 'ไม่อนุมัติ',
              _ => null,
            },
            pillColor: Brand.of(context).warning,
            subtitle: [
              '${_leaveTypes.where((t) => t.$1 == l['leaveType']).map((t) => t.$2).firstOrNull ?? l['leaveType']} ${thaiDate(l['startDate'])} – ${thaiDate(l['endDate'])}',
              asStringOrNull(l['reason']),
            ].whereType<String>().join('\n'),
            trailing: PopupMenuButton<String>(
              onSelected: (action) {
                final path = '/api/leaves/${l['id']}';
                if (action == 'delete') {
                  list.confirmRun(context, path, () async => api.delete(path), title: 'ลบรายการลานี้?', ok: 'ลบ');
                } else {
                  list.run(path, () async => api.patch(path, {action: true}));
                }
              },
              itemBuilder: (_) => [
                if (l['status'] == 'pending') const PopupMenuItem(value: 'approve', child: Text('อนุมัติ')),
                if (l['status'] == 'pending') const PopupMenuItem(value: 'reject', child: Text('ไม่อนุมัติ')),
                const PopupMenuItem(value: 'delete', child: Text('ลบ')),
              ],
            ),
          ),
      ],
    );
  }
}

const _scores = [('punctualityScore', 'ตรงต่อเวลา'), ('qualityScore', 'คุณภาพงาน'), ('responsibilityScore', 'ความรับผิดชอบ'), ('teamworkScore', 'ทำงานเป็นทีม'), ('attitudeScore', 'ทัศนคติ')];

/// The server lists evaluations per person, so pick a person first.
class EvaluationsPage extends StatelessWidget {
  const EvaluationsPage({super.key, required this.shopId});
  final int shopId;

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    return DataPage<List<Json>>(
      title: 'ประเมินผลงาน',
      load: () => _employees(api, shopId),
      children: (context, people, list) => [
        if (people.isEmpty) const Empty('เพิ่มพนักงานก่อน จึงจะประเมินได้'),
        for (final e in people)
          Row2(
            leading: const IconBadge(Icons.grade),
            title: asString(e['displayName']),
            subtitle: asStringOrNull(e['jobTitle']),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => openPage<void>(context, PersonEvaluationsPage(shopId: shopId, employee: e)),
          ),
      ],
    );
  }
}

class PersonEvaluationsPage extends StatelessWidget {
  const PersonEvaluationsPage({super.key, required this.shopId, required this.employee});
  final int shopId;
  final Json employee;

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    final now = DateTime.now();
    final id = asInt(employee['id']);
    return DataPage<List<Json>>(
      title: 'ผลงานของ ${asString(employee['displayName'])}',
      load: () => getList(api, '/api/performance-reviews', query: {'storeId': shopId, 'employeeId': id}),
      addLabel: 'ประเมิน',
      onAdd: (context, list, _) => list.form(
        context,
        title: 'ประเมิน ${asString(employee['displayName'])}',
        fields: [
          F('period', 'เดือน (ปปปป-ดด)', required: true, initial: '${now.year}-${now.month.toString().padLeft(2, '0')}'),
          for (final s in _scores) F(s.$1, '${s.$2} (1-5)', type: FType.choice, required: true, options: [for (var i = 1; i <= 5; i++) (i, '$i')]),
          const F('comment', 'ความเห็น', type: FType.multiline),
        ],
        onSubmit: (v) async => api.post('/api/performance-reviews', {...v, 'storeId': shopId, 'employeeId': id}),
      ),
      children: (context, reviews, list) => [
        if (reviews.isEmpty) const Empty('ยังไม่มีการประเมิน'),
        for (final r in reviews)
          Row2(
            title: asString(r['period']),
            subtitle: ['เฉลี่ย ${(_scores.fold<int>(0, (n, s) => n + asInt(r[s.$1])) / _scores.length).toStringAsFixed(1)} / 5', asStringOrNull(r['comment'])].whereType<String>().join('\n'),
          ),
      ],
    );
  }
}
