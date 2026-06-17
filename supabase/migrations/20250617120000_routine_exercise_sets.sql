-- Per-set plan data for routine exercises (weight/reps per row).
ALTER TABLE routine_exercises
  ADD COLUMN IF NOT EXISTS sets JSONB NOT NULL DEFAULT '[]'::jsonb;
