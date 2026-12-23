import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/storage_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../l10n/l10n_context.dart';
import '../../../../shared/models/content_model.dart';
import '../../../../shared/widgets/attachment_list.dart';
import '../../../../shared/widgets/offline_banner.dart';
import '../../../content/providers/content_providers.dart';

/// Today's date in India as YYYY-MM-DD (homework due dates are India dates).
String todayIstString() => DateTime.now()
    .toUtc()
    .add(const Duration(hours: 5, minutes: 30))
    .toIso8601String()
    .split('T')
    .first;

/// Status + upload/undo controls under one homework card. Uploading marks the
/// homework done straight away; the database flags it Late after the due date.
class HomeworkSubmitSection extends ConsumerStatefulWidget {
  const HomeworkSubmitSection({
    super.key,
    required this.homework,
    required this.studentId,
    required this.submission,
  });

  final HomeworkModel homework;
  final String studentId;
  final HomeworkSubmissionModel? submission;

  @override
  ConsumerState<HomeworkSubmitSection> createState() =>
      _HomeworkSubmitSectionState();
}

class _HomeworkSubmitSectionState extends ConsumerState<HomeworkSubmitSection> {
  bool _busy = false;

  bool get _pastDue => todayIstString().compareTo(widget.homework.dueDate) > 0;

  void _refresh() => ref.invalidate(mySubmissionsProvider(widget.studentId));

  Future<void> _upload() async {
    if (!guardOnline(context, ref)) return;
    final result = await showDialog<_SubmitResult>(
      context: context,
      builder: (_) => const _SubmitDialog(),
    );
    if (result == null || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref.read(contentRepositoryProvider).submitHomework(
            homeworkId: widget.homework.id,
            studentId: widget.studentId,
            note: result.note,
            files: result.files,
          );
      _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.hwSubmitted),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.hwSubmitFailed(friendlyError(e)))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _undo(HomeworkSubmissionModel s) async {
    if (!guardOnline(context, ref)) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(ctx.l10n.hwUndoConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(ctx.l10n.hwCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.l10n.hwRemove),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref.read(contentRepositoryProvider).undoSubmission(s);
      _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.hwUndone)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.submission;
    final l10n = context.l10n;

    final Widget status;
    if (s != null) {
      final when = DateFormat('d MMM, h:mm a')
          .format(DateTime.parse(s.submittedAt).toLocal());
      status = Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _chip(Icons.check_circle, l10n.hwDone, Colors.green),
          if (s.isLate) _chip(Icons.schedule, l10n.hwLate, Colors.orange),
          Text(
            l10n.hwSubmittedOn(when),
            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
          ),
        ],
      );
    } else if (_pastDue) {
      status = _chip(Icons.error_outline, l10n.hwOverdue, Colors.red);
    } else {
      status = _chip(Icons.hourglass_empty, l10n.hwNotSubmitted, Colors.grey.shade700);
    }

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(height: 1),
          const SizedBox(height: 10),
          status,
          if (s != null && s.files.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              l10n.hwYourUpload,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            AttachmentList(attachments: s.files),
          ],
          const SizedBox(height: 8),
          if (_busy)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(8),
                child: CircularProgressIndicator(),
              ),
            )
          else if (s == null)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _pastDue ? Colors.orange.shade800 : AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.upload_file),
                label: Text(_pastDue ? l10n.hwUploadLate : l10n.hwUpload),
                onPressed: _upload,
              ),
            )
          else if (!_pastDue)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                icon: const Icon(Icons.undo, size: 18),
                label: Text(l10n.hwUndo),
                onPressed: () => _undo(s),
              ),
            ),
        ],
      ),
    );
  }

  Widget _chip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }
}

class _SubmitResult {
  const _SubmitResult(this.files, this.note);
  final List<PickedAttachment> files;
  final String? note;
}

/// Collects photos/files (camera or picker) and an optional note.
class _SubmitDialog extends ConsumerStatefulWidget {
  const _SubmitDialog();

  @override
  ConsumerState<_SubmitDialog> createState() => _SubmitDialogState();
}

class _SubmitDialogState extends ConsumerState<_SubmitDialog> {
  final _files = <PickedAttachment>[];
  final _note = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _takePhoto() async {
    final shot = await ImagePicker().pickImage(
      source: ImageSource.camera,
      imageQuality: 70,
      maxWidth: 2000,
    );
    if (shot == null) return;
    final size = await shot.length();
    if (size > AppConstants.maxUploadMb * 1024 * 1024) {
      setState(() => _error = AttachmentTooLargeException(shot.name).toString());
      return;
    }
    setState(() {
      _error = null;
      _files.add(PickedAttachment(
        name: shot.name,
        size: size,
        fileType: 'image',
        readBytes: shot.readAsBytes,
      ),);
    });
  }

  Future<void> _chooseFiles() async {
    try {
      final picked = await ref.read(storageServiceProvider).pickAttachments();
      if (picked.isEmpty) return;
      setState(() {
        _error = null;
        _files.addAll(picked);
      });
    } on AttachmentTooLargeException catch (e) {
      setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.hwSubmitTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.photo_camera),
                    label: Text(l10n.hwTakePhoto),
                    onPressed: _takePhoto,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.attach_file),
                    label: Text(l10n.hwChooseFiles),
                    onPressed: _chooseFiles,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < _files.length; i++)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  _files[i].fileType == 'image' ? Icons.image : Icons.description,
                ),
                title: Text(
                  _files[i].name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: IconButton(
                  tooltip: l10n.hwRemove,
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _files.removeAt(i)),
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 12)),
              ),
            const SizedBox(height: 8),
            TextField(
              controller: _note,
              maxLines: 2,
              decoration: InputDecoration(labelText: l10n.hwNoteHint),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.hwCancel),
        ),
        FilledButton(
          onPressed: () {
            if (_files.isEmpty) {
              setState(() => _error = l10n.hwAddFileFirst);
              return;
            }
            Navigator.pop(context, _SubmitResult(List.of(_files), _note.text));
          },
          child: Text(l10n.hwSubmit),
        ),
      ],
    );
  }
}
