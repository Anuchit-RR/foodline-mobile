import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';
import 'package:image_picker/image_picker.dart';

import '../data/store_repository.dart';

Future<T?> openPage<T>(BuildContext context, Widget page) => Navigator.push<T>(context, MaterialPageRoute<T>(builder: (_) => page));

/// A photo that can be replaced or removed; uploads on pick and hands back the URL.
class ImageField extends StatefulWidget {
  const ImageField({super.key, required this.label, required this.url, required this.onChanged});
  final String label;
  final String? url;
  final ValueChanged<String?> onChanged;

  @override
  State<ImageField> createState() => _ImageFieldState();
}

class _ImageFieldState extends State<ImageField> {
  bool _uploading = false;

  Future<void> _pick(ImageSource source) async {
    final repo = context.read<StoreRepository>();
    try {
      final photo = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 85);
      if (photo == null || !mounted) return;
      setState(() => _uploading = true);
      final url = await repo.uploadImage(photo.path);
      if (mounted) widget.onChanged(url);
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } catch (_) {
      if (mounted) showMessage(context, 'เปิดรูปไม่ได้ ตรวจสอบสิทธิ์กล้องและรูปภาพ');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final url = widget.url;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.label, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Container(
            height: 180,
            color: scheme.surfaceContainerHigh,
            alignment: Alignment.center,
            child: _uploading
                ? const CircularProgressIndicator()
                : url == null
                    ? Icon(Icons.image_outlined, size: 48, color: scheme.onSurfaceVariant)
                    : Image.network(url, width: double.infinity, height: 180, fit: BoxFit.cover, errorBuilder: (_, _, _) => const Icon(Icons.broken_image)),
          ),
        ),
        Wrap(
          spacing: 8,
          children: [
            TextButton.icon(onPressed: _uploading ? null : () => _pick(ImageSource.gallery), icon: const Icon(Icons.photo_library), label: const Text('เลือกรูป')),
            TextButton.icon(onPressed: _uploading ? null : () => _pick(ImageSource.camera), icon: const Icon(Icons.photo_camera), label: const Text('ถ่ายรูป')),
            if (url != null) TextButton.icon(onPressed: () => widget.onChanged(null), icon: const Icon(Icons.delete_outline), label: const Text('เอาออก')),
          ],
        ),
      ],
    );
  }
}

/// Bottom-of-form save button that shows progress.
class SaveBar extends StatelessWidget {
  const SaveBar({super.key, required this.saving, required this.onSave, this.label = 'บันทึก'});
  final bool saving;
  final VoidCallback onSave;
  final String label;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(onPressed: saving ? null : onSave, child: Text(saving ? 'กำลังบันทึก...' : label)),
        ),
      );
}
