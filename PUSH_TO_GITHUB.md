# Репозиторий и заливка изменений

Проект уже лежит на GitHub: **https://github.com/Neetreal/Survivor_Game**
(основная ветка — `main`, текущая работа идёт в ветке `arena/…`).
Этот файл — памятка о том, как выкладывать свежие изменения.

## Каждый раз после работы

```bash
git status                  # что изменилось
git add -A
git commit -m "что сделал"  # короткое описание по-русски
git push                    # в текущую ветку
```

Пароль GitHub для `push` не подходит — нужен **Personal Access Token**
(Settings → Developer settings → Personal access tokens → Tokens (classic) → Generate new token,
галочка `repo`). В поле пароля вставляется токен. Если GitHub подключён через `gh`
или credential helper, токен вводить не нужно.

## Новый компьютер или чистый клон

```bash
git clone https://github.com/Neetreal/Survivor_Game.git
cd Survivor_Game
```

Дальше — Godot: **Import** → выбрать `project.godot` → **F5**. Первый импорт занимает
около минуты: движок пересобирает кэш `.godot/`.

## Чего в репозитории нет и почему

| Чего | Почему |
|---|---|
| `.godot/` | кэш импорта, Godot создаёт его заново при первом открытии |
| `art/` | спрайты генерируются `tools/make_sprites.py` (нужен `pip install pillow`); без них игра работает — все визуалы рисуются фолбэк-фигурами |
| `*.zip`, сборки | лежат в Releases, а не в истории git |
| прогресс игрока | золото, рекорды и настройки хранятся в `user://records.cfg` — вне проекта |

## Релиз

GitHub → **Releases** → **Draft a new release** → тег → *Attach binaries* (zip с проектом) → **Publish**.
Ссылка на релиз постоянная, её удобно давать вместо архива в переписке.
