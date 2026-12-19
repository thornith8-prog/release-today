/// Returns true when the Telegram bot status endpoint (`/api/bot/status`)
/// responds with an unavailable server error (`500` or `502`) and the Agent
/// screen should present the centered "Coming Soon" screen.
bool isBotServiceComingSoonStatus(int? statusCode) {
  return statusCode == 500 || statusCode == 502;
}
