import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:tutoring/core/router/app_routes.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/features/auth/presentation/controllers/auth_providers.dart';
import 'package:tutoring/features/classes/domain/entities/study_class.dart';
import 'package:tutoring/features/classes/presentation/controllers/class_providers.dart';
import 'package:tutoring/features/classes/presentation/widgets/class_add_sheet.dart';

const _assetRoot = 'assets/images/home';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).asData?.value;
    if (user == null) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.coral),
        ),
      );
    }
    final userId = user.uid;
    final classes = ref.watch(myClassesProvider(userId));
    final displayName = _displayName(user.email);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _HomeHeader(
              onBellPressed: () => _showMessage(context, '새 알림이 없어요.'),
              onSearchPressed: () => _showSearchDialog(context),
            ),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.coral,
                onRefresh: () async {
                  ref.invalidate(myClassesProvider(userId));
                  await ref.read(myClassesProvider(userId).future);
                },
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(24, 34, 24, 40),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1024),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _Greeting(displayName: displayName),
                          const SizedBox(height: 26),
                          const _FocusSummaryCard(),
                          const SizedBox(height: 42),
                          _ClassSectionHeader(
                            classCount: classes.asData?.value.length ?? 0,
                            onAddPressed: () => showClassAddSheet(context),
                          ),
                          const SizedBox(height: 18),
                          classes.when(
                            loading: () => const SizedBox(
                              height: 320,
                              child: Center(
                                child: CircularProgressIndicator(
                                  color: AppColors.coral,
                                ),
                              ),
                            ),
                            error: (error, _) => _LoadError(
                              onRetry: () => ref.invalidate(
                                myClassesProvider(userId),
                              ),
                            ),
                            data: (items) => items.isEmpty
                                ? _EmptyClassState(
                                    onAddPressed: () =>
                                        showClassAddSheet(context),
                                  )
                                : _ClassGrid(classes: items),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const _HomeBottomArea(),
    );
  }

  static String _displayName(String? email) {
    if (email == null || email.isEmpty) return '나눔';
    final localPart = email.split('@').first.trim();
    return localPart.isEmpty ? '나눔' : localPart;
  }
}

class _HomeHeader extends ConsumerWidget {
  const _HomeHeader({
    required this.onBellPressed,
    required this.onSearchPressed,
  });

  final VoidCallback onBellPressed;
  final VoidCallback onSearchPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final compact = MediaQuery.sizeOf(context).width < 430;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(bottom: BorderSide(color: AppColors.homeDivider)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1024),
          child: SizedBox(
            height: 72,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Text(
                    'StudyTogether',
                    style: TextStyle(
                      color: AppColors.homeInk,
                      fontSize: compact ? 18 : 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                    ),
                  ),
                  if (!compact) ...[
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.homeCream,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Text(
                        '아카이브',
                        style: TextStyle(
                          color: AppColors.homeBrown,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),
                  if (MediaQuery.sizeOf(context).width >= 680) ...[
                    const Text(
                      '내 클래스',
                      style: TextStyle(
                        color: AppColors.homeInk,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                  ],
                  _AssetIconButton(
                    asset: '$_assetRoot/bell.svg',
                    tooltip: '알림',
                    onPressed: onBellPressed,
                  ),
                  _AssetIconButton(
                    asset: '$_assetRoot/search.svg',
                    tooltip: '검색',
                    onPressed: onSearchPressed,
                  ),
                  const SizedBox(width: 6),
                  PopupMenuButton<String>(
                    tooltip: '프로필 메뉴',
                    offset: const Offset(0, 46),
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    onSelected: (value) async {
                      if (value != 'logout') return;
                      await ref.read(authRepositoryProvider).signOut();
                      if (context.mounted) context.go(AppRoutes.login);
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'logout', child: Text('로그아웃')),
                    ],
                    child: const CircleAvatar(
                      radius: 18,
                      backgroundColor: AppColors.homePeach,
                      backgroundImage: AssetImage('$_assetRoot/profile.png'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AssetIconButton extends StatelessWidget {
  const _AssetIconButton({
    required this.asset,
    required this.tooltip,
    required this.onPressed,
  });

  final String asset;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      onPressed: onPressed,
      icon: SvgPicture.asset(asset, width: 19, height: 19),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting({required this.displayName});

  final String displayName;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '안녕하세요, $displayName님 👋',
          style: const TextStyle(
            color: AppColors.homeInk,
            fontSize: 26,
            height: 1.3,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
          ),
        ),
        const SizedBox(height: 7),
        const Text(
          '오늘은 어떤 공부를 이어갈까요?',
          style: TextStyle(color: AppColors.homeMuted, fontSize: 14),
        ),
      ],
    );
  }
}

class _FocusSummaryCard extends StatelessWidget {
  const _FocusSummaryCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 21),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.homeDivider),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D3D2C26),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 600;
          const study = _SummaryItem(
            iconAsset: '$_assetRoot/focus.svg',
            label: '오늘의 집중',
            title: '총 2시간 40분 정독 완료',
          );
          const questions = _SummaryItem(
            iconAsset: '$_assetRoot/study.svg',
            label: '튜터링 Q&A',
            title: '답변을 기다리는 질문 2개',
          );
          if (compact) {
            return const Column(
              children: [
                study,
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Divider(height: 1, color: AppColors.homeDivider),
                ),
                questions,
              ],
            );
          }
          return const Row(
            children: [
              Expanded(child: study),
              SizedBox(
                height: 48,
                child: VerticalDivider(color: AppColors.homeDivider),
              ),
              SizedBox(width: 24),
              Expanded(child: questions),
            ],
          );
        },
      ),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  const _SummaryItem({
    required this.iconAsset,
    required this.label,
    required this.title,
  });

  final String iconAsset;
  final String label;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: AppColors.homeCream,
            shape: BoxShape.circle,
          ),
          child: SvgPicture.asset(iconAsset, width: 20, height: 20),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.homeMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.homeInk,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ClassSectionHeader extends StatelessWidget {
  const _ClassSectionHeader({
    required this.classCount,
    required this.onAddPressed,
  });

  final int classCount;
  final VoidCallback onAddPressed;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Text(
          '내 클래스',
          style: TextStyle(
            color: AppColors.homeInk,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          '$classCount개 진행 중',
          style: const TextStyle(color: AppColors.homeMuted, fontSize: 12),
        ),
        const Spacer(),
        FilledButton.icon(
          onPressed: onAddPressed,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.coral,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
            ),
          ),
          icon: SvgPicture.asset(
            '$_assetRoot/add.svg',
            width: 12,
            height: 12,
          ),
          label: const Text(
            '클래스 추가',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _ClassGrid extends StatelessWidget {
  const _ClassGrid({required this.classes});

  final List<StudyClass> classes;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 18.0;
        final columns = constraints.maxWidth >= 720 ? 2 : 1;
        final cardWidth = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (var index = 0; index < classes.length; index++)
              SizedBox(
                width: cardWidth,
                child: _StudyClassCard(
                  studyClass: classes[index],
                  index: index,
                ),
              ),
            SizedBox(width: cardWidth, child: const _DiscoverCard()),
          ],
        );
      },
    );
  }
}

class _StudyClassCard extends StatelessWidget {
  const _StudyClassCard({required this.studyClass, required this.index});

  final StudyClass studyClass;
  final int index;

  @override
  Widget build(BuildContext context) {
    final colors = switch (index % 3) {
      0 => (AppColors.homePeach, AppColors.homeBrown),
      1 => (AppColors.homeSage, AppColors.homeSageDark),
      _ => (AppColors.homeCream, AppColors.coralDark),
    };
    return Semantics(
      button: true,
      label: '${studyClass.title} 클래스 열기',
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => context.push(AppRoutes.classDetail(studyClass.id)),
        child: Ink(
          height: 238,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: colors.$1,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          studyClass.category,
                          style: TextStyle(
                            color: colors.$2,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 9),
                        Text(
                          studyClass.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.homeInk,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SvgPicture.asset('$_assetRoot/more.svg', width: 16),
                ],
              ),
              const SizedBox(height: 19),
              _CardInfoLine(
                iconAsset: '$_assetRoot/tutor.svg',
                text: 'Tutor · ${studyClass.tutorName}',
              ),
              const SizedBox(height: 9),
              _CardInfoLine(
                iconAsset: '$_assetRoot/recent.svg',
                text: '최근 학습 · ${studyClass.recentTopic}',
              ),
              const Spacer(),
              Row(
                children: [
                  SvgPicture.asset('$_assetRoot/progress.svg', width: 12),
                  const SizedBox(width: 7),
                  const Text(
                    '진행률',
                    style: TextStyle(
                      color: AppColors.homeMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${studyClass.progressPercent}%',
                    style: TextStyle(
                      color: colors.$2,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: studyClass.progress,
                  minHeight: 6,
                  backgroundColor: Colors.white.withOpacity(0.75),
                  valueColor: AlwaysStoppedAnimation(colors.$2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardInfoLine extends StatelessWidget {
  const _CardInfoLine({required this.iconAsset, required this.text});

  final String iconAsset;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 16,
          child: SvgPicture.asset(iconAsset, width: 12, height: 12),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppColors.homeMuted, fontSize: 12),
          ),
        ),
      ],
    );
  }
}

class _DiscoverCard extends StatelessWidget {
  const _DiscoverCard();

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: () => _showMessage(context, '스터디 탐색은 다음 단계에서 연결할게요.'),
      child: Ink(
        height: 238,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.homeDivider),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: AppColors.homeCream,
                shape: BoxShape.circle,
              ),
              child: SvgPicture.asset(
                '$_assetRoot/discover.svg',
                width: 27,
              ),
            ),
            const SizedBox(height: 15),
            const Text(
              '새로운 스터디 찾기',
              style: TextStyle(
                color: AppColors.homeInk,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 7),
            const Text(
              '나와 잘 맞는 학습 친구를 만나보세요',
              style: TextStyle(color: AppColors.homeMuted, fontSize: 12),
            ),
            const SizedBox(height: 15),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  '둘러보기',
                  style: TextStyle(
                    color: AppColors.homeBrown,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 7),
                SvgPicture.asset('$_assetRoot/arrow.svg', width: 10),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyClassState extends StatelessWidget {
  const _EmptyClassState({required this.onAddPressed});

  final VoidCallback onAddPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 54),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.homeDivider),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.homeCream,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.menu_book_outlined,
              color: AppColors.homeBrown,
              size: 28,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            '아직 참여 중인 클래스가 없어요',
            style: TextStyle(
              color: AppColors.homeInk,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 7),
          const Text(
            '새 클래스를 만들거나 참여 코드를 입력해 시작해 보세요.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.homeMuted, fontSize: 13),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: onAddPressed,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.coral,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('첫 클래스 추가'),
          ),
        ],
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        children: [
          const Text('클래스를 불러오지 못했어요.'),
          TextButton(onPressed: onRetry, child: const Text('다시 시도')),
        ],
      ),
    );
  }
}

class _HomeBottomArea extends StatelessWidget {
  const _HomeBottomArea();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.homeDivider)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: () => _showMessage(context, '최근 활동 화면은 다음 단계에서 연결할게요.'),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 976),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 68,
                          height: 36,
                          child: Stack(
                            children: [
                              SvgPicture.asset(
                                '$_assetRoot/activity_avatar_1.svg',
                                width: 36,
                              ),
                              Positioned(
                                left: 26,
                                child: SvgPicture.asset(
                                  '$_assetRoot/activity_avatar_2.svg',
                                  width: 36,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: '+5  ',
                                  style: TextStyle(
                                    color: AppColors.homeBrown,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                TextSpan(text: '친구들이 새로운 피드백을 남겼어요'),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.homeMuted,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        SvgPicture.asset(
                          '$_assetRoot/activity_arrow.svg',
                          width: 6,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const Divider(height: 1, color: AppColors.homeDivider),
            SizedBox(
              height: 58,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _BottomNavItem(
                    asset: '$_assetRoot/home.svg',
                    label: '홈',
                    selected: true,
                    onTap: () {},
                  ),
                  const SizedBox(width: 96),
                  _BottomNavItem(
                    asset: '$_assetRoot/my.svg',
                    label: 'MY',
                    selected: false,
                    onTap: () => _showMessage(
                      context,
                      'MY 화면은 다음 단계에서 연결할게요.',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  const _BottomNavItem({
    required this.asset,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String asset;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.homeBrown : AppColors.homeMuted;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
        child: Row(
          children: [
            SvgPicture.asset(
              asset,
              width: 18,
              height: 18,
              colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void _showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
}

Future<void> _showSearchDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: Colors.white,
      title: const Text('클래스 검색'),
      content: const TextField(
        autofocus: true,
        decoration: InputDecoration(hintText: '클래스나 학습 주제를 입력하세요'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('닫기'),
        ),
      ],
    ),
  );
}
