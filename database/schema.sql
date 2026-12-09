CREATE TABLE student_profile (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  full_name TEXT NOT NULL CHECK (trim(full_name) <> ''),
  student_number TEXT NOT NULL DEFAULT '',
  email TEXT NOT NULL DEFAULT '',
  passing_grade REAL NOT NULL DEFAULT 70 CHECK (passing_grade BETWEEN 0 AND 100)
);

CREATE TABLE careers (
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL CHECK (trim(name) <> ''),
  institution TEXT NOT NULL DEFAULT '',
  notes TEXT NOT NULL DEFAULT '',
  plan_url TEXT NOT NULL DEFAULT ''
);

CREATE TABLE academic_cycles (
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL CHECK (trim(name) <> ''),
  start_date TEXT NOT NULL CHECK (date(start_date, '+0 days') IS NOT NULL AND date(start_date, '+0 days') = start_date),
  end_date TEXT NOT NULL CHECK (date(end_date, '+0 days') IS NOT NULL AND date(end_date, '+0 days') = end_date AND end_date >= start_date),
  archived INTEGER NOT NULL DEFAULT 0 CHECK (archived IN (0, 1))
);

CREATE TABLE courses (
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL CHECK (trim(name) <> ''),
  code TEXT NOT NULL DEFAULT '',
  career_id INTEGER NOT NULL REFERENCES careers(id) ON DELETE RESTRICT,
  cycle_id INTEGER NOT NULL REFERENCES academic_cycles(id) ON DELETE RESTRICT,
  passing_grade REAL NOT NULL CHECK (passing_grade BETWEEN 0 AND 100)
);

CREATE TABLE rubrics (
  id INTEGER PRIMARY KEY,
  course_id INTEGER NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
  name TEXT NOT NULL CHECK (trim(name) <> ''),
  weight REAL NOT NULL CHECK (weight > 0 AND weight <= 100),
  expected_count INTEGER CHECK (expected_count > 0)
);

CREATE TABLE evaluations (
  id INTEGER PRIMARY KEY,
  rubric_id INTEGER NOT NULL REFERENCES rubrics(id) ON DELETE CASCADE,
  name TEXT NOT NULL CHECK (trim(name) <> ''),
  date TEXT NOT NULL CHECK (date(date, '+0 days') IS NOT NULL AND date(date, '+0 days') = date),
  total_points REAL NOT NULL CHECK (total_points > 0),
  earned_points REAL CHECK (earned_points BETWEEN 0 AND total_points),
  reminder INTEGER NOT NULL DEFAULT 0 CHECK (reminder IN (0, 1)),
  reminder_minute INTEGER NOT NULL DEFAULT 480 CHECK (reminder_minute BETWEEN 0 AND 1439),
  notes TEXT NOT NULL DEFAULT ''
);

CREATE TABLE schedule_blocks (
  id INTEGER PRIMARY KEY,
  course_id INTEGER REFERENCES courses(id) ON DELETE SET NULL,
  name TEXT NOT NULL CHECK (trim(name) <> ''),
  code TEXT NOT NULL DEFAULT '',
  room TEXT NOT NULL DEFAULT '',
  weekday INTEGER NOT NULL CHECK (weekday BETWEEN 1 AND 6),
  start_minute INTEGER NOT NULL CHECK (start_minute BETWEEN 420 AND 1260 AND start_minute % 60 = 0),
  end_minute INTEGER NOT NULL CHECK (end_minute BETWEEN 470 AND 1310 AND end_minute % 60 = 50 AND end_minute > start_minute),
  color INTEGER NOT NULL CHECK (color BETWEEN 4278190080 AND 4294967295),
  group_key TEXT NOT NULL,
  UNIQUE (group_key, weekday)
);

CREATE TABLE important_documents (
  id INTEGER PRIMARY KEY,
  title TEXT NOT NULL CHECK (trim(title) <> ''),
  type TEXT NOT NULL CHECK (type IN ('web', 'note', 'study_plan', 'regulation', 'other')),
  content TEXT NOT NULL DEFAULT ''
);

CREATE TABLE settings (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL
);

CREATE TABLE non_academic_tasks (
  id INTEGER PRIMARY KEY,
  title TEXT NOT NULL CHECK (trim(title) <> ''),
  description TEXT,
  task_date TEXT NOT NULL CHECK (date(task_date, '+0 days') IS NOT NULL AND date(task_date, '+0 days') = task_date),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')) CHECK (datetime(created_at) IS NOT NULL)
);

CREATE INDEX courses_career ON courses(career_id);
CREATE INDEX courses_cycle ON courses(cycle_id);
CREATE INDEX rubrics_course ON rubrics(course_id);
CREATE INDEX evaluations_rubric ON evaluations(rubric_id);
CREATE INDEX evaluations_date ON evaluations(date);
CREATE INDEX schedule_course ON schedule_blocks(course_id);
CREATE INDEX schedule_overlap ON schedule_blocks(weekday, start_minute, end_minute);
