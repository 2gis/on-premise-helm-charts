# Развёртывание

> **Важно.** Перед установкой убедитесь, что все внешние зависимости развёрнуты и доступны
> (PostgreSQL, S3, Kafka, Redis, Elasticsearch, ClickHouse, Cassandra, Platform ID (OIDC)) либо развёрните группу `infra`
> встроенными чартами `services/infra/` (для тестовых окружений).

### Фильтрация по сервисам и группам

Каждый сервис помечен лейблами `service` и `group`. Это позволяет развернуть только нужные сервисы или группу:

```bash
# развернуть только license
helmfile -e <env> -f $HELMFILE_VALUES/deploy/<env>.yaml.gotmpl apply --selector service=license

# развернуть всю инфраструктуру
helmfile -e <env> -f $HELMFILE_VALUES/deploy/<env>.yaml.gotmpl apply --selector group=infra

# развернуть несколько сервисов
helmfile -e <env> -f $HELMFILE_VALUES/deploy/<env>.yaml.gotmpl apply --selector service=license --selector service=keys
```

Группы: `infra`, `core`, `pro`, `citylens`, `api-platform`.

### Порядок и параллельность деплоя (слои и треки)

`deploy/<env>.yaml.gotmpl` - корневой entrypoint; его `helmfiles:` - упорядоченный
список шагов: следующий шаг стартует только после полного завершения предыдущего.
Внутри шага параллельность и порядок задаются двумя приёмами:

- **Ссылка на директорию** (`path: .../services/infra/sandbox-infra`) - все файлы
  директории мержатся в один state, релизы деплоятся параллельно (пул воркеров
  `--concurrency=<N>`).
- **Ссылка на файл** (`path: .../services/core/keys.yaml.gotmpl`) - отдельный state,
  то есть строгий последовательный барьер.

> `needs` действует только внутри одного state; между файлами (даже в одной
> директории) он не работает. Для межсервисного порядка используйте треки.
>
> Барьеры упорядочивают **применение**, но не перерендеривают environment-values:
> значения окружения (например, ключ партнёра) фиксируются при построении state,
> до начала применения. Если релиз-хук меняет их по ходу прогона, читающий их
> релиз в этом же вызове получит устаревшее значение - ставьте его отдельным
> вызовом (пример - sandbox-профиль, шаг 5 из [sandbox-профиля](sandbox.md)).

Рекомендуемая схема - **слои и треки**. Слой = директория дорожек; слой N+1
стартует после готовности слоя N; дорожки внутри слоя параллельны. Дорожка -
ссылка на сервис-файл или последовательная цепочка.

```yaml
# deploy/<env>.yaml.gotmpl - корень: слои по порядку
helmfiles:
- path: {{ .Values.basePath }}/services/infra/traefik.yaml.gotmpl
- path: {{ .Values.valuesPath }}/deploy/layers/base
- path: {{ .Values.valuesPath }}/deploy/layers/core
- path: {{ .Values.valuesPath }}/deploy/layers/api-platform
- path: {{ .Values.valuesPath }}/deploy/layers/pro-citylens
```

```yaml
# deploy/layers/api-platform/catalog-raster.yaml.gotmpl - дорожка-цепочка:
# raster-js-api стартует после catalog
helmfiles:
- path: {{ .Values.basePath }}/services/api-platform/catalog.yaml.gotmpl
- path: {{ .Values.basePath }}/services/api-platform/raster-js-api.yaml.gotmpl
```

Готовый пример: `installer/helmfile/example/deploy/layered.yaml.gotmpl` +
`installer/helmfile/example/deploy/layers/` (запускается как обычно - с `-e <env>`).

Замечания:

- `--concurrency=N` ограничивает ширину пула воркеров **внутри** state (0 - без
  ограничения); на слабых кластерах снижайте (напр. `--concurrency=4`).
- Ссылка на директорию тянет **все** её файлы, включая опциональные (например,
  `services/api-platform/search-api-v8.yaml.gotmpl`); при необходимости
  перечисляйте файлы явно.
- Запись `helmfiles:` со своими `selectors:` определяет релизы своего поддерева сама - CLI-селектор
  (`-l`) для неё игнорируется. Пример: `selectors: [service!=tiles-multi]` + CLI `-l service=tiles-multi`
  → деплоится `tiles-api-raster`, а не запрошенный `tiles-multi`. Целевой прогон может молча
  развернуть не те релизы, поэтому мы не рекомендуем вложенные `selectors:`.

### 1. Базовые сервисы (Core)

Состав группы `core`:

| Сервис | Описание | Инфраструктура | Сервисы |
|---|---|---|---|
| License | Управление лицензиями 2GIS | S3 | - |
| Keys | Управление API-ключами | PostgreSQL, S3, Redis (опц.), Kafka (опц.) | Platform ID (обязателен: OIDC включён по умолчанию) |
| Platform ID | Аутентификация пользователей (OIDC) | PostgreSQL | - |
| Platform Manager | Веб-интерфейс и API-платформа | PostgreSQL, S3, Redis | Platform ID (OIDC) |
| Styles API | Хранение и отдача стилей карт | S3 | - |
| Update Manager | Управление обновлениями манифестов | PostgreSQL, S3 | Keys |

Установите группу `core` (keys и platform-id не зависят от лицензии):

```bash
helmfile -e <env> -f $HELMFILE_VALUES/deploy/<env>.yaml.gotmpl apply --selector group=core
```

> **Масштабирование Platform ID.** При `replicaCount > 1` включите sticky-сессии, иначе авторизация
> будет теряться между репликами Keycloak: либо аннотации ingress
> (`nginx.ingress.kubernetes.io/affinity: cookie` + `session-cookie-*`), либо chart-native
> `service.sessionAffinity: ClientIP`.

**Лицензия.** Поведение зависит от типа лицензии (`license.type` в values сервиса license):

- **Online (Internet, `license.type: 4`)** - сервис сам запрашивает лицензию у DataGateway при
  старте и периодически её обновляет; ручных действий не требуется.
- **Offline** - при первом запуске pod license не стартует, это ожидаемое поведение. Получите
  файл лицензии:

  ```bash
  docker run --rm \
    -v $(pwd)/dgctl-config.yaml:/dgctl-config.yaml \
    --user $(id -u):$(id -g) \
    2gis/dgctl:3 \
    license --config=/dgctl-config.yaml
  ```

  и повторно примените релиз:

  ```bash
  helmfile -e <env> -f $HELMFILE_VALUES/deploy/<env>.yaml.gotmpl apply --selector service=license
  ```

Подробнее: [Get License](https://docs.2gis.com/on-premise-api-platform/installation#get-license).

Проверьте статус лицензии: [License](https://docs.2gis.com/on-premise-api-platform/installation#check-license-status).

**API-ключи.** При первой установке bootstrap-джоб keys автоматически создаёт партнёра по умолчанию,
подписку и API-ключ — отдельных действий не требуется. Ключ нужен для работы сервисов; как его
посмотреть и использовать — [Создайте API-ключ](https://docs.2gis.com/on-premise-api-platform/installation#create-api-key).

**Platform ID.** Войдите в Platform ID admin console и перегенерируйте client secrets для каждого realm. Обновите их в env-specific values сервисов.

### 2. API-платформа

Состав группы `api-platform`:

| Сервис | Описание | Инфраструктура | Сервисы |
|---|---|---|---|
| Stat Receiver + Stat API (опц.) | Сбор статистики вызовов API | ClickHouse, Kafka | - |
| Traffic Proxy (опц.) | Прокси для API пробок | - | - |
| MapGL JS API | API картографических движков | - | Keys API, Traffic Proxy (опц.) |
| Tiles API | Тайловый сервер | S3, Cassandra | License, Keys API, Stat Receiver (опц.) |
| Static API (опц.) | Статические изображения карт | - | Tiles API, License, Keys API (опц.) |
| Styles API (опц.) | Управление стилями карт | PostgreSQL, S3 | - |
| Search API | Поиск мест, геокодирование, подсказки | S3 | - |
| Search API v8 (опц.) | Новая версия Search API | S3 | - |
| Raster JS API | Растровые карты (Leaflet) | - | Tiles API, Catalog API, Keys API |
| Catalog API | Каталог данных | PostgreSQL + PostGIS, S3 | License |
| Navi-Castle | Распределение данных для маршрутизации | S3, Kafka (опц.) | - |
| Navi-Back | Построение маршрутов | Kafka (опц.), S3 (опц.) | Navi-Castle, License, Traffic Proxy (опц.) |
| Navi-Attractor | Привязка точек к графику (генерируется из navi-rules) | Kafka (опц.), S3 (опц.) | Navi-Back |
| Navi-Splitter (опц.) | Разделение маршрутов (генерируется из navi-rules) | - | Navi-Back |
| Navi-Router | Проксирование запросов навигации | - | Navi-Back, Keys API |
| Navi-Front | Frontend для API навигации | - | Navi-Router |
| Navi Async Matrix (опц.) | Асинхронная матрица расстояний | PostgreSQL, Kafka, S3 | Navi-Castle, Keys API |
| Navi VRP Solver + VRP Task Manager (опц.) | Решение задачи маршрутизации транспорта | PostgreSQL, Kafka, S3 | Navi-Castle, Navi-Front, Keys API |
| Navi Restrictions (опц.) | Ограничения проезда | PostgreSQL | Navi-Castle, Navi-Back |
| Platform Manager | Веб-интерфейс управления платформой | - | Platform ID (OIDC), Keys API, License |

```bash
helmfile -e <env> -f $HELMFILE_VALUES/deploy/<env>.yaml.gotmpl apply --selector group=api-platform
```

Если все параметры настроены правильно, платформа установится с первого раза.

Проверьте работоспособность:

**API карт:**
- [MapGL JS API](https://docs.2gis.com/on-premise-api-platform/installation#test-mapgl-js-api)
- [Tiles API](https://docs.2gis.com/on-premise-api-platform/installation#test-tiles-api)
- [Static API](https://docs.2gis.com/on-premise-api-platform/installation#test-static-api)
- [Styles API](https://docs.2gis.com/on-premise-api-platform/installation#test-styles-api)

**API поиска:** [общая проверка](https://docs.2gis.com/on-premise-api-platform/installation#test-search)
- Places API
- Geocoder API
- Suggest API
- Categories API
- Regions API

**API навигации:**
- [Navi-Castle](https://docs.2gis.com/on-premise-api-platform/installation#test-navi-castle)
- [Navi-Back](https://docs.2gis.com/on-premise-api-platform/installation#test-navi-back)
- [Navi-Splitter](https://docs.2gis.com/on-premise-api-platform/installation#test-navi-splitter)
- [Navi-Router](https://docs.2gis.com/on-premise-api-platform/installation#test-navi-router)
- [Navi-Front](https://docs.2gis.com/on-premise-api-platform/installation#test-navi-front)
- [Distance Matrix Async API](https://docs.2gis.com/on-premise-api-platform/installation#test-distance-matrix-async-api)
- [Restrictions API](https://docs.2gis.com/on-premise-api-platform/installation#test-restrictions-api)
- [VRP Solver + VRP Task Manager (TSP API)](https://docs.2gis.com/api/navigation/tsp/overview)

**Сервис статистики:**
- [Stat Receiver](https://docs.2gis.com/on-premise-api-platform/installation#test-stat-collection-service)

**Другие сервисы:**
- [Traffic Proxy](https://docs.2gis.com/on-premise-api-platform/installation#test-traffic-proxy)
- [Менеджер Платформы](https://docs.2gis.com/on-premise-api-platform/installation#test-pm)

**Менеджер Платформы.** После установки настройте аутентификацию пользователей через Platform ID (OIDC). В Platform ID создайте client для Platform Manager и укажите client secret в env-specific values. Подробнее: [настройка аутентификации](https://docs.2gis.com/on-premise-api-platform/installation#install-pm).

**Мобильный SDK.** Мобильные SDK (iOS, Android, Flutter) являются клиентскими библиотеками и не развёртываются в Kubernetes. Для их подключения используйте `vendor-config.json` с адресами ваших On-Premise сервисов.

### 3. Pro (опционально)

Состав группы `pro`:

| Сервис | Описание | Инфраструктура | Сервисы |
|---|---|---|---|
| Pro API | Бэкенд 2ГИС Про (API, Permissions, Tasks) | PostgreSQL, S3, Elasticsearch, Kafka, Redis | Catalog API, Navi-Front, Search API, License, Platform ID (опц.) |
| Pro UI | Веб-интерфейс 2ГИС Про | S3 | Pro API, MapGL JS API |

```bash
helmfile -e <env> -f $HELMFILE_VALUES/deploy/<env>.yaml.gotmpl apply --selector group=pro
```

Настройка и проверка работоспособности:
- [Проверка](https://docs.2gis.com/on-premise-pro/install/installation#test)
- [Настройка аутентификации](https://docs.2gis.com/on-premise-pro/install/authentication)

### 4. Citylens (опционально)

Состав группы `citylens`:

| Сервис | Описание | Инфраструктура | Сервисы |
|---|---|---|---|
| CityLens API + Routes API | API Ситискан (съёмка, треки, планирование маршрутов) | PostgreSQL + PostGIS, S3, Kafka | MapGL JS API, Tiles API, Pro API, Navi-Front, Keys API, Platform ID (опц.) |
| CityLens Routes UI | Веб-интерфейс планирования маршрутов Ситискан | - | CityLens Routes API, Catalog API, MapGL JS API, Platform ID (OIDC) |

```bash
helmfile -e <env> -f $HELMFILE_VALUES/deploy/<env>.yaml.gotmpl apply --selector group=citylens
```

Настройка и проверка работоспособности:
- [Проверка](https://docs.2gis.com/on-premise-citylens/install/installation#test)
- [Настройка аутентификации](https://docs.2gis.com/on-premise-citylens/install/authentication)

## Обновление

Обновление сервисов и данных выполняется в несколько шагов: определиться с версией, загрузить/обновить артефакты, применить их через helmfile.

### 1. Обновление версии сервисов

Вручную менять файлы вне директории `example/` не рекомендуется. Чтобы перейти на новую версию, используйте один из способов:

- **Поднять версию конкретного компонента для конкретного окружения** - задайте её в конфигурации окружения (директория `example/`); перед этим обязательно ознакомьтесь с изменениями версии (Breaking Changes);
- **Обновить installer целиком** - выполните `git pull` этого репозитория на целевую версию (тег) или `master`; версии компонентов обновятся автоматически.

Версия данных (манифест) обновляется автоматически на шаге 2 (`dgctl pull --generate-values`), вручную править её не нужно.

### 2. Загрузка актуальных артефактов (данных и образов)

Стандартный контур (с доступом к реестру/S3) выполняется готовым скриптом `installer/dgctl/pull.sh` (см. [installer/dgctl/README.md](../dgctl/README.md)):

```bash
${HELMFILE_BASE}/../dgctl/pull.sh dgctl-config-sandbox.yaml
```

Скрипт вызывает `dgctl pull --generate-values --apps-to-registry`: обновляет данные (новый `manifest`) и образы в реестре, записывает актуальные значения в `installer/dgctl/auto_values/<component>/general.yaml`.
Если выполнять команду вручную, обязательно монтируйте `-v $(pwd)/values:/values`, иначе сгенерированный `general.yaml` удаляется после запуска:

```bash
docker run --rm \
  -v $(pwd)/dgctl-config.yaml:/dgctl-config.yaml \
  -v $(pwd)/values:/values \
  --user $(id -u):$(id -g) \
  2gis/dgctl:3 \
  pull --config=/dgctl-config.yaml --apps-to-registry --generate-values
```

Проверить список манифестов можно `dgctl manifest list`; очистку старых манифестов выполняет `installer/dgctl/manifest_cleanup.sh`.
Подробнее о загрузке артефактов: [Fetch Installation Artifacts](https://docs.2gis.com/on-premise-api-platform/installation#fetch-artifacts).

Изолированный контур (без доступа к сети/реестру):

- используйте двуххостовую схему из `installer/dgctl-fs/` (`dgctl pull` на хосте с интернетом → перенос директории → `dgctl restore`);
- скопируйте сгенерированные `installer/dgctl-fs/values/<component>/general.yaml` в `installer/dgctl/auto_values/<component>/general.yaml` (номер манифеста там уже актуальный, вручную не правится; см. [installer/dgctl-fs/README.md](../dgctl-fs/README.md)).

### 3. Применение обновлений через helmfile

`helmfile apply` идемпотентен: он применяет и устанавливает, и обновляет релизы. Достаточно повторно выполнить те же команды, что при установке, целиком или по группам/сервисам:

```bash
helmfile -e <env> -f $HELMFILE_VALUES/deploy/<env>.yaml.gotmpl apply --selector group=infra
helmfile -e <env> -f $HELMFILE_VALUES/deploy/<env>.yaml.gotmpl apply --selector group=core
helmfile -e <env> -f $HELMFILE_VALUES/deploy/<env>.yaml.gotmpl apply --selector group=api-platform
```

Подробнее о сценариях обновления сервисов и данных (через `helm`): [Updating services and datasets](https://docs.2gis.com/on-premise-api-platform/overview/lifecycle#update-services-and-datasets).

## Дополнительные возможности

**Хуки (presync / postsync).** Для каждого сервиса можно добавить helmfile-хуки,
которые выполняются до или после развёртывания. Это позволяет автоматизировать
ручные действия - создание топиков Kafka, генерацию токенов, импорт данных.
Формат и подключение описаны в [installer/helmfile/example/hooks/README.md](../helmfile/example/hooks/README.md);
сервис-шаблон релиза подключает файл `hooks/<группа>/<сервис>/<env>.yaml.gotmpl`
автоматически, если он существует. Рабочие примеры: `hooks/core/keys/sandbox.yaml.gotmpl`
(создаёт ключ партнёра и записывает его в values окружения),
`hooks/infra/minio/sandbox.yaml.gotmpl` (загружает данные через `dgctl pull`).

> Хук выполняется во время прогона: если он меняет values-файлы окружения, другие релизы этого же
> вызова получат их старое содержимое (см. [«Порядок и параллельность деплоя»](#порядок-и-параллельность-деплоя-слои-и-треки) выше) - читающий релиз
> ставьте отдельным вызовом.
