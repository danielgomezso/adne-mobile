# ADNE SQLite data model

The [SVG](erd.svg) and [PNG](erd.png) diagrams show the nine tables defined in [schema.sql](schema.sql). SQLite enables foreign-key enforcement at connection time.

```mermaid
erDiagram
  careers ||--o{ courses : owns
  academic_cycles ||--o{ courses : contains
  courses ||--o{ rubrics : defines
  rubrics ||--o{ evaluations : groups
  courses o|--o{ schedule_blocks : links
  student_profile {
    INTEGER id PK
    TEXT full_name
    TEXT student_number
    TEXT email
    REAL passing_grade
  }
  careers {
    INTEGER id PK
    TEXT name
    TEXT institution
    TEXT notes
    TEXT plan_url
  }
  academic_cycles {
    INTEGER id PK
    TEXT name
    TEXT start_date
    TEXT end_date
    INTEGER archived
  }
  courses {
    INTEGER id PK
    TEXT name
    TEXT code
    INTEGER career_id FK
    INTEGER cycle_id FK
    REAL passing_grade
  }
  rubrics {
    INTEGER id PK
    INTEGER course_id FK
    TEXT name
    REAL weight
    INTEGER expected_count
  }
  evaluations {
    INTEGER id PK
    INTEGER rubric_id FK
    TEXT name
    TEXT date
    REAL total_points
    REAL earned_points
    INTEGER reminder
    INTEGER reminder_minute
    TEXT notes
  }
  schedule_blocks {
    INTEGER id PK
    INTEGER course_id FK
    TEXT name
    TEXT code
    TEXT room
    INTEGER weekday
    INTEGER start_minute
    INTEGER end_minute
    INTEGER color
    TEXT group_key
  }
  important_documents {
    INTEGER id PK
    TEXT title
    TEXT type
    TEXT content
  }
  settings {
    TEXT key PK
    TEXT value
  }
```

| Rule | Storage behavior |
| --- | --- |
| Student identifier | Migration v2 keeps the previous student ID if populated and otherwise copies the previous national ID into `student_number`. |
| Course relationships | A course requires both a degree and a term. Categories and evaluations cascade on parent deletion. Optional course links on schedule blocks become null. |
| Grades and archiving | A null `earned_points` is pending, while zero is a recorded grade. Archiving validates grades, category weights and expected counts in the same transaction as the update. Archived courses, categories and evaluations are read-only. |
| Evaluation details | SQLite v3 adds `reminder_minute` (0–1439 minutes after local midnight, default 480 for 08:00) and `notes` (empty by default). Existing evaluations retain their reminder setting and grades. |
| Important documents | Standalone records store a required title, one of five type codes, and text content. Users can find them by title, displayed type or content. |
| Preferences and JSON | `settings` holds language, manual theme, scheduled interval, sound and the runner’s best score. Version 3 backups export all nine tables with evaluation reminder times and notes. Version 1 and 2 imports use the evaluation defaults. Version 1 imports also supply an empty documents table and migrate the student identifier. Import validates the dataset transactionally. |
