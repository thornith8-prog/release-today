bool isLikelyNetworkError(Object? error) {
  if (error == null) return false;
  final msg = error.toString().toLowerCase();
  return msg.contains('socketexception') ||
      msg.contains('failed host lookup') ||
      msg.contains('network is unreachable') ||
      msg.contains('connection refused') ||
      msg.contains('connection reset') ||
      msg.contains('connection closed') ||
      msg.contains('timed out') ||
      msg.contains('timeoutexception') ||
      msg.contains('clientexception') ||
      msg.contains('offline') ||
      msg.contains('no internet') ||
      msg.contains('handshake');
}

bool shouldAutoRetryOnRecovery({
  required bool hasError,
  required bool isLoading,
  required int itemCount,
  required bool isOnline,
}) {
  if (!isOnline || isLoading) return false;
  return hasError || itemCount == 0;
}
