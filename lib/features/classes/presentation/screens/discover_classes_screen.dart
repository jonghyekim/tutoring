import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tutoring/core/router/app_routes.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/core/theme/app_tokens.dart';
import 'package:tutoring/core/widgets/app_page_frame.dart';
import 'package:tutoring/core/widgets/app_responsive_scaffold.dart';
import 'package:tutoring/features/auth/presentation/controllers/auth_providers.dart';
import 'package:tutoring/features/classes/domain/entities/study_class.dart';
import 'package:tutoring/features/classes/presentation/controllers/class_providers.dart';
import 'package:tutoring/features/classes/presentation/widgets/class_add_sheet.dart';

enum DiscoverClassSort { latest, popular }

/// Pure filter + sort pipeline for [DiscoverClassesScreen].
List<StudyClass> filterDiscoverClasses(
  List<StudyClass> allClasses, {
  required String category,
  required String query,
  required DiscoverClassSort sort,
  required bool onlyJoinable,
  required Set<String> joinedClassIds,
}) {
  final normalizedQuery = query.trim().toLowerCase();
  final filtered = allClasses.where((studyClass) {
    if (!StudyClassCategories.matches(studyClass.category, category)) {
      return false;
    }
    if (onlyJoinable && joinedClassIds.contains(studyClass.id)) {
      return false;
    }
    if (normalizedQuery.isEmpty) return true;
    return studyClass.title.toLowerCase().contains(normalizedQuery) ||
        studyClass.description.toLowerCase().contains(normalizedQuery) ||
        studyClass.tutorName.toLowerCase().contains(normalizedQuery) ||
        studyClass.category.toLowerCase().contains(normalizedQuery);
  }).toList();

  switch (sort) {
    case DiscoverClassSort.latest:
      filtered.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    case DiscoverClassSort.popular:
      filtered.sort((a, b) {
        final byMembers = b.memberCount.compareTo(a.memberCount);
        if (byMembers != 0) return byMembers;
        return b.createdAt.compareTo(a.createdAt);
      });
  }
  return filtered;
}

/// Browse every study class by category, keyword, and sort order, and join
/// directly with one tap.
class DiscoverClassesScreen extends ConsumerStatefulWidget {
  const DiscoverClassesScreen({super.key});

  static Key cardKey(String classId) => Key('discover-class-$classId');
  static Key categoryChipKey(String category) =>
      Key('discover-category-$category');

  @override
  ConsumerState<DiscoverClassesScreen> createState() =>
      _DiscoverClassesScreenState();
}

class _DiscoverClassesScreenState extends ConsumerState<DiscoverClassesScreen> {
  final _searchController = TextEditingController();
  String _selectedCategory = StudyClassCategories.all;
  DiscoverClassSort _sort = DiscoverClassSort.latest;
  bool _onlyJoinable = false;
  String? _joiningClassId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _selectedCategory = StudyClassCategories.all;
      _onlyJoinable = false;
    });
  }

  bool get _hasActiveFilters =>
      _selectedCategory != StudyClassCategories.all ||
      _searchController.text.trim().isNotEmpty ||
      _onlyJoinable;

  Future<void> _joinClass(StudyClass studyClass) async {
    final user = ref.read(authStateProvider).asData?.value;
    if (user == null) {
      _showSnack('다시 로그인해 주세요.');
      return;
    }
    final profileName =
        ref.read(userProfileProvider(user.uid)).asData?.value?.name.trim() ??
        '';
    final userName =
        profileName.isNotEmpty
            ? profileName
            : user.email?.split('@').first ?? '학생';

    setState(() => _joiningClassId = studyClass.id);
    final joined = await ref
        .read(classActionControllerProvider.notifier)
        .joinClass(
          userId: user.uid,
          userName: userName,
          inviteCode: studyClass.inviteCode,
        );
    if (!mounted) return;
    setState(() => _joiningClassId = null);
    if (joined == null) {
      _showSnack('클래스에 참여하지 못했어요. 잠시 후 다시 시도해 주세요.');
      return;
    }
    _showSnack('\'${joined.title}\' 스터디에 참여했어요!');
    context.push(AppRoutes.classDetail(joined.id));
  }

  void _showSnack(String message) {
    if (!mounted) return;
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

  void _back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).asData?.value;
    if (user == null) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: CircularProgressIndicator(color: AppColors.coral)),
      );
    }

    final allClasses = ref.watch(allClassesProvider);
    final myClasses =
        ref.watch(myClassesProvider(user.uid)).asData?.value ??
        const <StudyClass>[];
    final joinedIds = {for (final item in myClasses) item.id};

    return AppResponsiveScaffold(
      maxWidth: AppLayout.dashboardMaxWidth,
      leading: IconButton(
        tooltip: '돌아가기',
        onPressed: () => _back(context),
        icon: const Icon(Icons.arrow_back),
      ),
      title: const Text('새로운 스터디 찾기'),
      body: RefreshIndicator(
        color: AppColors.coral,
        onRefresh: () async {
          ref.invalidate(allClassesProvider);
          await ref.read(allClassesProvider.future);
        },
        child: AppPageBody(
          physics: const AlwaysScrollableScrollPhysics(),
          top: 28,
          bottom: 48,
          children: [
            AppPageHeading(
              title: '새로운 스터디 찾기',
              subtitle: '관심 있는 카테고리로 스터디를 찾고 바로 참여해보세요.',
              action: AppHeadingButton(
                label: '새 클래스',
                onPressed: () => showClassAddSheet(context),
              ),
            ),
            const SizedBox(height: 20),
            _SearchField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              onClear: () {
                _searchController.clear();
                setState(() {});
              },
            ),
            const SizedBox(height: 16),
            _CategoryFilterBar(
              selected: _selectedCategory,
              onSelected: (value) => setState(() => _selectedCategory = value),
            ),
            const SizedBox(height: 16),
            allClasses.when(
              loading:
                  () => const SizedBox(
                    height: 280,
                    child: Center(
                      child: CircularProgressIndicator(color: AppColors.coral),
                    ),
                  ),
              error:
                  (_, _) => _DiscoverError(
                    onRetry: () => ref.invalidate(allClassesProvider),
                  ),
              data: (classes) {
                final visible = filterDiscoverClasses(
                  classes,
                  category: _selectedCategory,
                  query: _searchController.text,
                  sort: _sort,
                  onlyJoinable: _onlyJoinable,
                  joinedClassIds: joinedIds,
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _FilterToolbar(
                      count: visible.length,
                      sort: _sort,
                      onlyJoinable: _onlyJoinable,
                      onSortChanged: (value) => setState(() => _sort = value),
                      onOnlyJoinableChanged:
                          (value) => setState(() => _onlyJoinable = value),
                    ),
                    const SizedBox(height: 18),
                    if (visible.isEmpty)
                      _EmptyResult(
                        hasActiveFilters: _hasActiveFilters,
                        onReset: _resetFilters,
                        onCreatePressed: () => showClassAddSheet(context),
                      )
                    else
                      _DiscoverGrid(
                        classes: visible,
                        joinedIds: joinedIds,
                        joiningClassId: _joiningClassId,
                        onOpen:
                            (studyClass) =>
                                context.push(AppRoutes.classDetail(studyClass.id)),
                        onJoin: _joinClass,
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      textInputAction: TextInputAction.search,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: '클래스 이름, 설명, 튜터로 검색',
        prefixIcon: const Icon(
          Icons.search,
          size: 20,
          color: AppColors.homeMuted,
        ),
        suffixIcon:
            controller.text.isEmpty
                ? null
                : IconButton(
                  tooltip: '검색 지우기',
                  onPressed: onClear,
                  icon: const Icon(Icons.close, size: 18),
                ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border),
        ),
      ),
    );
  }
}

class _CategoryFilterBar extends StatelessWidget {
  const _CategoryFilterBar({
    required this.selected,
    required this.onSelected,
  });

  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final category in StudyClassCategories.filterOptions)
          _FilterPill(
            key: DiscoverClassesScreen.categoryChipKey(category),
            label: category,
            selected: selected == category,
            onTap: () => onSelected(category),
          ),
      ],
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.coral : Colors.white,
          border: Border.all(
            color: selected ? AppColors.coral : AppColors.border,
          ),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : AppColors.homeInk,
            fontSize: 13,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _FilterToolbar extends StatelessWidget {
  const _FilterToolbar({
    required this.count,
    required this.sort,
    required this.onlyJoinable,
    required this.onSortChanged,
    required this.onOnlyJoinableChanged,
  });

  final int count;
  final DiscoverClassSort sort;
  final bool onlyJoinable;
  final ValueChanged<DiscoverClassSort> onSortChanged;
  final ValueChanged<bool> onOnlyJoinableChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 10,
      children: [
        Text(
          '총 $count개의 스터디',
          style: const TextStyle(
            color: AppColors.homeMuted,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _MiniToggle(
              label: '참여 가능만',
              selected: onlyJoinable,
              onTap: () => onOnlyJoinableChanged(!onlyJoinable),
            ),
            _MiniToggle(
              label: '최신순',
              selected: sort == DiscoverClassSort.latest,
              onTap: () => onSortChanged(DiscoverClassSort.latest),
            ),
            _MiniToggle(
              label: '인기순',
              selected: sort == DiscoverClassSort.popular,
              onTap: () => onSortChanged(DiscoverClassSort.popular),
            ),
          ],
        ),
      ],
    );
  }
}

class _MiniToggle extends StatelessWidget {
  const _MiniToggle({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.homeCream : Colors.white,
          border: Border.all(
            color: selected ? AppColors.coral : AppColors.homeDivider,
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppColors.homeBrown : AppColors.textSecondary,
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _DiscoverGrid extends StatelessWidget {
  const _DiscoverGrid({
    required this.classes,
    required this.joinedIds,
    required this.joiningClassId,
    required this.onOpen,
    required this.onJoin,
  });

  final List<StudyClass> classes;
  final Set<String> joinedIds;
  final String? joiningClassId;
  final ValueChanged<StudyClass> onOpen;
  final ValueChanged<StudyClass> onJoin;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const gap = 20.0;
      final columns = switch (context.screenType) {
        ScreenType.desktop => 3,
        ScreenType.tablet => 2,
        ScreenType.mobile => 1,
      };
      final cardWidth = (constraints.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (var index = 0; index < classes.length; index++)
            SizedBox(
              width: cardWidth,
              child: _DiscoverClassCard(
                key: DiscoverClassesScreen.cardKey(classes[index].id),
                studyClass: classes[index],
                index: index,
                isJoined: joinedIds.contains(classes[index].id),
                isJoining: joiningClassId == classes[index].id,
                disableJoin: joiningClassId != null,
                onOpen: () => onOpen(classes[index]),
                onJoin: () => onJoin(classes[index]),
              ),
            ),
        ],
      );
    },
  );
}

class _DiscoverClassCard extends StatelessWidget {
  const _DiscoverClassCard({
    super.key,
    required this.studyClass,
    required this.index,
    required this.isJoined,
    required this.isJoining,
    required this.disableJoin,
    required this.onOpen,
    required this.onJoin,
  });

  final StudyClass studyClass;
  final int index;
  final bool isJoined;
  final bool isJoining;
  final bool disableJoin;
  final VoidCallback onOpen;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color accent, Color stripe) = switch (index % 3) {
      0 => (
        AppColors.homePeach,
        AppColors.homeBrown,
        AppColors.homeBrown.withValues(alpha: .2),
      ),
      1 => (
        AppColors.homeSage,
        AppColors.homeSageDark,
        AppColors.homeSageDark.withValues(alpha: .25),
      ),
      _ => (
        AppColors.homeCream,
        AppColors.coralDark,
        AppColors.coral.withValues(alpha: .3),
      ),
    };

    final description =
        studyClass.description.trim().isEmpty
            ? '함께 노트와 퀴즈를 나누며 공부하는 스터디예요.'
            : studyClass.description.trim();

    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 18, 16),
            decoration: BoxDecoration(
              color: bg,
              border: Border(
                left: BorderSide(color: stripe, width: 8),
                bottom: BorderSide(
                  color: AppColors.border.withValues(alpha: .6),
                ),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .88),
                        border: Border.all(color: AppColors.border),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        studyClass.category,
                        style: TextStyle(
                          color: accent,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Icon(
                      Icons.people_outline,
                      size: 14,
                      color: AppColors.homeMuted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${studyClass.memberCount}명',
                      style: const TextStyle(
                        color: AppColors.homeMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  studyClass.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.homeInk,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tutor · ${studyClass.tutorName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.homeMuted,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 40,
                  child: Text(
                    description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(
                      Icons.description_outlined,
                      size: 14,
                      color: AppColors.textFaint,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '노트 ${studyClass.noteCount}개',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (isJoined)
                  OutlinedButton.icon(
                    onPressed: onOpen,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.homeSageDark,
                      backgroundColor: AppColors.homeSage,
                      side: const BorderSide(color: AppColors.sage),
                      minimumSize: const Size.fromHeight(44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    icon: const Icon(Icons.check_circle_outline, size: 16),
                    label: const Text('참여 중 · 클래스 열기'),
                  )
                else
                  FilledButton.icon(
                    onPressed: disableJoin ? null : onJoin,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.coral,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    icon:
                        isJoining
                            ? const SizedBox.square(
                              dimension: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                            : const Icon(Icons.group_add_outlined, size: 16),
                    label: Text(isJoining ? '참여하는 중...' : '스터디 참여하기'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyResult extends StatelessWidget {
  const _EmptyResult({
    required this.hasActiveFilters,
    required this.onReset,
    required this.onCreatePressed,
  });

  final bool hasActiveFilters;
  final VoidCallback onReset;
  final VoidCallback onCreatePressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 52),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.manage_search_rounded,
            size: 40,
            color: AppColors.textFaint,
          ),
          const SizedBox(height: 12),
          Text(
            hasActiveFilters ? '조건에 맞는 스터디가 없어요.' : '아직 열린 스터디가 없어요.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.homeInk,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            hasActiveFilters
                ? '다른 카테고리를 고르거나 검색어를 바꿔보세요.'
                : '첫 번째 스터디 클래스를 만들어 함께 공부해보세요.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              if (hasActiveFilters)
                OutlinedButton(
                  onPressed: onReset,
                  child: const Text('필터 초기화'),
                ),
              FilledButton.icon(
                onPressed: onCreatePressed,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.coral,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('새 클래스 만들기'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DiscoverError extends StatelessWidget {
  const _DiscoverError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 48),
    child: Column(
      children: [
        const Text('스터디 목록을 불러오지 못했어요.'),
        const SizedBox(height: 8),
        TextButton(onPressed: onRetry, child: const Text('다시 시도')),
      ],
    ),
  );
}
