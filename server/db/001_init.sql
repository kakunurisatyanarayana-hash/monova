-- MONOVA server database, version 1: the customer book.
-- Rules:
--  * Every row belongs to one owner (owner_id = the Firebase user id of the account that made it).
--  * Ids are UUIDs made on the phone, so records can be created offline without clashes.
--  * Money is whole paise (bigint). Dates are plain dates (no time zone shift).
--  * Records are never really deleted: deleted = true marks them. History (bill_edits) is append-only.
--  * version counts changes to a record. A phone must send the version it last saw; a different server
--    version means a conflict, which is reported instead of overwriting.
--  * change_log lists every change in order, so phones can pull only what is new.

CREATE TABLE IF NOT EXISTS customers (
  owner_id           text        NOT NULL,
  id                 uuid        NOT NULL,
  name               text        NOT NULL,
  phone              text        NOT NULL DEFAULT '',
  annual_rate_percent numeric(9,4) NOT NULL DEFAULT 0,
  interest_method    text        NOT NULL DEFAULT 'perBill',
  credit_months      integer     NOT NULL DEFAULT 1,
  credit_days        integer     NOT NULL DEFAULT 0,
  party_type         text        NOT NULL DEFAULT 'customer',
  i_owe              boolean     NOT NULL DEFAULT false,
  compound           boolean     NOT NULL DEFAULT false,
  note_base64        text        NOT NULL DEFAULT '',
  note_caption       text        NOT NULL DEFAULT '',
  version            bigint      NOT NULL DEFAULT 1,
  deleted            boolean     NOT NULL DEFAULT false,
  updated_at         timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (owner_id, id),
  CHECK (length(name) BETWEEN 1 AND 200),
  CHECK (interest_method IN ('perBill', 'wholeBill', 'atBillDates')),
  CHECK (party_type IN ('customer', 'person', 'thirdParty')),
  CHECK (credit_months BETWEEN 0 AND 24 AND credit_days BETWEEN 0 AND 30)
);

CREATE TABLE IF NOT EXISTS bills (
  owner_id      text        NOT NULL,
  id            uuid        NOT NULL,
  customer_id   uuid        NOT NULL,
  bill_date     date        NOT NULL,
  biller_name   text        NOT NULL DEFAULT '',
  description   text        NOT NULL DEFAULT '',
  amount_paise  bigint      NOT NULL CHECK (amount_paise >= 0),
  final_paise   bigint      NOT NULL CHECK (final_paise >= 0),
  notes         text        NOT NULL DEFAULT '',
  version       bigint      NOT NULL DEFAULT 1,
  deleted       boolean     NOT NULL DEFAULT false,
  updated_at    timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (owner_id, id),
  FOREIGN KEY (owner_id, customer_id) REFERENCES customers (owner_id, id)
);

CREATE TABLE IF NOT EXISTS payments (
  owner_id      text        NOT NULL,
  id            uuid        NOT NULL,
  customer_id   uuid        NOT NULL,
  bill_id       uuid        NULL,
  pay_date      date        NOT NULL,
  paise         bigint      NOT NULL CHECK (paise >= 0),
  note          text        NOT NULL DEFAULT '',
  version       bigint      NOT NULL DEFAULT 1,
  deleted       boolean     NOT NULL DEFAULT false,
  updated_at    timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (owner_id, id),
  FOREIGN KEY (owner_id, customer_id) REFERENCES customers (owner_id, id)
);

-- Reason and before/after for every change to a bill or payment. Never changed or removed.
CREATE TABLE IF NOT EXISTS bill_edits (
  owner_id      text        NOT NULL,
  id            uuid        NOT NULL,
  target_kind   text        NOT NULL CHECK (target_kind IN ('bill', 'payment')),
  target_id     uuid        NOT NULL,
  at            timestamptz NOT NULL,
  reason        text        NOT NULL,
  before_text   text        NOT NULL DEFAULT '',
  after_text    text        NOT NULL DEFAULT '',
  PRIMARY KEY (owner_id, id)
);

-- Every change, in order. Phones pull with "after = last seq they have".
CREATE TABLE IF NOT EXISTS change_log (
  seq           bigserial   PRIMARY KEY,
  owner_id      text        NOT NULL,
  entity        text        NOT NULL CHECK (entity IN ('customer', 'bill', 'payment', 'edit')),
  entity_id     uuid        NOT NULL,
  version       bigint      NOT NULL,
  created_at    timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS change_log_owner_seq ON change_log (owner_id, seq);

-- Every event a phone has sent. A repeat of the same event id is ignored (safe retries after a lost reply).
CREATE TABLE IF NOT EXISTS applied_events (
  owner_id      text        NOT NULL,
  event_id      uuid        NOT NULL,
  applied_at    timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (owner_id, event_id)
);
