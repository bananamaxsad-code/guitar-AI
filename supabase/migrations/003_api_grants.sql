-- Hosted projects may give both API roles extra privileges by default.
-- Reset only Guitar AI relations. RLS continues to enforce row ownership.
revoke all privileges on table
  public.learning_modules, public.lessons, public.lesson_exercises,
  public.chords, public.chord_voicings, public.achievements,
  public.profiles, public.user_preferences, public.instruments,
  public.practice_sessions, public.exercise_attempts, public.skill_mastery,
  public.feedback_events, public.user_achievements, public.daily_goals,
  public.calibration_profiles, public.coach_limits
from public, anon, authenticated;

grant select on table
  public.learning_modules, public.lessons, public.lesson_exercises,
  public.chords, public.chord_voicings, public.achievements
to authenticated;

grant select, insert, update, delete on table
  public.profiles, public.user_preferences, public.instruments,
  public.practice_sessions, public.exercise_attempts, public.skill_mastery,
  public.feedback_events, public.user_achievements, public.daily_goals,
  public.calibration_profiles
to authenticated;
