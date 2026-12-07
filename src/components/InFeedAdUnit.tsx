import { AdPlacementArea } from './DisplayAdSlot';

export function InFeedAdUnit({ occurrenceIndex = 0 }: { occurrenceIndex?: number }) {
  return (
    <AdPlacementArea
      placement="feed"
      slotKey="feed_inline"
      occurrenceIndex={occurrenceIndex}
      slotClassName="px-2.5 py-2 sm:px-3"
    />
  );
}
