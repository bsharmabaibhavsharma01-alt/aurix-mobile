import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'ai_types.dart';

/// One HTTP client for the whole app (reuses connections, saves battery).
final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

/// How long to wait for the service to start answering, and for each next
/// piece of a streamed answer. Newer models think before writing, so the
/// first piece can take a while.
const Duration firstByteTimeout = Duration(seconds: 60);
const Duration chunkTimeout = Duration(seconds: 60);

/// Reads a server-sent-events body ("data: {...}" lines) and yields the
/// data part of each event. Stops at "data: [DONE]".
Stream<String> sseData(Stream<List<int>> body) async* {
  final lines = body
      .timeout(chunkTimeout)
      .transform(utf8.decoder)
      .transform(const LineSplitter());
  final buffer = StringBuffer();
  await for (final line in lines) {
    if (line.isEmpty) {
      if (buffer.isNotEmpty) {
        final data = buffer.toString();
        buffer.clear();
        if (data.trim() == '[DONE]') return;
        yield data;
      }
      continue;
    }
    if (line.startsWith(':')) continue; // comment / keep-alive
    if (line.startsWith('data:')) {
      var data = line.substring(5);
      if (data.startsWith(' ')) data = data.substring(1);
      if (buffer.isNotEmpty) buffer.write('\n');
      buffer.write(data);
    }
  }
  if (buffer.isNotEmpty && buffer.toString().trim() != '[DONE]') {
    yield buffer.toString();
  }
}

/// Reads an error body like {"error": {"message": "..."}} if there is one.
String? errorMessageFrom(String body) {
  try {
    final json = jsonDecode(body);
    if (json is Map && json['error'] is Map) {
      final message = (json['error'] as Map)['message'];
      if (message is String && message.trim().isNotEmpty) return message;
    }
    if (json is List && json.isNotEmpty) {
      return errorMessageFrom(jsonEncode(json.first));
    }
  } catch (_) {}
  return null;
}

/// Turns an HTTP error status into a message fit for the user.
AiException errorForStatus(String service, int status, String body) {
  final detail = errorMessageFrom(body) ?? '';
  final lower = detail.toLowerCase();
  if (status == 400 &&
      (lower.contains('api key') || lower.contains('api_key'))) {
    return AiException(
      AiErrorKind.badKey,
      '$service says the API key is not valid. Check it in Settings.',
      statusCode: status,
    );
  }
  if (status == 401 || status == 403) {
    final why = detail.isEmpty
        ? ''
        : ' ($status: ${detail.length > 160 ? '${detail.substring(0, 160)}…' : detail})';
    return AiException(
      AiErrorKind.badKey,
      '$service did not accept the API key. Check it in Settings.$why',
      statusCode: status,
    );
  }
  if (status == 429) {
    return AiException(
      AiErrorKind.rateLimited,
      '$service\'s free limit is used up for now. Try again in a minute.',
      statusCode: status,
    );
  }
  if (status == 404) {
    return AiException(
      AiErrorKind.unknown,
      '$service could not find the AI model.',
      statusCode: status,
    );
  }
  if (status >= 500) {
    return AiException(
      AiErrorKind.server,
      '$service is having trouble right now. Try again soon.',
      statusCode: status,
    );
  }
  return AiException(
    AiErrorKind.unknown,
    detail.isEmpty
        ? '$service could not answer (error $status).'
        : '$service could not answer: $detail',
    statusCode: status,
  );
}

/// Turns connection problems into AiExceptions; passes others through.
Object mapNetworkError(String service, Object error) {
  if (error is AiException) return error;
  if (error is TimeoutException) {
    return AiException(
      AiErrorKind.timeout,
      '$service took too long to answer. Check your internet and try again.',
    );
  }
  if (error is SocketException ||
      error is HandshakeException ||
      error is http.ClientException ||
      error is HttpException) {
    return AiException(
      AiErrorKind.network,
      'No internet connection, or $service could not be reached.',
    );
  }
  return AiException(AiErrorKind.unknown, '$service: $error');
}
