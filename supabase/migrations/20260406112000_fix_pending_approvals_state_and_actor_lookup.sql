-- Ensure approval lifecycle supports consumed status and deterministic actor lookups.

DO $$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conrelid = 'pending_approvals'::regclass
      AND conname = 'pending_approvals_status_check'
  ) THEN
    EXECUTE 'ALTER TABLE pending_approvals DROP CONSTRAINT pending_approvals_status_check';
  END IF;

  ALTER TABLE pending_approvals
    ADD CONSTRAINT pending_approvals_status_check
    CHECK (status IN ('pending', 'approved', 'denied', 'consumed'));

  IF NOT EXISTS (
    SELECT 1
    FROM pg_attribute
    WHERE attrelid = 'pending_approvals'::regclass
      AND attname = 'actor_agent_id'
      AND NOT attisdropped
  ) THEN
    ALTER TABLE pending_approvals
      ADD COLUMN actor_agent_id UUID REFERENCES agents(id);
  END IF;
END $$;

-- Keep actor_agent_id backfilled from existing actor names where possible.
UPDATE pending_approvals pa
SET actor_agent_id = a.id
FROM agents a
WHERE pa.actor_agent_id IS NULL
  AND a.name = pa.actor;

CREATE INDEX IF NOT EXISTS idx_pending_approvals_actor_agent_id ON pending_approvals (actor_agent_id);
