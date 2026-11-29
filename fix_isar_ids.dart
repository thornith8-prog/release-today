#!/usr/bin/env dart
// ignore_for_file: avoid_print

import 'dart:io';

void main() {
  final files = [
    'lib/data/models/setting.g.dart',
    'lib/data/models/article_native.g.dart',
    'lib/data/models/partner_native.g.dart',
  ];

  for (final file in files) {
    final content = File(file).readAsStringSync();
    // Replace the large schema IDs with smaller ones
    var fixed = content
        .replaceAll('id: 2542600759502230801,', 'id: 1,')
        .replaceAll('id: 6169444064746062836,', 'id: 2,')
        .replaceAll('id: -3297241103356304691,', 'id: 3,')
        .replaceAll('id: 2849477555030470394,', 'id: 4,')
        .replaceAll('id: -4531738702237480523,', 'id: 5,')
        .replaceAll('id: 7309125563364222884,', 'id: 6,');

    File(file).writeAsStringSync(fixed);
    print('Fixed: $file');
  }

  print('All Isar schema IDs patched to JavaScript-safe values!');
}