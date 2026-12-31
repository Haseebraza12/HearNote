import 'dart:convert';
import 'package:flutter/services.dart';
import '../domain/speech_engine.dart';

/// TinyASR v10 emits sentence commits and a revisable open sentence.
class TinyTranscript {
  final _committed = <String>[];
  List<String> _partial = [];

  String apply(String json) {
    for (final event in jsonDecode(json) as List) {
      List<String> words(String key) => [
        for (final word in event[key] as List)
          "${word['join'] == true ? '' : ' '}${word['text']}",
      ];
      switch (event['type']) {
        case 'replace':
        case 'commit':
          if (event['type'] == 'replace') _committed.clear();
          _committed.addAll(words('words'));
          _partial = [];
        case 'partial':
          _partial = [...words('open'), ...words('tail')];
      }
    }
    return [..._committed, ..._partial].join().trim();
  }
}

class TinyAsrEngine implements SpeechEngine, SpeechSettings {
  static const _channel = MethodChannel('listencare/tinyasr');
  int _session = 0;
  void Function(SpeechUpdate)? _result;
  late void Function(String) _error;
  late TinyTranscript _text;

  @override
  Future<bool> initialize({
    required void Function(String) onStatus,
    required void Function(String) onError,
  }) async {
    _error = onError;
    _channel.setMethodCallHandler((call) async {
      if (call.arguments['id'] != _session || _result == null) return;
      if (call.method == 'events') {
        _result!(SpeechUpdate(_text.apply(call.arguments['data'] as String)));
      } else if (call.method == 'failed') {
        _result = null;
        _error('tiny_audio');
      }
    });
    return true;
  }

  @override
  Future<List<String>> locales() async =>
      CaptionLanguage.values.map((l) => l.preferredLocale).toList();

  @override
  Future<void> listen({
    required String locale,
    required bool offline,
    required void Function(SpeechUpdate) onResult,
  }) async {
    _text = TinyTranscript();
    _result = onResult;
    final id = ++_session;
    try {
      await _channel.invokeMethod<void>('start', {
        'lang': locale.split(RegExp('[-_]')).first,
        'id': id,
      });
    } catch (_) {
      if (id == _session) _result = null;
      rethrow;
    }
  }

  @override
  Future<void> stop() async {
    final events = await _channel.invokeMethod<String>('stop');
    final result = _result;
    _result = null;
    if (events != null && result != null) {
      final words = _text.apply(events);
      if (words.isEmpty) throw StateError('no_match');
      result(SpeechUpdate(words, isFinal: true));
    }
  }

  @override
  Future<void> cancel() async {
    _session++;
    _result = null;
    await _channel.invokeMethod<void>('cancel');
  }

  @override
  Future<void> openSettings() => _channel.invokeMethod<void>('settings');
}
