import '../models/models.dart';

const MemorySettings kDefaultMemorySettings = MemorySettings(
  memoryEnabled: true,
  personalizationStrength: 0.5,
  retainDays: 90,
  allowCrossSession: true,
  explicitInterests: [],
  blockedTopics: [],
);

const List<int> kRetentionPresetDays = [7, 30, 90, 180, 365];
const int kMaxMemoryTags = 30;
const int kMaxMemoryTagLength = 60;

class RankedMemoryEntry {
  const RankedMemoryEntry({
    required this.label,
    required this.weight,
    required this.percent,
  });

  final String label;
  final double weight;
  final int percent;
}

enum MemoryTagAddError { empty, duplicate, limit }

class MemoryTagAddResult {
  const MemoryTagAddResult({
    required this.list,
    required this.added,
    this.error,
  });

  final List<String> list;
  final bool added;
  final MemoryTagAddError? error;
}

class MemorySettingsRequest {
  const MemorySettingsRequest({
    required this.query,
    required this.body,
  });

  final Map<String, Object> query;
  final Map<String, Object> body;
}

double clampPersonalizationStrength(double value) {
  if (!value.isFinite) return kDefaultMemorySettings.personalizationStrength;
  final clamped = value.clamp(0.0, 1.0);
  return (clamped * 100).round() / 100.0;
}

int clampRetainDays(int value) {
  return value.clamp(1, 365);
}

String normalizeMemoryTag(String raw) {
  final collapsed = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (collapsed.length <= kMaxMemoryTagLength) return collapsed;
  return collapsed.substring(0, kMaxMemoryTagLength);
}

MemoryTagAddResult addMemoryTag(
  List<String> list,
  String raw, {
  int maxItems = kMaxMemoryTags,
}) {
  final cleaned = normalizeMemoryTag(raw);
  if (cleaned.isEmpty) {
    return MemoryTagAddResult(
      list: list,
      added: false,
      error: MemoryTagAddError.empty,
    );
  }
  final lower = cleaned.toLowerCase();
  if (list.any((item) => item.toLowerCase() == lower)) {
    return MemoryTagAddResult(
      list: list,
      added: false,
      error: MemoryTagAddError.duplicate,
    );
  }
  if (list.length >= maxItems) {
    return MemoryTagAddResult(
      list: list,
      added: false,
      error: MemoryTagAddError.limit,
    );
  }
  return MemoryTagAddResult(
    list: [...list, cleaned],
    added: true,
  );
}

List<String> removeMemoryTag(List<String> list, String target) {
  final lower = target.toLowerCase();
  return list.where((item) => item.toLowerCase() != lower).toList();
}

bool isMemorySettingsDirty(MemorySettings current, MemorySettings initial) {
  if (current.memoryEnabled != initial.memoryEnabled) return true;
  if (current.allowCrossSession != initial.allowCrossSession) return true;
  if (clampPersonalizationStrength(current.personalizationStrength) !=
      clampPersonalizationStrength(initial.personalizationStrength)) {
    return true;
  }
  if (clampRetainDays(current.retainDays) !=
      clampRetainDays(initial.retainDays)) {
    return true;
  }
  if (current.explicitInterests.length != initial.explicitInterests.length) {
    return true;
  }
  if (current.blockedTopics.length != initial.blockedTopics.length) {
    return true;
  }
  for (var i = 0; i < current.explicitInterests.length; i += 1) {
    if (current.explicitInterests[i] != initial.explicitInterests[i]) {
      return true;
    }
  }
  for (var i = 0; i < current.blockedTopics.length; i += 1) {
    if (current.blockedTopics[i] != initial.blockedTopics[i]) {
      return true;
    }
  }
  return false;
}

MemorySettingsRequest buildMemorySettingsRequest(MemorySettings settings) {
  final strength =
      clampPersonalizationStrength(settings.personalizationStrength);
  final retainDays = clampRetainDays(settings.retainDays);
  final interests = settings.explicitInterests
      .map(normalizeMemoryTag)
      .where((s) => s.isNotEmpty)
      .toList();
  final blocked = settings.blockedTopics
      .map(normalizeMemoryTag)
      .where((s) => s.isNotEmpty)
      .toList();

  return MemorySettingsRequest(
    query: {
      'memory_enabled': settings.memoryEnabled,
      'personalization_strength': strength,
      'retain_days': retainDays,
      'allow_cross_session': settings.allowCrossSession,
    },
    body: {
      'explicit_interests': interests,
      'blocked_topics': blocked,
    },
  );
}

String formatStrengthPercent(double strength) {
  final clamped = clampPersonalizationStrength(strength);
  return '${(clamped * 100).round()}%';
}

List<RankedMemoryEntry> toRankedMemoryWeights(
  Map<String, double> weights, {
  int limit = 12,
}) {
  final entries = weights.entries
      .where((e) => e.key.trim().isNotEmpty && e.value.isFinite && e.value > 0)
      .map((e) => MapEntry(e.key.trim(), e.value))
      .toList()
    ..sort((a, b) {
      final cmp = b.value.compareTo(a.value);
      return cmp != 0 ? cmp : a.key.compareTo(b.key);
    });

  final top = entries.take(limit).toList();
  if (top.isEmpty) return const [];

  final maxWeight = top.first.value;
  final denom = maxWeight > 1 ? maxWeight : 1.0;

  return top.map((entry) {
    final roundedWeight = (entry.value * 100).round() / 100.0;
    final pct = ((entry.value / denom) * 100).round().clamp(4, 100);
    return RankedMemoryEntry(
      label: entry.key,
      weight: roundedWeight,
      percent: pct,
    );
  }).toList();
}

String formatWeightLabel(double weight) {
  if (!weight.isFinite || weight <= 0) return '0%';
  if (weight <= 1) {
    return '${(weight * 100).round()}%';
  }
  if (weight == weight.roundToDouble()) {
    return weight.round().toString();
  }
  return weight.toStringAsFixed(1);
}
