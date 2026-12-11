import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:tutoring/core/router/app_routes.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/core/theme/app_tokens.dart';
import 'package:tutoring/core/widgets/app_responsive_scaffold.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_exercise.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_expression.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_framing.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_gesture.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_mood.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_stats.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_controller.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_morph_groups.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_providers.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_choice_pill.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_view.dart';

/// 캐릭터 실험실: the character next to every control it has, to try its
/// faces, gestures and exercises and to see how heavy it is to draw.
///
/// The character stays in view while the controls scroll: on top on phone
/// and tablet, on the left on desktop.
class MascotLabScreen extends ConsumerStatefulWidget {
  const MascotLabScreen({super.key});

  static const stageKey = Key('mascot-lab-stage');
  static const resetKey = Key('mascot-lab-reset');
  static const morphsKey = Key('mascot-lab-morphs');
  static const statsKey = Key('mascot-lab-stats');
  static const exerciseStatusKey = Key('mascot-lab-exercise-status');
  static const exerciseStopKey = Key('mascot-lab-exercise-stop');

  static Key moodKey(MascotMood mood) => Key('mascot-lab-mood-${mood.name}');
  static Key framingKey(MascotFraming framing) =>
      Key('mascot-lab-framing-${framing.name}');
  static Key fpsKey(int fps) => Key('mascot-lab-fps-$fps');
  static Key gestureKey(MascotGesture gesture) =>
      Key('mascot-lab-gesture-${gesture.name}');
  static Key exerciseKey(MascotExercise exercise) =>
      Key('mascot-lab-exercise-${exercise.name}');
  static Key expressionKey(MascotExpression expression) =>
      Key('mascot-lab-expression-${expression.name}');
  static Key morphKey(String name) => Key('mascot-lab-morph-$name');

  @override
  ConsumerState<MascotLabScreen> createState() => _MascotLabScreenState();
}

class _MascotLabScreenState extends ConsumerState<MascotLabScreen> {
  late final MascotController _controller;
  Timer? _statsTimer;

  @override
  void initState() {
    super.initState();
    _controller = MascotController(ref.read(mascotEngineFactoryProvider)());
    unawaited(_controller.start());
    if (_controller.engine.isSupported) {
      _statsTimer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => _controller.refreshStats(),
      );
    }
  }

  @override
  void dispose() {
    _statsTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenType = context.screenType;
    final side = AppLayout.horizontalPaddingFor(screenType);
    final stage = _Stage(controller: _controller);
    final controls = _Controls(controller: _controller);

    return AppResponsiveScaffold(
      maxWidth: AppLayout.dashboardMaxWidth,
      leading: IconButton(
        tooltip: '뒤로',
        onPressed:
            () => context.canPop() ? context.pop() : context.go(AppRoutes.home),
        icon: const Icon(Icons.arrow_back),
      ),
      title: const Text('캐릭터 실험실'),
      body:
          screenType == ScreenType.desktop
              ? Padding(
                padding: EdgeInsets.fromLTRB(side, AppSpacing.xl, side, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                        child: stage,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xl),
                    Expanded(flex: 6, child: controls),
                  ],
                ),
              )
              : LayoutBuilder(
                builder: (context, constraints) {
                  final stageHeight = (constraints.maxHeight * 0.42).clamp(
                    200.0,
                    460.0,
                  );
                  return Column(
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          side,
                          AppSpacing.md,
                          side,
                          0,
                        ),
                        child: SizedBox(height: stageHeight, child: stage),
                      ),
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: side),
                          child: controls,
                        ),
                      ),
                    ],
                  );
                },
              ),
    );
  }
}

/// The framed picture of the character.
class _Stage extends StatelessWidget {
  const _Stage({required this.controller});

  final MascotController controller;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: MascotLabScreen.stageKey,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.homeSage,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: MascotView(controller: controller),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.controller});

  final MascotController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final ready = controller.isReady;
        final morphGroups = groupMascotMorphs(controller.morphs);
        return ListView(
          padding: const EdgeInsets.only(
            top: AppSpacing.lg,
            bottom: AppLayout.bodyBottomPadding,
          ),
          children: [
            const Text(
              '버튼과 슬라이더를 움직이면 캐릭터가 바로 따라 해요. '
              '마우스를 움직이면 눈이 따라와요.',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
                height: 1.5,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            _Section(
              title: '기분',
              trailing: TextButton(
                key: MascotLabScreen.resetKey,
                onPressed:
                    ready
                        ? () => controller.applyMood(MascotMood.neutral)
                        : null,
                child: const Text('표정 초기화'),
              ),
              child: Wrap(
                spacing: AppSpacing.xs,
                children: [
                  for (final mood in MascotMood.values)
                    MascotChoicePill(
                      key: MascotLabScreen.moodKey(mood),
                      label: mood.label,
                      selected: controller.mood == mood,
                      onTap: ready ? () => controller.applyMood(mood) : null,
                    ),
                ],
              ),
            ),
            _Section(
              title: '몸짓',
              child: Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final gesture in MascotGesture.values)
                    OutlinedButton(
                      key: MascotLabScreen.gestureKey(gesture),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, AppLayout.minTouchHeight),
                      ),
                      onPressed:
                          ready && controller.gestures.contains(gesture)
                              ? () => controller.play(gesture)
                              : null,
                      child: Text(gesture.label),
                    ),
                ],
              ),
            ),
            _Section(
              title: '따라 하기 운동',
              trailing:
                  controller.exercise == null
                      ? null
                      : TextButton(
                        key: MascotLabScreen.exerciseStopKey,
                        onPressed: controller.stopExercise,
                        child: const Text('멈추기'),
                      ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _exerciseStatus(controller),
                    key: MascotLabScreen.exerciseStatusKey,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                      height: 1.5,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    children: [
                      for (final exercise in MascotExercise.values)
                        MascotChoicePill(
                          key: MascotLabScreen.exerciseKey(exercise),
                          label: exercise.label,
                          selected: controller.exercise == exercise,
                          onTap:
                              ready && controller.exercises.contains(exercise)
                                  ? () => controller.startExercise(exercise)
                                  : null,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            _Section(
              title: '보이는 범위',
              child: Wrap(
                spacing: AppSpacing.xs,
                children: [
                  for (final framing in MascotFraming.values)
                    MascotChoicePill(
                      key: MascotLabScreen.framingKey(framing),
                      label: framing.label,
                      selected: controller.framing == framing,
                      onTap:
                          ready ? () => controller.setFraming(framing) : null,
                    ),
                ],
              ),
            ),
            for (final group in MascotExpressionGroup.values)
              if (controller.expressions.any((e) => e.group == group))
                _Section(
                  title: group.label,
                  child: Column(
                    children: [
                      for (final expression in controller.expressions)
                        if (expression.group == group)
                          _SliderRow(
                            key: MascotLabScreen.expressionKey(expression),
                            label: expression.label,
                            value: controller.expressionValue(expression),
                            onChanged:
                                (value) =>
                                    controller.setExpression(expression, value),
                          ),
                    ],
                  ),
                ),
            if (controller.morphs.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                child: ExpansionTile(
                  key: MascotLabScreen.morphsKey,
                  tilePadding: EdgeInsets.zero,
                  shape: const Border(),
                  collapsedShape: const Border(),
                  title: Text(
                    '세부 얼굴 조절 (${controller.morphs.length}개)',
                    style: _sectionTitleStyle,
                  ),
                  subtitle: const Text(
                    '볼, 입, 눈썹을 하나씩 따로 움직여요.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  children: [
                    for (final entry in morphGroups.entries) ...[
                      Padding(
                        padding: const EdgeInsets.only(
                          top: AppSpacing.sm,
                          bottom: AppSpacing.xxs,
                        ),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            entry.key.label,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      for (final name in entry.value)
                        _SliderRow(
                          key: MascotLabScreen.morphKey(name),
                          label: mascotMorphLabel(name),
                          value: controller.morphValue(name),
                          onChanged:
                              (value) => controller.setMorph(name, value),
                        ),
                    ],
                  ],
                ),
              ),
            _Section(
              title: '무게',
              child: _StatsPanel(controller: controller, enabled: ready),
            ),
          ],
        );
      },
    );
  }
}

/// What the exercise section says above its buttons: how to use it, or
/// the exercise being shown and how far the character has got.
String _exerciseStatus(MascotController controller) {
  final exercise = controller.exercise;
  if (exercise == null) {
    return '동작을 누르면 햄스터가 보여 줘요. 같이 따라 해 보세요.';
  }
  final count = controller.exerciseCount;
  final progress = count == 0 ? '준비' : '$count / ${exercise.reps}';
  return '${exercise.label} (${exercise.amount}) · $progress';
}

const _sectionTitleStyle = TextStyle(
  color: AppColors.homeInk,
  fontSize: 16,
  fontWeight: FontWeight.w700,
);

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 40,
            child: Row(
              children: [
                Expanded(child: Text(title, style: _sectionTitleStyle)),
                if (trailing != null) trailing!,
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          child,
        ],
      ),
    );
  }
}

/// A named slider from 0 to 1 with its value on the right.
class _SliderRow extends StatelessWidget {
  const _SliderRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppLayout.minTouchHeight,
      child: Row(
        children: [
          SizedBox(
            width: 124,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 14,
              ),
            ),
          ),
          Expanded(
            child: Slider(
              value: value,
              activeColor: AppColors.coral,
              onChanged: onChanged,
            ),
          ),
          SizedBox(
            width: 36,
            child: Text(
              value.toStringAsFixed(2),
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// How heavy the character is to draw right now, and the frame-rate limit.
class _StatsPanel extends StatelessWidget {
  const _StatsPanel({required this.controller, required this.enabled});

  final MascotController controller;
  final bool enabled;

  static final _integer = NumberFormat.decimalPattern('en');

  List<(String, String)> _rows(MascotStats stats) => [
    ('1초에 그리는 횟수', '${stats.fps.toStringAsFixed(0)}번'),
    ('한 번 그릴 때 계산 시간', '${stats.cpuMsPerFrame.toStringAsFixed(1)} ms'),
    ('삼각형 수', '${_integer.format(stats.triangles)}개'),
    ('그림 크기', '${stats.bufferWidth} × ${stats.bufferHeight} px'),
    ('캐릭터를 만드는 데 걸린 시간', '${stats.loadMs.toStringAsFixed(0)} ms'),
    if (stats.jsHeapMb != null)
      ('페이지가 쓰는 메모리', '${stats.jsHeapMb!.toStringAsFixed(0)} MB'),
  ];

  @override
  Widget build(BuildContext context) {
    final stats = controller.stats;
    return Column(
      key: MascotLabScreen.statsKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                '1초에 최대 몇 번 그릴지',
                style: TextStyle(color: AppColors.textPrimary, fontSize: 14),
              ),
            ),
            for (final fps in const [30, 60]) ...[
              const SizedBox(width: AppSpacing.xs),
              MascotChoicePill(
                key: MascotLabScreen.fpsKey(fps),
                label: '$fps',
                selected: controller.maxFps == fps,
                onTap: enabled ? () => controller.setMaxFps(fps) : null,
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (stats == null)
          const Text(
            '캐릭터가 뜨면 측정값이 나와요.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          )
        else
          for (final (label, value) in _rows(stats))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  Text(
                    value,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}
