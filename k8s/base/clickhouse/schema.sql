-- Analytics events: the app records every write here. Must match app/analytics.py.
CREATE TABLE IF NOT EXISTS campus.events
(
    ts      DateTime64(3, 'UTC'),
    action  LowCardinality(String),
    item_id UInt64,
    owner   String
)
ENGINE = MergeTree
ORDER BY (ts, action);
