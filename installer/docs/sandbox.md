# Sandbox-пример (kind)

`installer/helmfile/example/environments/sandbox.yaml.gotmpl` + `deploy/sandbox.yaml.gotmpl` - быстрый
kubernetes-ready пример API-платформы (infra + core + api-platform) для локального кластера `kind`.

### Минимальные системные требования (sandbox)

Хост для минимальной конфигурации в kind: **4 vCPU**, **16 GB RAM**.

Диск: на небольшой территории ~25-30 GB (образы в registry ~5 GB +
распакованные в kind ~12 GB + БД/данные ~9 GB); размер данных будет увеличиваться в зависимости от подключенных территорий.

> Образы infra (bitnami: PostgreSQL, Kafka, MinIO, Cassandra, ClickHouse, Elasticsearch) загружаются из
> публичного `docker.io`. Образы 2GIS (core, api-platform) - из локального registry `kind-registry:5000`,
> который заполняется через `dgctl pull --apps-to-registry`.
>
> В отличие от [production-сценария](https://docs.2gis.com/on-premise-api-platform/installation#configure-host-registry),
> где требуется HTTPS-registry с аутентификацией и `imagePullSecrets`, sandbox использует локальный
> HTTP-registry без аутентификации (доверие настраивается скриптом `installer/scripts/kind-up.sh`
> через `hosts.toml` в нодах).
>
> Официальная документация: [Installation](https://docs.2gis.com/on-premise-api-platform/installation).

### Требования

Общие - в [README](../README.md#требования) (Helm, Helmfile, kubectl, sops, лицензионный ключ). Для sandbox
дополнительно: Docker и локальный кластер [kind](https://kind.sigs.k8s.io/)
(версии - в разделе [«Требования»](../README.md#требования)).

### Шаги развёртывания

Команды выполняются из корня репозитория. Переменные `HELMFILE_BASE`/`HELMFILE_VALUES`
не нужны: без них helmfile и скрипты используют дефолт - `installer/helmfile/example`.

1. **Заполните и зашифруйте секреты** - лицензионный ключ (`# sandbox-todo`) в
   `installer/helmfile/example/environments/sandbox.secrets.yaml` (`license.key`) и
   `installer/helmfile/example/dgctl/dgctl-config-sandbox.yaml` (`key`), затем зашифруйте
   файлы (см. [Секреты](secrets.md)):
   ```bash
   find installer/helmfile/example -path '*sandbox*' -name '*.yaml' -exec sops --config installer/helmfile/example/.sops.yaml -e -i {} \;
   ```

> Шаги 2–6 ниже можно выполнить одной командой `installer/scripts/sandbox-up.sh` (повторный запуск
> на готовом кластере - с `--skip-kind`, без повторной загрузки артефактов - с `--skip-pull`).
> Добавление блока `*.sandbox` в `/etc/hosts` (шаг 4) остаётся ручным.

2. **Kind-кластер + локальный registry** - идемпотентный скрипт (можно запускать повторно):
   ```bash
   installer/scripts/kind-up.sh
   ```
   Скрипт создаёт кластер `2gis-on-premise`, namespace `sandbox`, HTTP-registry `kind-registry:5000`
   и настраивает доверие к нему в каждой ноде через `hosts.toml`
   (см. [kind docs: local registry](https://kind.sigs.k8s.io/docs/user/local-registry/)).
   Порты 80/443 проброшены на хост (`extraPortMappings` в `installer/scripts/kind-config.yaml`).

3. **Развёртывание infra** (traefik, PostgreSQL, Kafka, MinIO, Redis, Cassandra, ClickHouse, Elasticsearch) -
   не требует лицензии, образы из публичного `docker.io`:
   ```bash
   helmfile -e sandbox -f installer/helmfile/example/deploy/sandbox.yaml.gotmpl sync \
     --selector group=infra
   ```
   > **Почему `sync`, а не `apply`?** `apply` запускает `helm diff`, который валидирует CRD
   > (traefik IngressRoute, Middleware) до их установки. При первом деплое используйте `sync`;
   > для последующих обновлений - `apply`.

4. **Загрузка образов и данных 2GIS** (требует лицензионный ключ, заполненный в шаге 1):
   1. Убедитесь, что в `/etc/hosts` есть запись для S3-хоста (`s3.<domain>`, IP - адрес хостовой
      машины) - через неё `dgctl pull` загружает данные в MinIO. Хост входит в готовый блок
      `*.sandbox`-хостов:
        ```bash
        installer/scripts/sandbox-hosts.sh   # выведет готовый блок *.sandbox-хостов
        # вставьте вывод в /etc/hosts вручную
        ```

        > Скрипт выводит также хосты опциональных сервисов, которых нет в sandbox
        > (citylens, pro, kibana и др.) - их адреса ведут на traefik и отдадут 404; это не ошибка.
   2. Загрузите артефакты (конфиг - `installer/helmfile/example/dgctl/dgctl-config-sandbox.yaml`,
       результат - `installer/dgctl/auto_values/`):
       ```bash
       ./installer/dgctl/pull.sh dgctl-config-sandbox.yaml
       ```
       Скрипт пушит образы 2GIS в `kind-registry:5000` и генерирует `auto_values/` -
       номера манифестов последнего pull; это дефолт для сервисов, коммитится как актуальный.
       Первый pull занимает заметное время (несколько ГБ данных, ~15 минут на локальном
       кластере); повторный запуск идемпотентен - уже загруженные образы и файлы пропускаются.
       Подробнее: [Fetch Installation Artifacts](https://docs.2gis.com/on-premise-api-platform/installation#fetch-artifacts).

       > Про фиксацию/переключение манифестов (закрепить конкретный набор или откатиться) -
       > см. шаг 4 раздела [Подготовка конфигурации](configuration.md#подготовка-конфигурации).

5. **Развёртывание core** (License, Platform ID, Keys, Platform Manager) - образы из `kind-registry:5000`.
   - Platform ID: realms импортируются автоматически при старте контейнера, `--import-realm` (чарт - `charts/platform-id/realms/`);
   - Keys: bootstrap Job создаёт дефолтного партнёра, подписку и API-ключ, а `postsync`-хук
     (`installer/scripts/create_sandbox_key.sh`) забирает ключ из логов Job и сохраняет его в sandbox values;
   - License: с онлайн-лицензией (`license.type: 4`, см. `values/core/license/sandbox.yaml.gotmpl`)
     сервис получает её сам при старте, дополнительных действий не нужно.
     Для offline-лицензии pod при первом запуске не стартует - получите файл лицензии
     ([Get License](https://docs.2gis.com/on-premise-api-platform/installation#get-license)),
     например:
     ```bash
     ./installer/dgctl/pull.sh dgctl-config-sandbox.yaml -l
     ```
     и повторите деплой.

   Двумя фазами: ключ партнёра создаёт `postsync`-хук релиза `keys`, а helmfile рендерит значения
   всех релизов до начала применения - поэтому `platform` ставится отдельным вызовом, уже после
   того как хук записал ключ в secrets.

   **5.1. License, Platform ID, Keys:**
   ```bash
   helmfile -e sandbox -f installer/helmfile/example/deploy/sandbox.yaml.gotmpl sync \
     --selector 'group=core,service!=platform'
   ```

   **5.2. Platform Manager:**
   ```bash
   helmfile -e sandbox -f installer/helmfile/example/deploy/sandbox.yaml.gotmpl sync \
     --selector service=platform
   ```

   > Если `platform` поставить в одном прогоне с `keys`, он получит плейсхолдер или ключ
   > предыдущей установки - в Platform Manager будет «Your MapGL key is invalid».

6. **Развёртывание API-платформы** (search, tiles, catalog, navi, mapgl, …):
   ```bash
   helmfile -e sandbox -f installer/helmfile/example/deploy/sandbox.yaml.gotmpl apply \
     --selector group=api-platform \
     --diff-args --skip-schema-validation --sync-args --skip-schema-validation
   ```

    > **`--skip-schema-validation`** нужен, потому что values-схемы api-platform-чартов не принимают
    > `dgctlDockerRegistry` в формате `host:port` (в sandbox - `kind-registry:5000`).
    > Передавайте его через `--diff-args` и `--sync-args`.

7. **Доступ** - сервисы доступны по hostname `*.sandbox` (например `http://search-api.sandbox`)
   через блок хостов, добавленный в `/etc/hosts` на шаге 4. Проверка:
   ```bash
   curl "http://search-api.sandbox/v2/search?q=cafe"   # → 200
   ```
   Проверка работоспособности - по спискам "Проверьте работоспособность" в разделах выше:
   [1. Базовые сервисы (Core)](deployment.md#1-базовые-сервисы-core) и [2. API-платформа](deployment.md#2-api-платформа).

### Включение дополнительных сервисов {#sandbox-optional}

Минимальный профиль - 20 релизов. Остальные сервисы перечислены в `deploy/sandbox.yaml.gotmpl`
закомментированными строками, значения для них уже лежат в `example/values/**/sandbox*`.
Одного раскомментирования пути достаточно не всегда:

| Сервис | Что нужно кроме пути |
| --- | --- |
| [`styles`](https://docs.2gis.com/on-premise-api-platform/installation#install-styles-api), [`navi-restrictions`](https://docs.2gis.com/on-premise-api-platform/installation#install-restrictions-api) | ничего |
| [`traffic-proxy`](https://docs.2gis.com/on-premise-api-platform/installation#install-traffic-proxy) | релизы создаются по `proxyMode` в `environments/sandbox.yaml.gotmpl` (`none` - дефолт, релизов нет): `map` → `traffic-proxy-map`, `navi` → `traffic-proxy-navi`, `full` → оба релиза |
| [`stat-receiver`, `stat-api`](https://docs.2gis.com/on-premise-api-platform/installation#install-stat-services) | `kafka` (3 контроллера) и `clickhouse` из раздела infra; в values сервисов API-платформы включить отправку статистики (по умолчанию выключена); +~1,5 GB RAM |
| [`keys.counter`](https://docs.2gis.com/on-premise-api-platform/installation#install-keys-service) | раскомментировать `redis`, `kafka` и `stat-receiver` в `deploy/sandbox.yaml.gotmpl`; включить `counter.enabled` и `redis.enabled` с параметрами подключения в `values/core/keys/<env>` (без Redis `keys.counter` падает с явной ошибкой). Счётчик читает события `stat.<env>.type.401`, которые поставляет `stat-receiver` |
| [DMA](https://docs.2gis.com/on-premise-api-platform/installation#install-navi-async-matrix): async-релизы `navi-back`/`navi-attractor` и `navi-async-matrix` | `kafka` из раздела infra; правило в `values/api-platform/navi-rules/sandbox-rules-dma.yaml.gotmpl` (по умолчанию `rules: []`) и бакет `<namespace>-navi-async` в S3 (создаётся вручную) |
| [VRP Solver](https://docs.2gis.com/on-premise-api-platform/installation#install-vrp-solver) + [VRP Task Manager](https://docs.2gis.com/on-premise-api-platform/installation#install-vrp-task-manager) | `kafka` из раздела infra; бакеты `sandbox-navi-vrp` и `sandbox-navi-am` в S3 (создаются вручную) |

> Конфигурация опциональных сервисов - отправная точка: при их включении могут потребоваться
> дополнительные настройки в связанных сервисах.

Порядок: правка `deploy/sandbox.yaml.gotmpl` (и значений окружения) → повторный `helmfile apply`
по затронутым группам в порядке установки (`group=infra` - kafka, clickhouse; затем
`group=core` - styles; `group=api-platform` - остальные) → `kubectl -n sandbox get pods`.

Пример для пробок:

```bash
# environments/sandbox.yaml.gotmpl
proxyMode: map

# deploy/sandbox.yaml.gotmpl - раскомментируйте traffic-proxy.yaml.gotmpl
helmfile -e sandbox -f installer/helmfile/example/deploy/sandbox.yaml.gotmpl apply \
  --selector group=api-platform \
  --diff-args --skip-schema-validation --sync-args --skip-schema-validation
```

Окружение предназначено для проверки конфигураций; для реальной установки используйте `staging`.
