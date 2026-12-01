-- MONOVA server database, version 2: farm records (crop lots, labour, teams, the recycle bin) for signed-in owners.
-- Rules:
--  * Each farm record is one item (a customer, field, crop period, person, group, labour job or bin item) stored as JSON.
--  * The id is made on the server from the owner and the record key ("kind:id"), so every phone maps a record to the same row.
--  * version counts changes to a record. A phone must send the version it last saw; a different version is a conflict.
--  * Records are never really deleted: deleted = true marks them.
--  * change_log lists every change in order, so phones can pull only what is new.

ALTER TABLE change_log DROP CONSTRAINT IF EXISTS change_log_entity_check;
ALTER TABLE change_log ADD CONSTRAINT change_log_entity_check CHECK (entity IN ('customer', 'bill', 'payment', 'edit', 'farm'));

CREATE TABLE IF NOT EXISTS farm_records (
  owner_id    text        NOT NULL,
  id          uuid        NOT NULL,
  record_key  text        NOT NULL,
  version     bigint      NOT NULL,
  deleted     boolean     NOT NULL DEFAULT false,
  data        jsonb       NOT NULL,
  updated_at  timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (owner_id, id),
  CHECK (length(record_key) BETWEEN 1 AND 200)
);
