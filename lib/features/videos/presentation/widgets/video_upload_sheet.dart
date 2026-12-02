import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/core/theme/app_tokens.dart';
import 'package:tutoring/core/widgets/app_adaptive_sheet.dart';
import 'package:tutoring/core/widgets/app_picker_field.dart';
import 'package:tutoring/features/videos/domain/entities/class_video.dart';
import 'package:tutoring/features/videos/domain/entities/picked_video.dart';
import 'package:tutoring/features/videos/domain/errors/video_exception.dart';
import 'package:tutoring/features/videos/presentation/controllers/video_labels.dart';
import 'package:tutoring/features/videos/presentation/controllers/video_providers.dart';

/// Form for the tutor to upload a video to the class: choose a file, give
/// it a title and an optional description. Full-width sheet on mobile, inset
/// sheet on tablet, centered dialog on desktop (see [showAppSheet]).
/// Completes with the new video, or null when it is closed without one.
Future<ClassVideo?> showVideoUploadSheet(
  BuildContext context, {
  required String classId,
  required String userId,
}) => showAppSheet<ClassVideo>(
  context: context,
  builder: (_) => VideoUploadSheet(classId: classId, userId: userId),
);

class VideoUploadSheet extends ConsumerStatefulWidget {
  const VideoUploadSheet({
    super.key,
    required this.classId,
    required this.userId,
  });

  final String classId;
  final String userId;

  static const fileFieldKey = Key('video-upload-file');
  static const titleFieldKey = Key('video-upload-title');
  static const descriptionFieldKey = Key('video-upload-description');
  static const submitButtonKey = Key('video-upload-submit');

  @override
  ConsumerState<VideoUploadSheet> createState() => _VideoUploadSheetState();
}

class _VideoUploadSheetState extends ConsumerState<VideoUploadSheet> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  PickedVideo? _file;
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    final PickedVideo? picked;
    try {
      picked = await ref.read(videoPickerProvider)();
    } catch (_) {
      if (mounted) setState(() => _error = '파일을 열지 못했어요. 다시 시도해주세요.');
      return;
    }
    if (picked == null || !mounted) return;
    final file = picked;
    setState(() {
      _file = file;
      _error = file.error;
      if (_titleController.text.trim().isEmpty) {
        final title = file.suggestedTitle;
        _titleController.text =
            title.length > ClassVideo.maxTitleLength
                ? title.substring(0, ClassVideo.maxTitleLength)
                : title;
      }
    });
  }

  Future<void> _upload() async {
    final file = _file;
    final error =
        file == null
            ? '올릴 영상 파일을 선택해주세요.'
            : file.error ?? ClassVideo.titleError(_titleController.text);
    if (file == null || error != null) {
      setState(() => _error = error);
      return;
    }
    // Read before the first await: the upload finishes even when the sheet
    // is swiped away in the meantime, and `ref` is gone by then.
    final library = ref.read(videoLibraryProvider);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final video = await library.add(
        classId: widget.classId,
        userId: widget.userId,
        title: _titleController.text,
        description: _descriptionController.text,
        file: file,
      );
      if (!mounted) return;
      Navigator.pop<ClassVideo>(context, video);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error =
            error is VideoException
                ? error.message
                : '영상을 올리지 못했어요. 잠시 후 다시 시도해주세요.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final file = _file;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    // The bottom sheet has a drag handle above the title; the dialog does not.
    final top = context.screenType == ScreenType.desktop ? 20.0 : 4.0;
    return PopScope(
      // Leaving in the middle of an upload would hide its result.
      canPop: !_busy,
      child: Padding(
        padding: EdgeInsets.only(bottom: keyboard),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(28, top, 12, 17),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        '영상 올리기',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: '닫기',
                      onPressed: _busy ? null : () => Navigator.pop(context),
                      icon: const Icon(Icons.close, size: 20),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.softGray),
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppPickerField(
                      key: VideoUploadSheet.fileFieldKey,
                      icon: Icons.video_file_outlined,
                      label: '영상 파일',
                      value:
                          file == null
                              ? null
                              : '${file.name} · ${fileSizeLabel(file.sizeBytes)}',
                      placeholder: '파일 선택',
                      onTap: _busy ? null : _pickFile,
                    ),
                    const SizedBox(height: 7),
                    Text(
                      'mp4, mov, m4v, webm · 최대 '
                      '${PickedVideo.maxBytes ~/ (1024 * 1024)}MB',
                      style: const TextStyle(
                        color: AppColors.textFaint,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const _FieldLabel('제목 *'),
                    const SizedBox(height: 7),
                    TextField(
                      key: VideoUploadSheet.titleFieldKey,
                      controller: _titleController,
                      enabled: !_busy,
                      maxLength: ClassVideo.maxTitleLength,
                      textInputAction: TextInputAction.next,
                      decoration: _inputDecoration('예: 3주차 반복문 강의'),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const _FieldLabel('설명'),
                    const SizedBox(height: 7),
                    TextField(
                      key: VideoUploadSheet.descriptionFieldKey,
                      controller: _descriptionController,
                      enabled: !_busy,
                      maxLength: ClassVideo.maxDescriptionLength,
                      minLines: 3,
                      maxLines: 5,
                      decoration: _inputDecoration('영상에서 다루는 내용을 적어두세요.'),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        _error!,
                        style: const TextStyle(
                          color: AppColors.coralDark,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    if (_busy) ...[
                      const SizedBox(height: AppSpacing.md),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: const LinearProgressIndicator(
                          minHeight: 6,
                          color: AppColors.coral,
                          backgroundColor: AppColors.coralSoft,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      const Text(
                        '영상 크기에 따라 시간이 걸릴 수 있어요. 끝날 때까지 이 창을 닫지 마세요.',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    FilledButton(
                      key: VideoUploadSheet.submitButtonKey,
                      onPressed: _busy ? null : _upload,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.coral,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: AppColors.coral.withValues(
                          alpha: 0.55,
                        ),
                        disabledForegroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(54),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: Text(_busy ? '올리는 중...' : '올리기'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

InputDecoration _inputDecoration(String hint) => InputDecoration(
  hintText: hint,
  // The limit is enforced silently; a counter under each field is noise.
  counterText: '',
  filled: true,
  fillColor: Colors.white,
  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: AppColors.border),
  ),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: AppColors.border),
  ),
  disabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: AppColors.border),
  ),
);

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      color: AppColors.textPrimary,
      fontSize: 14,
      fontWeight: FontWeight.w700,
    ),
  );
}
