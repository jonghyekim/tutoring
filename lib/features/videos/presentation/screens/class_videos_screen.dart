import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:tutoring/core/format/relative_time.dart';
import 'package:tutoring/core/router/app_routes.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/core/theme/app_tokens.dart';
import 'package:tutoring/core/widgets/app_page_frame.dart';
import 'package:tutoring/core/widgets/app_responsive_scaffold.dart';
import 'package:tutoring/features/auth/domain/entities/user_role.dart';
import 'package:tutoring/features/auth/presentation/controllers/auth_providers.dart';
import 'package:tutoring/features/classes/presentation/controllers/class_providers.dart';
import 'package:tutoring/features/classes/presentation/widgets/class_menu.dart';
import 'package:tutoring/features/home/presentation/controllers/home_summary.dart';
import 'package:tutoring/features/videos/domain/entities/class_video.dart';
import 'package:tutoring/features/videos/presentation/controllers/video_labels.dart';
import 'package:tutoring/features/videos/presentation/controllers/video_providers.dart';
import 'package:tutoring/features/videos/presentation/widgets/video_thumbnail.dart';
import 'package:tutoring/features/videos/presentation/widgets/video_upload_sheet.dart';

const _classAssetRoot = 'assets/images/classes';

/// 영상 page of a class: every member sees the lecture videos, newest first,
/// and opens one to watch it. The class tutor also uploads and deletes them.
/// Figma Page 2 has no video frame, so it is composed from the Page 2 cards.
class ClassVideosScreen extends ConsumerWidget {
  const ClassVideosScreen({super.key, required this.classId});

  final String classId;

  static const uploadKey = Key('class-videos-upload');

  static Key rowKey(String videoId) => Key('class-video-$videoId');

  static Key rowMenuKey(String videoId) => Key('class-video-menu-$videoId');

  Future<void> _upload(BuildContext context, String userId) async {
    final messenger = ScaffoldMessenger.of(context);
    final video = await showVideoUploadSheet(
      context,
      classId: classId,
      userId: userId,
    );
    if (video == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('영상을 올렸어요.')));
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    ClassVideo video,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final library = ref.read(videoLibraryProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('영상을 삭제할까요?'),
            content: Text('"${video.title}" 영상이 클래스에서 사라지고 다시 되돌릴 수 없어요.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('취소'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.coralDark,
                ),
                child: const Text('삭제'),
              ),
            ],
          ),
    );
    if (confirmed != true) return;
    String message;
    try {
      await library.remove(video);
      message = '영상을 삭제했어요.';
    } catch (_) {
      message = '영상을 삭제하지 못했어요. 잠시 후 다시 시도해주세요.';
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).asData?.value;
    if (user == null) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: CircularProgressIndicator(color: AppColors.coral)),
      );
    }

    final studyClass = ref.watch(studyClassProvider(classId)).asData?.value;
    final role = ref.watch(userProfileProvider(user.uid)).asData?.value?.role;
    // Only the tutor who owns the class manages its videos.
    final isTutor = role == UserRole.tutor && studyClass?.tutorId == user.uid;
    final videos = ref.watch(classVideosProvider(classId));
    final now = ref.watch(homeClockProvider)();
    final compact = context.screenType == ScreenType.mobile;
    final VoidCallback? upload =
        isTutor ? () => _upload(context, user.uid) : null;

    final body = AppPageBody(
      children: [
        AppPageHeading(
          title: '영상',
          subtitle:
              isTutor
                  ? '수업 영상을 올리면 학생들이 바로 볼 수 있어요.'
                  : '튜터가 올린 수업 영상을 볼 수 있어요.',
          // On mobile the same action is the button pinned at the bottom.
          action:
              upload == null || compact
                  ? null
                  : AppHeadingButton(
                    key: uploadKey,
                    label: '영상 올리기',
                    icon: Icons.upload,
                    onPressed: upload,
                  ),
        ),
        const SizedBox(height: AppSpacing.xl),
        videos.when(
          loading:
              () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 56),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.coral),
                ),
              ),
          error:
              (_, _) => _Notice(
                icon: Icons.error_outline,
                title: '영상 목록을 불러오지 못했어요.',
                message: '네트워크 연결을 확인하고 다시 시도해주세요.',
                actionLabel: '다시 시도',
                onAction: () => ref.invalidate(classVideosProvider(classId)),
              ),
          data:
              (items) =>
                  items.isEmpty
                      ? _Notice(
                        icon: Icons.play_circle_outline,
                        title: '아직 올라온 영상이 없어요.',
                        message:
                            isTutor
                                ? '첫 수업 영상을 올려보세요.'
                                : '튜터가 영상을 올리면 여기에서 볼 수 있어요.',
                      )
                      : _VideoList(
                        videos: items,
                        now: now,
                        compact: compact,
                        showFileSize: isTutor,
                        onOpen:
                            (video) => context.push(
                              AppRoutes.classVideo(classId, video.id),
                            ),
                        onDelete:
                            isTutor
                                ? (video) => _delete(context, ref, video)
                                : null,
                      ),
        ),
      ],
    );

    return AppResponsiveScaffold(
      bottomBar:
          upload == null || !compact
              ? null
              : FilledButton.icon(
                key: uploadKey,
                onPressed: upload,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.coral,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(AppLayout.minTouchHeight),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                icon: const Icon(Icons.upload, size: 18),
                label: const Text('영상 올리기'),
              ),
      menu:
          studyClass == null
              ? null
              : isTutor
              ? TutorClassMenu(
                studyClass: studyClass,
                selected: ClassMenuItem.videos,
              )
              : StudentClassMenu(
                studyClass: studyClass,
                selected: ClassMenuItem.videos,
              ),
      menuIcon: SvgPicture.asset('$_classAssetRoot/menu.svg', width: 18),
      title: _ClassTitle(title: studyClass?.title ?? '영상'),
      body: body,
    );
  }
}

class _VideoList extends StatelessWidget {
  const _VideoList({
    required this.videos,
    required this.now,
    required this.compact,
    required this.showFileSize,
    required this.onOpen,
    required this.onDelete,
  });

  final List<ClassVideo> videos;
  final DateTime now;
  final bool compact;
  final bool showFileSize;
  final ValueChanged<ClassVideo> onOpen;

  /// Null for students: the row then has no menu.
  final ValueChanged<ClassVideo>? onDelete;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: AppColors.border),
      borderRadius: BorderRadius.circular(16),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (var index = 0; index < videos.length; index++) ...[
          _VideoRow(
            video: videos[index],
            now: now,
            compact: compact,
            showFileSize: showFileSize,
            onOpen: () => onOpen(videos[index]),
            onDelete: onDelete == null ? null : () => onDelete!(videos[index]),
          ),
          if (index != videos.length - 1)
            const Divider(height: 1, color: AppColors.homeDivider),
        ],
      ],
    ),
  );
}

class _VideoRow extends StatelessWidget {
  const _VideoRow({
    required this.video,
    required this.now,
    required this.compact,
    required this.showFileSize,
    required this.onOpen,
    required this.onDelete,
  });

  final ClassVideo video;
  final DateTime now;
  final bool compact;
  final bool showFileSize;
  final VoidCallback onOpen;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final meta = [
      relativeTimeLabel(video.createdAt, now: now),
      if (showFileSize) fileSizeLabel(video.sizeBytes),
    ].join(' · ');
    return InkWell(
      key: ClassVideosScreen.rowKey(video.id),
      onTap: onOpen,
      hoverColor: AppColors.softGray,
      mouseCursor: SystemMouseCursors.click,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          compact ? 14 : 20,
          14,
          onDelete == null ? (compact ? 14 : 20) : 4,
          14,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: compact ? 116 : 168,
              child: VideoThumbnail(video: video),
            ),
            SizedBox(width: compact ? 12 : 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    video.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.homeInk,
                      fontSize: compact ? 15 : 17,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                  if (video.description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      video.description,
                      maxLines: compact ? 1 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textFaint,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            if (onDelete != null)
              PopupMenuButton<void>(
                key: ClassVideosScreen.rowMenuKey(video.id),
                tooltip: '영상 메뉴',
                icon: const Icon(Icons.more_vert, color: AppColors.textFaint),
                itemBuilder:
                    (_) => [
                      PopupMenuItem<void>(
                        onTap: onDelete,
                        child: const Text('삭제'),
                      ),
                    ],
              ),
          ],
        ),
      ),
    );
  }
}

/// White card for the empty and the failed list.
class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 56),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: AppColors.border),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      children: [
        Icon(icon, color: AppColors.textFaint, size: 40),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.homeInk,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary, height: 1.6),
        ),
        if (actionLabel != null) ...[
          const SizedBox(height: 12),
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.homeBrown,
              minimumSize: const Size(64, AppLayout.minTouchHeight),
            ),
            child: Text(
              actionLabel!,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ],
    ),
  );
}

class _ClassTitle extends StatelessWidget {
  const _ClassTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: const BoxDecoration(
          color: AppColors.coral,
          shape: BoxShape.circle,
        ),
      ),
      const SizedBox(width: AppSpacing.xs),
      Flexible(
        child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    ],
  );
}
