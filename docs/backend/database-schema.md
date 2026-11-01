# HomeLearn: схема PostgreSQL

Статус: **подтверждена**. Схема применяется миграцией `V1__initial_schema.sql` в `bilim_al_back`.

Первичные ключи — `UUID`, если не указано другое. Время — `TIMESTAMPTZ`. Миграции выполняет Flyway.

## Диаграмма

```mermaid
erDiagram
  users ||--o| students : "профиль"
  users ||--o| teachers : "профиль"
  users ||--o{ refresh_tokens : "имеет"
  users ||--o{ notifications : "получает"
  users ||--o{ school_classes : "руководит"
  school_classes ||--o{ students : "содержит"
  teachers ||--o{ teacher_subjects : ""
  subjects ||--o{ teacher_subjects : ""
  teachers ||--o{ teacher_classes : ""
  school_classes ||--o{ teacher_classes : ""
  teachers ||--o{ teacher_students : ""
  students ||--o{ teacher_students : ""
  students ||--o{ lessons : ""
  teachers ||--o{ lessons : ""
  subjects ||--o{ lessons : ""
  teachers ||--o{ assignments : "выдаёт"
  subjects ||--o{ assignments : ""
  assignments ||--o{ assignment_recipients : ""
  students ||--o{ assignment_recipients : ""
  assignment_recipients ||--o{ submissions : "попытки"
  lessons ||--o| home_visits : ""
  students ||--o{ home_visits : ""
  teachers ||--o{ home_visits : ""
  students ||--o{ messages : ""
  teachers ||--o{ messages : ""
  subjects ||--o{ study_materials : ""
  teachers ||--o{ study_materials : ""
```

## Таблицы

### `users`
| Поле | Тип | Ограничения |
|---|---|---|
| `id` | UUID | PK |
| `phone` | VARCHAR(15) | NOT NULL |
| `password_hash` | VARCHAR(100) | NOT NULL, BCrypt |
| `role` | VARCHAR(10) | NOT NULL, CHECK: `ADMIN`, `TEACHER`, `STUDENT` |
| `full_name` | VARCHAR(150) | NOT NULL |
| `avatar_file_id` | VARCHAR(64) | NULL, UNIQUE |
| `failed_login_count` | INT | NOT NULL, DEFAULT 0 |
| `locked_until` | TIMESTAMPTZ | NULL |
| `created_at` | TIMESTAMPTZ | NOT NULL |
| `deleted_at` | TIMESTAMPTZ | NULL, мягкое удаление |

Индекс: `UNIQUE (phone) WHERE deleted_at IS NULL`. Номер удалённого пользователя можно выдать снова.

### `refresh_tokens`
| Поле | Тип | Ограничения |
|---|---|---|
| `id` | UUID | PK |
| `user_id` | UUID | FK `users`, ON DELETE CASCADE |
| `family_id` | UUID | NOT NULL, цепочка замен |
| `token_hash` | CHAR(64) | NOT NULL, UNIQUE, SHA-256 |
| `expires_at` | TIMESTAMPTZ | NOT NULL |
| `revoked_at` | TIMESTAMPTZ | NULL |
| `created_at` | TIMESTAMPTZ | NOT NULL |

Индексы: `(user_id)`, `(family_id)`.

### `school_classes`
| Поле | Тип | Ограничения |
|---|---|---|
| `id` | UUID | PK |
| `name` | VARCHAR(50) | NOT NULL, UNIQUE |
| `curator_user_id` | UUID | NULL, FK `users`, ON DELETE SET NULL |
| `created_at` | TIMESTAMPTZ | NOT NULL |

### `subjects`
| Поле | Тип | Ограничения |
|---|---|---|
| `id` | UUID | PK |
| `name` | VARCHAR(100) | NOT NULL |
| `deleted_at` | TIMESTAMPTZ | NULL |

Индекс: `UNIQUE (name) WHERE deleted_at IS NULL`.

### `students`
| Поле | Тип | Ограничения |
|---|---|---|
| `user_id` | UUID | PK, FK `users`, ON DELETE RESTRICT |
| `class_id` | UUID | NULL, FK `school_classes`, ON DELETE SET NULL |
| `school` | VARCHAR(150) | NOT NULL |
| `education_form` | VARCHAR(50) | NOT NULL |
| `health_status` | VARCHAR(200) | NOT NULL |
| `attendance_percentage` | SMALLINT | NOT NULL, CHECK 0–100 |
| `academic_performance` | VARCHAR(100) | NOT NULL |
| `home_address` | VARCHAR(300) | NOT NULL, DEFAULT `''` |
| `latitude` | NUMERIC(9,6) | NULL, CHECK −90…90 |
| `longitude` | NUMERIC(9,6) | NULL, CHECK −180…180 |

Ограничение: координаты заданы обе или ни одной. Индекс: `(class_id)`.

### `teachers`
| Поле | Тип | Ограничения |
|---|---|---|
| `user_id` | UUID | PK, FK `users`, ON DELETE RESTRICT |
| `email` | VARCHAR(150) | NULL |
| `position` | VARCHAR(150) | NOT NULL |
| `working_hours` | VARCHAR(100) | NOT NULL |
| `consultation_hours` | VARCHAR(100) | NOT NULL |

Поле `communication_style` из SQLite не переносится: в формах его нельзя изменить, а на экранах оно не показывается.

### Назначения
| Таблица | Поля | Ключи |
|---|---|---|
| `teacher_subjects` | `teacher_id`, `subject_id` | Составной PK, FK с CASCADE, индекс `(subject_id)` |
| `teacher_classes` | `teacher_id`, `class_id` | Составной PK, FK с CASCADE, индекс `(class_id)` |
| `teacher_students` | `teacher_id`, `student_id` | Составной PK, FK с CASCADE, индекс `(student_id)` |

### `lessons`
| Поле | Тип | Ограничения |
|---|---|---|
| `id` | UUID | PK |
| `student_id` | UUID | FK `students`, ON DELETE RESTRICT |
| `teacher_id` | UUID | FK `teachers`, ON DELETE RESTRICT |
| `subject_id` | UUID | FK `subjects`, ON DELETE RESTRICT |
| `lesson_date` | DATE | NOT NULL |
| `start_time` | TIME | NOT NULL |
| `end_time` | TIME | NOT NULL, CHECK позже `start_time` |
| `topic` | VARCHAR(200) | NOT NULL, DEFAULT `''` |
| `lesson_format` | VARCHAR(50) | NOT NULL |

Индексы: `(student_id, lesson_date, start_time)`, `(teacher_id, lesson_date, start_time)`.

Дата и время хранятся раздельно, без часового пояса: школа одна и работает по одному времени.

### `assignments`
| Поле | Тип | Ограничения |
|---|---|---|
| `id` | UUID | PK |
| `teacher_id` | UUID | FK `teachers`, ON DELETE RESTRICT |
| `subject_id` | UUID | FK `subjects`, ON DELETE RESTRICT |
| `title` | VARCHAR(200) | NOT NULL |
| `description` | TEXT | NOT NULL |
| `due_date` | DATE | NOT NULL |
| `issued_at` | TIMESTAMPTZ | NOT NULL |

Индекс: `(teacher_id, due_date)`.

### `assignment_recipients`
| Поле | Тип | Ограничения |
|---|---|---|
| `assignment_id` | UUID | PK, FK `assignments`, ON DELETE CASCADE |
| `student_id` | UUID | PK, FK `students`, ON DELETE RESTRICT |
| `status` | VARCHAR(10) | NOT NULL, CHECK: `NEW`, `SUBMITTED`, `RETURNED`, `GRADED` |
| `grade` | SMALLINT | NULL, CHECK 0–100 |
| `teacher_comment` | TEXT | NULL |

Индексы: `(student_id, status)`, `(assignment_id, status)`.

Ограничение: при статусе `GRADED` поле `grade` обязательно.

### `submissions`
| Поле | Тип | Ограничения |
|---|---|---|
| `id` | UUID | PK |
| `assignment_id` | UUID | NOT NULL |
| `student_id` | UUID | NOT NULL |
| `attempt_number` | INT | NOT NULL |
| `answer` | TEXT | NOT NULL |
| `submitted_at` | TIMESTAMPTZ | NOT NULL |
| `teacher_feedback` | TEXT | NULL |
| `grade` | SMALLINT | NULL, CHECK 0–100 |

FK: `(assignment_id, student_id)` на `assignment_recipients`, ON DELETE CASCADE. Уникальность: `(assignment_id, student_id, attempt_number)`.

### `home_visits`
| Поле | Тип | Ограничения |
|---|---|---|
| `id` | UUID | PK |
| `lesson_id` | UUID | NOT NULL, UNIQUE, FK `lessons`, ON DELETE RESTRICT |
| `student_id` | UUID | FK `students`, ON DELETE RESTRICT |
| `teacher_id` | UUID | FK `teachers`, ON DELETE RESTRICT |
| `address` | VARCHAR(300) | NOT NULL, адрес на момент выезда |
| `latitude` | NUMERIC(9,6) | NOT NULL |
| `longitude` | NUMERIC(9,6) | NOT NULL |
| `status` | VARCHAR(12) | NOT NULL, CHECK: шесть статусов |
| `departed_at`, `arrived_at`, `left_at` | TIMESTAMPTZ | NULL |
| `arrival_verification` | VARCHAR(6) | NULL, CHECK: `GPS`, `MANUAL` |
| `arrival_distance_m` | NUMERIC(8,1) | NULL |
| `comment`, `outcome_reason` | TEXT | NULL |
| `updated_at` | TIMESTAMPTZ | NOT NULL |

Индексы: `(teacher_id, status)`, `(student_id)`.

Адрес копируется намеренно: журнал должен показывать, куда был выезд, даже если ученик потом переедет. Дата и время берутся из связанного урока.

### `messages`
| Поле | Тип | Ограничения |
|---|---|---|
| `id` | UUID | PK |
| `student_id` | UUID | FK `students`, ON DELETE RESTRICT |
| `teacher_id` | UUID | FK `teachers`, ON DELETE RESTRICT |
| `sender_user_id` | UUID | FK `users`, ON DELETE RESTRICT |
| `body` | VARCHAR(4000) | NOT NULL |
| `created_at` | TIMESTAMPTZ | NOT NULL |
| `read_at` | TIMESTAMPTZ | NULL |

Индексы: `(student_id, teacher_id, created_at)`, `(teacher_id, created_at)`.

### `notifications`
| Поле | Тип | Ограничения |
|---|---|---|
| `id` | UUID | PK |
| `recipient_user_id` | UUID | FK `users`, ON DELETE CASCADE |
| `type` | VARCHAR(20) | NOT NULL |
| `title` | VARCHAR(200) | NOT NULL |
| `body` | TEXT | NOT NULL |
| `related_id` | UUID | NULL |
| `created_at` | TIMESTAMPTZ | NOT NULL |
| `read_at` | TIMESTAMPTZ | NULL |

Индексы: `(recipient_user_id, created_at DESC)` и частичный по непрочитанным `(recipient_user_id) WHERE read_at IS NULL`.

### `study_materials`
| Поле | Тип | Ограничения |
|---|---|---|
| `id` | UUID | PK |
| `subject_id` | UUID | FK `subjects`, ON DELETE RESTRICT |
| `teacher_id` | UUID | NULL, FK `teachers`, ON DELETE RESTRICT. NULL означает общий материал |
| `title` | VARCHAR(200) | NOT NULL |
| `description` | TEXT | NOT NULL |
| `material_type` | VARCHAR(50) | NOT NULL |
| `created_at` | TIMESTAMPTZ | NOT NULL |

Индекс: `(teacher_id)`.

### `parent_meetings`
| Поле | Тип | Ограничения |
|---|---|---|
| `id` | UUID | PK |
| `title` | VARCHAR(200) | NOT NULL |
| `description` | TEXT | NOT NULL |
| `meeting_date` | DATE | NOT NULL |
| `start_time` | TIME | NOT NULL |
| `location` | VARCHAR(200) | NOT NULL |
| `created_at` | TIMESTAMPTZ | NOT NULL |

Индекс: `(meeting_date)`.

### `school_news`
| Поле | Тип | Ограничения |
|---|---|---|
| `id` | UUID | PK |
| `title` | VARCHAR(200) | NOT NULL |
| `body` | TEXT | NOT NULL |
| `published_at` | TIMESTAMPTZ | NOT NULL |

Индекс: `(published_at DESC)`.

## Проверка требований

| Требование | Как выполнено |
|---|---|
| Нет дублирования | Имя, телефон и фото только в `users`; текст задания в одной строке; название предмета только в `subjects`. Намеренная копия: адрес в журнале выездов |
| Удаление не теряет данные | Пользователи удаляются мягко, учебные таблицы ссылаются на них через `ON DELETE RESTRICT` |
| Индексы | Заданы для расписания, заданий, назначений, сообщений и уведомлений |
| Пароли | Только BCrypt-хеш, refresh-токены только как SHA-256 |

## Что не переносится из SQLite

| Таблица или поле | Причина |
|---|---|
| `parents`, `students.parent_id` | Родитель использует аккаунт ученика |
| `app_session` | Заменяется `refresh_tokens` |
| `activity_events` | Нет экрана |
| `school_reports` | Решение 10 |
| `students.class_name`, `curator_name` | Вычисляются по связям |
| `teachers.subject`, `teachers.phone` | Заменены связями и `users.phone` |
| `teachers.communication_style` | Не редактируется и не показывается |
| `home_visits.is_demo` | Демо-данные только в тестовом окружении |
| `lessons.icon_type`, `assignments.icon_type` | Вычисляются сервером по предмету |
