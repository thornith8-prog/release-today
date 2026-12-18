export function isBotServiceComingSoonStatus(
  statusCode: number | null | undefined,
): boolean {
  return statusCode === 500 || statusCode === 502;
}
