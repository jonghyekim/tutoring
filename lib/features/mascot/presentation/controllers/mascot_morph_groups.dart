/// Part of the face a fine control ("morph") of the character moves.
enum MascotMorphGroup {
  brow('눈썹'),
  eye('눈'),
  cheek('볼'),
  nose('코'),
  jaw('턱'),
  mouth('입'),
  tongue('혀'),
  ear('귀'),
  whole('얼굴 전체'),
  other('기타');

  const MascotMorphGroup(this.label);

  final String label;
}

/// The hamster names its fine controls the way face tracking (ARKit,
/// MediaPipe) does: the face part first, then the movement, then the side,
/// for example `cheekPuffLeft`. The list is `MORPH_NAMES` in
/// `web/mascot/hamster.js`. Names that start differently land in
/// [MascotMorphGroup.other].
const _parts = {
  'brow': MascotMorphGroup.brow,
  'eye': MascotMorphGroup.eye,
  'cheek': MascotMorphGroup.cheek,
  'nose': MascotMorphGroup.nose,
  'jaw': MascotMorphGroup.jaw,
  'mouth': MascotMorphGroup.mouth,
  'tongue': MascotMorphGroup.tongue,
  'ear': MascotMorphGroup.ear,
  'face': MascotMorphGroup.whole,
};

/// What each control does, in words that fit under its group's title.
/// Left and right are the character's own.
const _labels = {
  'browDownLeft': '왼쪽 내리기',
  'browDownRight': '오른쪽 내리기',
  'browInnerUp': '안쪽 올리기',
  'browOuterUpLeft': '왼쪽 바깥 올리기',
  'browOuterUpRight': '오른쪽 바깥 올리기',
  'eyeBlinkLeft': '왼쪽 감기',
  'eyeBlinkRight': '오른쪽 감기',
  'eyeSquintLeft': '왼쪽 웃는 눈',
  'eyeSquintRight': '오른쪽 웃는 눈',
  'eyeWideLeft': '왼쪽 크게 뜨기',
  'eyeWideRight': '오른쪽 크게 뜨기',
  'cheekPuff': '양쪽 부풀리기',
  'cheekPuffLeft': '왼쪽 부풀리기',
  'cheekPuffRight': '오른쪽 부풀리기',
  'cheekSquintLeft': '왼쪽 올리기',
  'cheekSquintRight': '오른쪽 올리기',
  'noseSneerLeft': '왼쪽 찡긋',
  'noseSneerRight': '오른쪽 찡긋',
  'jawOpen': '벌리기',
  'jawLeft': '왼쪽으로',
  'jawRight': '오른쪽으로',
  'mouthSmileLeft': '왼쪽 웃기',
  'mouthSmileRight': '오른쪽 웃기',
  'mouthFrownLeft': '왼쪽 내리기',
  'mouthFrownRight': '오른쪽 내리기',
  'mouthStretchLeft': '왼쪽 늘이기',
  'mouthStretchRight': '오른쪽 늘이기',
  'mouthPucker': '오므리기',
  'mouthFunnel': '동그랗게',
  'mouthLeft': '왼쪽으로',
  'mouthRight': '오른쪽으로',
  'tongueOut': '내밀기',
  'earDownLeft': '왼쪽 눕히기',
  'earDownRight': '오른쪽 눕히기',
  'faceSquash': '납작하게',
  'faceStretch': '길쭉하게',
};

final _upperCase = RegExp('[A-Z]');

MascotMorphGroup mascotMorphGroupOf(String name) {
  for (final entry in _parts.entries) {
    final part = entry.key;
    // `eyeBlinkLeft` belongs to `eye`, but `eyelash` would not.
    if (name.length > part.length &&
        name.startsWith(part) &&
        _upperCase.matchAsPrefix(name, part.length) != null) {
      return entry.value;
    }
  }
  return MascotMorphGroup.other;
}

/// Short Korean label for a morph the hamster has, otherwise the morph's
/// own name.
String mascotMorphLabel(String name) => _labels[name] ?? name;

/// [names] sorted into groups, in the order of [MascotMorphGroup.values].
/// Groups without a morph are left out.
Map<MascotMorphGroup, List<String>> groupMascotMorphs(Iterable<String> names) {
  final grouped = <MascotMorphGroup, List<String>>{};
  for (final group in MascotMorphGroup.values) {
    final members = [
      for (final name in names)
        if (mascotMorphGroupOf(name) == group) name,
    ];
    if (members.isNotEmpty) grouped[group] = members;
  }
  return grouped;
}
