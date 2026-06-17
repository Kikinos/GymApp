-- GymLog initial schema migration

-- Profiles (extends Supabase Auth)
CREATE TABLE profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  username TEXT UNIQUE NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Routines (workout templates)
CREATE TABLE routines (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  description TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Exercises in routine (ordered)
CREATE TABLE routine_exercises (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  routine_id UUID NOT NULL REFERENCES routines(id) ON DELETE CASCADE,
  exercise_id TEXT NOT NULL,
  exercise_name TEXT NOT NULL,
  exercise_gif_url TEXT,
  order_index INTEGER NOT NULL,
  default_sets INTEGER DEFAULT 3,
  default_reps INTEGER DEFAULT 10,
  default_weight NUMERIC(6,2)
);

-- Completed workout sessions
CREATE TABLE workout_sessions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  routine_id UUID REFERENCES routines(id) ON DELETE SET NULL,
  routine_name TEXT NOT NULL,
  started_at TIMESTAMPTZ NOT NULL,
  finished_at TIMESTAMPTZ,
  duration_seconds INTEGER,
  notes TEXT
);

-- Logged sets
CREATE TABLE logged_sets (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  session_id UUID NOT NULL REFERENCES workout_sessions(id) ON DELETE CASCADE,
  exercise_id TEXT NOT NULL,
  exercise_name TEXT NOT NULL,
  set_number INTEGER NOT NULL,
  reps INTEGER NOT NULL,
  weight NUMERIC(6,2),
  rpe INTEGER CHECK (rpe BETWEEN 1 AND 10),
  logged_at TIMESTAMPTZ DEFAULT NOW()
);

-- Personal records (auto-updated by trigger)
CREATE TABLE personal_records (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  exercise_id TEXT NOT NULL,
  exercise_name TEXT NOT NULL,
  max_weight NUMERIC(6,2),
  max_reps INTEGER,
  achieved_at TIMESTAMPTZ NOT NULL,
  UNIQUE(user_id, exercise_id)
);

-- Indexes
CREATE INDEX idx_routines_user_id ON routines(user_id);
CREATE INDEX idx_routine_exercises_routine_id ON routine_exercises(routine_id, order_index);
CREATE INDEX idx_workout_sessions_user_id ON workout_sessions(user_id);
CREATE INDEX idx_logged_sets_session_id ON logged_sets(session_id);
CREATE INDEX idx_personal_records_user_id ON personal_records(user_id);

-- Updated_at trigger for routines
CREATE OR REPLACE FUNCTION update_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER routines_updated_at
  BEFORE UPDATE ON routines
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- Auto-create profile on signup
CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO profiles (id, username)
  VALUES (NEW.id, 'user_' || substr(NEW.id::text, 1, 8));
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION handle_new_user();

-- Personal record trigger
CREATE OR REPLACE FUNCTION update_personal_record()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO personal_records (user_id, exercise_id, exercise_name, max_weight, max_reps, achieved_at)
  SELECT
    ws.user_id,
    NEW.exercise_id,
    NEW.exercise_name,
    NEW.weight,
    NEW.reps,
    NOW()
  FROM workout_sessions ws WHERE ws.id = NEW.session_id
  ON CONFLICT (user_id, exercise_id) DO UPDATE
    SET max_weight = GREATEST(COALESCE(personal_records.max_weight, 0), COALESCE(EXCLUDED.max_weight, 0)),
        max_reps = CASE
          WHEN COALESCE(EXCLUDED.max_weight, 0) >= COALESCE(personal_records.max_weight, 0)
          THEN GREATEST(COALESCE(personal_records.max_reps, 0), EXCLUDED.max_reps)
          ELSE personal_records.max_reps
        END,
        exercise_name = EXCLUDED.exercise_name,
        achieved_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

CREATE TRIGGER after_set_logged
  AFTER INSERT ON logged_sets
  FOR EACH ROW EXECUTE FUNCTION update_personal_record();

-- RLS
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE routines ENABLE ROW LEVEL SECURITY;
ALTER TABLE routine_exercises ENABLE ROW LEVEL SECURITY;
ALTER TABLE workout_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE logged_sets ENABLE ROW LEVEL SECURITY;
ALTER TABLE personal_records ENABLE ROW LEVEL SECURITY;

-- Profiles policies
CREATE POLICY "Users can view own profile" ON profiles FOR SELECT USING (auth.uid() = id);
CREATE POLICY "Users can update own profile" ON profiles FOR UPDATE USING (auth.uid() = id);

-- Routines policies
CREATE POLICY "Users see own routines" ON routines FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Users insert own routines" ON routines FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Users update own routines" ON routines FOR UPDATE USING (auth.uid() = user_id);
CREATE POLICY "Users delete own routines" ON routines FOR DELETE USING (auth.uid() = user_id);

-- Routine exercises policies (via routine ownership)
CREATE POLICY "Users see own routine exercises" ON routine_exercises FOR SELECT
  USING (EXISTS (SELECT 1 FROM routines r WHERE r.id = routine_id AND r.user_id = auth.uid()));
CREATE POLICY "Users insert own routine exercises" ON routine_exercises FOR INSERT
  WITH CHECK (EXISTS (SELECT 1 FROM routines r WHERE r.id = routine_id AND r.user_id = auth.uid()));
CREATE POLICY "Users update own routine exercises" ON routine_exercises FOR UPDATE
  USING (EXISTS (SELECT 1 FROM routines r WHERE r.id = routine_id AND r.user_id = auth.uid()));
CREATE POLICY "Users delete own routine exercises" ON routine_exercises FOR DELETE
  USING (EXISTS (SELECT 1 FROM routines r WHERE r.id = routine_id AND r.user_id = auth.uid()));

-- Workout sessions policies
CREATE POLICY "Users see own sessions" ON workout_sessions FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Users insert own sessions" ON workout_sessions FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Users update own sessions" ON workout_sessions FOR UPDATE USING (auth.uid() = user_id);
CREATE POLICY "Users delete own sessions" ON workout_sessions FOR DELETE USING (auth.uid() = user_id);

-- Logged sets policies (via session ownership)
CREATE POLICY "Users see own logged sets" ON logged_sets FOR SELECT
  USING (EXISTS (SELECT 1 FROM workout_sessions ws WHERE ws.id = session_id AND ws.user_id = auth.uid()));
CREATE POLICY "Users insert own logged sets" ON logged_sets FOR INSERT
  WITH CHECK (EXISTS (SELECT 1 FROM workout_sessions ws WHERE ws.id = session_id AND ws.user_id = auth.uid()));
CREATE POLICY "Users update own logged sets" ON logged_sets FOR UPDATE
  USING (EXISTS (SELECT 1 FROM workout_sessions ws WHERE ws.id = session_id AND ws.user_id = auth.uid()));
CREATE POLICY "Users delete own logged sets" ON logged_sets FOR DELETE
  USING (EXISTS (SELECT 1 FROM workout_sessions ws WHERE ws.id = session_id AND ws.user_id = auth.uid()));

-- Personal records policies
CREATE POLICY "Users see own PRs" ON personal_records FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Users insert own PRs" ON personal_records FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Users update own PRs" ON personal_records FOR UPDATE USING (auth.uid() = user_id);
