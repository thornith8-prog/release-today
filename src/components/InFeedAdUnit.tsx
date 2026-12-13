import { AdPlacementArea } from './DisplayAdSlot';

export function InFeedAdUnit({
  occurrenceIndex = 0,
  eligible = true,
}: {
  occurrenceIndex?: number;
  eligible?: boolean;
}) {
  return (
    <AdPlacementArea
      placement="feed"
      slotKey="feed_inline"
      occurrenceIndex={occurrenceIndex}
      eligible={eligible}
      slotClassName="px-2.5 py-2 sm:px-3"
    />
  );
}
