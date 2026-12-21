# Подготовка конфигурации

Установщик основан на [Helmfile](https://helmfile.readthedocs.io) - декларативной надстройке над Helm, описывающей набор сервисов, их values и порядок развёртывания.

В `installer/helmfile/example` находятся примеры окружений:
- `staging` - основной рабочий пример;
- `sandbox` - минимальный готовый к запуску (kubernetes-ready) пример для быстрого развёртывания, например в kind. Подробнее: [Sandbox-пример (kind)](sandbox.md).

> Для staging окружения рекомендуемые `resources` (requests/limits) и реплики сервисов платформы заданы в дефолтах
> Helm-чартов (`charts/`).

1. Скопируйте директорию `installer/helmfile/example` в удобное место:
   ```bash
   cp -r installer/helmfile/example /path/to/my-values
   ```
2. Установите переменные окружения:
   - `HELMFILE_VALUES` - путь к скопированным values (копия `example/`);
   - `HELMFILE_BASE` - путь к базовым шаблонам `installer/helmfile`.
   ```bash
   export HELMFILE_VALUES=/path/to/my-values
   export HELMFILE_BASE=/path/to/installer/helmfile
   ```

   > Дальнейшие инструкции предполагают, что эти переменные заданы.

   **Файлы окружений.** Один файл `$HELMFILE_VALUES/environments/<env>.yaml.gotmpl` = одно окружение -
   плоская карта значений (`kubeContext`, `domain`, `dgctlStorage`, `releasePrefix` и т.д.). Окружение
   выбирается флагом `-e <env>`; новое окружение добавляется созданием файла, без правок helmfile
   (список доступных - `ls $HELMFILE_VALUES/environments/`). Поддерживаются расширения `.yaml.gotmpl`
   (шаблонизируется: `env "CHART_LOCATION"` и т.п.) и `.yaml`. Файла окружения нет - `-e` завершится
   ошибкой с указанием ожидаемого пути.
   Пространство имён по умолчанию совпадает с именем окружения; чтобы установить сервисы в другое
   пространство, задайте `namespace` в файле окружения.
   Секреты окружения - соседний файл `<env>.secrets.yaml` (helm-secrets/sops, опционален).

   **helmDefaults окружения (опционально).** Файл `$HELMFILE_VALUES/environments/<env>.helmdefaults.yaml.gotmpl`
   переопределяет `helmDefaults` для окружения (например, `forceConflicts: true` - снимает
   SSA-конфликты владения полями после ручных `kubectl`-патчей). Принимает только поля
   `helmDefaults`; прочие ключи (`environments`/`values`/`releases`) дадут явную ошибку
   валидации state. Файла нет - действуют дефолты инсталлятора. Пример: `sandbox.helmdefaults.yaml.gotmpl`.

   **Общий слой окружений (опционально).** Файл `$HELMFILE_VALUES/environments/_common.yaml.gotmpl`
   подключается к каждому окружению ПЕРЕД его env-файлом: значения env-файла побеждают (deep-merge).
   Место для значений, одинаковых у всех окружений values-каталога (домен, registry, S3-креды,
   префиксы релизов/хостов). Секреты - соседний файл `_common.secrets.yaml` (sops, ниже
   приоритетом `<env>.secrets.yaml`). Файлы `_common` отсутствуют - слои просто не подключаются.

   **Слои values и set-записи.** Параметры релизов собираются из нескольких слоёв: файлы
   инсталлятора, общие файлы, файлы сервиса и окружения, set-записи. Приоритеты, формат
   set-файлов и метки релизов — в разделе
   [Слои values и set-записи](#слои-values-и-set-записи).

3. Заполните все значения с комментарием `# TODO` в скопированных файлах. Секреты
   (пароли, токены, лицензионный ключ) - в `*.secrets.yaml` файлах. Перед деплоем эти файлы шифруются через sops;
   без шифрования - перенесите значения в открытый values и удалите secrets-файл.
   См. [Секреты](secrets.md).
4. Заполните `dgctl-config-<env>.yaml` (файл уже есть в скопированной директории `$HELMFILE_VALUES/dgctl/`) и загрузите артефакты.

   Описание полей и пример конфигурации см. в документации: [Fetch Installation Artifacts](https://docs.2gis.com/on-premise-api-platform/installation#fetch-artifacts).

   **Примечание:** секции `pro` и `citylens` опциональны - если соответствующие компоненты не нужны, удалите их из конфига, чтобы не загружать лишние артефакты.

   **Важно:** версии в `dgctl-config-<env>.yaml`, `common.yaml.gotmpl` и при установке должны совпадать.

   **Загрузка скриптом (рекомендуется).** Готовый скрипт также проверяет свободное место на хостах БД (см. [installer/dgctl/README.md](../dgctl/README.md)):
   ```bash
   ${HELMFILE_BASE}/../dgctl/pull.sh dgctl-config-<env>.yaml
   ```

   **Загрузка вручную (docker run).** Обязательно монтируйте `-v $(pwd)/values:/values`, иначе сгенерированный `general.yaml` удаляется после запуска:
   ```bash
   docker run --rm \
     -v $(pwd)/dgctl-config.yaml:/dgctl-config.yaml \
     -v $(pwd)/values:/values \
     --user $(id -u):$(id -g) \
     2gis/dgctl:3 \
     pull --config=/dgctl-config.yaml --apps-to-registry --generate-values
   ```

   Оба способа записывают актуальные значения (включая номер манифеста) в `installer/dgctl/auto_values/<component>/general.yaml` - эти файлы потом читает helmfile.
   Подробнее: [Fetch Installation Artifacts](https://docs.2gis.com/on-premise-api-platform/installation#artifacts)

   > **Фиксация/переключение манифестов.** Манифесты всех pull'ов аккумулируются в бакете
   > (`manifests/<компонент>/<номер>.json`), а `auto_values` всегда читает последний. Чтобы
   > закрепить конкретный набор или откатиться, не изменяя `auto_values`, задайте карту
   > пинов `dgctlManifests` в env-файле окружения (или в `_common.yaml.gotmpl`, если пины
   > общие):
   > ```yaml
   > # $HELMFILE_VALUES/environments/<env>.yaml.gotmpl - пин манифеста на каждый компонент
   > dgctlManifests:
   >   core: manifests/core/1789109441.json
   >   api-platform: manifests/api-platform/1789109441.json
   >   citylens: manifests/citylens/1789109441.json
   >   pro: manifests/pro/1789109441.json
   > ```
   > Сопоставление релиза компоненту выполняется в одном шаблоне `values/dgctl.yaml.gotmpl`: по имени
   > (keys, styles → core; pro-api, pro-ui → pro; citylens* → citylens; остальное →
   > api-platform) он подставляет `dgctlStorage.manifest`. Env-values стоят позже auto_values
   > в списке `values:` релиза и перебивают его (helmfile merge: позже в списке = приоритет).
   > ```gotmpl
   > # $HELMFILE_VALUES/values/core/keys/<env>.yaml.gotmpl и аналогично остальным сервисам
   > dgctlStorage:
   >   manifest: {{ .Values.manifests.core }}
   > ```

   **Изолированный контур.** Если хост не имеет одновременного доступа к публичной сети, реестру Docker и S3-хранилищу, используйте двуххостовую схему: загрузите артефакты через `dgctl pull` на хосте с доступом в интернет (с `storage.type: fs`), перенесите директорию на внутренний хост и выполните `dgctl restore`. Подробнее: [Fetch Installation Artifacts](https://docs.2gis.com/on-premise-api-platform/installation#fetch-artifacts).

   Готовые скрипты для этого сценария (pull/restore данных и образа, обмен лицензией) находятся в `installer/dgctl-fs/`, их конфиги - в `example/dgctl/`
   (`dgctl-config-fs.yaml` - хост с интернетом, `dgctl-config-s3.yaml` - закрытый контур); пошаговая инструкция - в [installer/dgctl-fs/README.md](../dgctl-fs/README.md).

**Вспомогательные скрипты.** Для стандартного контура доступны дополнительные утилиты в `installer/dgctl/` (README: [installer/dgctl/README.md](../dgctl/README.md)):
- `pull.sh` - загрузка артефактов через `dgctl pull` (генерация values с ключом `-l` для запроса лицензии) и проверка свободного места на хостах БД;
- `manifest_cleanup.sh` - очистка старых manifest-файлов из S3 после обновления всех данных.

   Требования: SSH-доступ к хостам БД и утилита `yq`.

5. Создайте секрет Kubernetes для доступа к реестру Docker (если реестр требует аутентификации):
   ```bash
   kubectl create secret docker-registry onpremise-registry-creds \
     --docker-server=docker.registry.example.com \
     --docker-username=registry \
     --docker-password=DOCKERregistryP@ssW0rd
   ```
   Укажите имя секрета в `imagePullSecrets` в values для каждого сервиса.

**Префикс имён релизов.** По умолчанию релизы именуются без префикса (`keys`, `catalog-api`).
Чтобы добавить префикс (например, имя окружения: `staging-keys`, `staging-catalog-api` и т.д.),
задайте в файле окружения или общем слое `_common.yaml.gotmpl`
`- releasePrefix: '{{ .Environment.Name }}-'`.

**Префикс ingress-хостов.** Аналогично, DNS-имена ingress строятся из `ingressHostPrefix`
(по умолчанию пусто): `{ingressHostPrefix}search-api.{{ domain }}`. Задайте в файле окружения
или `_common.yaml.gotmpl` `- ingressHostPrefix: '{{ .Environment.Name }}-'`.

## Слои values и set-записи

В итоговые values релиза попадают несколько слоёв: файлы инсталлятора из репозитория и файлы
пользователя из `$HELMFILE_VALUES`. Файлы пользователя:

```
$HELMFILE_VALUES/values/
├── ingressAnnotations/{env}.yaml.gotmpl
├── _common.values.yaml.gotmpl            # общий для всех сервисов
├── _common.set.yaml.gotmpl               # общие set-записи
└── {group}/
    └── {svc}/
        ├── _common.yaml.gotmpl           # общий слой сервиса
        ├── _common.set.yaml
        ├── _common.set.yaml.gotmpl
        ├── {env}.yaml.gotmpl
        ├── {env}.secrets.yaml
        ├── {env}.set.yaml
        └── {env}.set.yaml.gotmpl
```

Значения мержатся по порядку (чем ниже, тем выше приоритет; при конфликте побеждает более
конкретный слой):

1. `installer/dgctl/auto_values/{component}/general.yaml`
2. `installer/helmfile/values/dgctl.yaml.gotmpl`
3. `installer/helmfile/values/ingressAnnotations.yaml.gotmpl`
4. `$HELMFILE_VALUES/values/ingressAnnotations/{env}.yaml.gotmpl`
5. `installer/helmfile/values/{group}/{svc}.yaml.gotmpl` — базовые значения сервиса
6. `$HELMFILE_VALUES/values/_common.values.yaml.gotmpl` — общий слой для всех сервисов
7. `$HELMFILE_VALUES/values/{group}/{svc}/_common.yaml.gotmpl` — общий слой сервиса
8. `$HELMFILE_VALUES/values/{group}/{svc}/{env}.yaml.gotmpl` — значения окружения
9. `$HELMFILE_VALUES/values/{group}/{svc}/{env}.secrets.yaml` — секреты окружения

Все перечисленные values- и set-файлы необязательны: отсутствующие просто пропускаются. Файл
окружения `environments/<env>.yaml.gotmpl` обязателен (см. шаг 2). Отдельного общего файла на
уровне группы (например, `values/{group}/_common.yaml.gotmpl`) сейчас нет — общий слой есть
только для всех сервисов (`values/_common...`) или для конкретного сервиса
(`values/{group}/{svc}/_common...`).

В `_common.yaml.gotmpl` сервиса кладите только то, чего инсталлятор знать не может (хосты БД,
креды S3/Kafka — удобно шаблонизировать через `.Environment.Name`); не дублируйте ключи, которые
значения инсталлятора уже задают осмысленно (resources, feature-flags), иначе обновления
платформы не будут доходить до окружения.

**Дополнительные set-записи и values (опционально).** Релиз можно дополнить helmfile-записями
`set` из файлов в `$HELMFILE_VALUES/values/{group}/{svc}/`. Есть три варианта:

- `_common.set.yaml` и `<env>.set.yaml` — статические set-записи, подключаются в секцию `set`
  без шаблонизации. Формат — YAML-список helmfile: элемент `- name: <путь-в-values>` и одно из
  полей `value:` (скаляр), `values:` (список) или `file:` (путь к файлу; передаётся в helm как
  `--set-file`, поскольку у CLI helmfile такого флага нет).
- `_common.set.yaml.gotmpl` и `<env>.set.yaml.gotmpl` — то же самое, но содержимое рендерится
  для каждого релиза отдельно, с доступом к `.Values` и `.Release`. Файл должен оставаться
  валидным YAML-списком; для условий и циклов используйте values-шаблоны.
- `values/_common.set.yaml.gotmpl` — общие set-записи для всех релизов (рендерятся для каждого
  релиза, как `_common.set.yaml.gotmpl`; если файл существует).

Для values-шаблонов, помимо `_common.yaml.gotmpl` и `<env>.yaml.gotmpl` сервиса, есть общий файл
`$HELMFILE_VALUES/values/_common.values.yaml.gotmpl`: он подключается ко всем релизам как обычный
шаблон values (доступны условия, циклы, вложенные структуры и `exec`).

Set-слоты применяются в порядке: общий `values/_common.set.yaml.gotmpl` → `_common` сервиса →
`<env>` сервиса; внутри одного слота при дублировании `name` побеждает последняя запись.
Не задавайте один и тот же параметр в разных set-файлах: при пересечении результат определяется
порядком применения слотов, а не «конкретностью» файла. Флаг `--set` командной строки перекрывает
все set-файлы.

Пример set-файлов — сертификаты Kafka для async-релизов: `navi-back/_common-async.set.yaml.gotmpl`
и `navi-async-matrix/_common.set.yaml.gotmpl` (общий для matrix и navi-vrp). Сами сертификаты лежат
в `$HELMFILE_VALUES/../certs/shared-kafka` и в git не хранятся.

**Метки релиза.** В labels релизов, у которых есть ingress-формы, передаётся `ingressPaths` —
список ingress-форм сервиса через запятую, например `"api.ingress,admin.ingress"`. В шаблонах
значение доступно как `.Release.Labels.ingressPaths`.

**Пример: аннотация ingress-класса через общий values-шаблон.** Если контроллер ingress требует
аннотацию `kubernetes.io/ingress.class` (например, когда у него нет прав на чтение `IngressClass`),
общий values-шаблон может собрать вложенную карту аннотаций по формам из `ingressPaths`:
```gotmpl
{{- $paths := index .Release.Labels "ingressPaths" | default "" -}}
{{- if $paths -}}
{{- exec "python3" (list (printf "%s/scripts/ingress_annotations.py" .Values.valuesPath) .Values.ingressClassName $paths) -}}
{{- else -}}{}{{- end -}}
```
Скрипт `ingress_annotations.py` сохраните в `$HELMFILE_VALUES/scripts/`. Он делит `ingressPaths`
по запятой и строит JSON-карту вида `{api: {ingress: {annotations: {kubernetes.io/ingress.class: <class>}}}}`,
которую helmfile подставляет как values:
```python
#!/usr/bin/env python3
# usage: ingress_annotations.py <ingressClassName> <ingressPaths>
import json
import sys

cls, paths = sys.argv[1], sys.argv[2]
result = {}
for path in filter(None, (p.strip() for p in paths.split(','))):
    node = result
    for part in path.split('.'):
        node = node.setdefault(part, {})
    node.setdefault('annotations', {})['kubernetes.io/ingress.class'] = cls
print(json.dumps(result))
```
В `example/` этот пример не входит — добавьте файлы в своё окружение при необходимости.

## Values для сервисов navi-back

### `services/api-platform/navi-back.yaml.gotmpl`

- По умолчанию все сервисы navi-back берут значения из файла `values/api-platform/navi-back/{{ $.Environment.Name }}.yaml`
- Чтобы параметризовать конкретный сервис, необходимо добавить values с именем `values/api-platform/navi-back/{{ $.Environment.Name }}-{{ $service.name }}.yaml`

### Асинхронный деплой (DMA - Distance Matrix Async)

Асинхронные сервисы управляются через тот же `services/api-platform/navi-back.yaml.gotmpl`.
Если присутствует файл `values/api-platform/navi-rules/{{ $.Environment.Name }}-rules-dma.yaml.gotmpl`,
для каждого rule из него автоматически создаётся пара navi-back + navi-attractor с Kafka-транспортом.

Параметры (топики Kafka, `navigroup`, `rules`) генерируются динамически из имени сервиса - отдельные dma-файлы values не нужны.

**navi-back** (async-релизы) берут values из:
- `values/api-platform/navi-back/{{ $.Environment.Name }}.yaml` - общие параметры (ресурсы и т.д.)
- `values/api-platform/navi-back/{{ $.Environment.Name }}-async.yaml` - настройки подключения к Kafka и S3

**navi-attractor** (async-релизы) берут values из:
- `values/api-platform/navi-attractor/{{ $.Environment.Name }}.yaml` - общие параметры (ресурсы и т.д.)
- `values/api-platform/navi-attractor/{{ $.Environment.Name }}-async.yaml` - настройки подключения к Kafka и S3

Если параметры секретные, те же ключи кладутся в secrets-маршрут - `{{ $.Environment.Name }}-async.secrets.yaml`
(так сделано в staging). В sandbox файл `sandbox-rules-dma.yaml.gotmpl` существует с `rules: []`,
поэтому async-сервисы не создаются; чтобы включить - добавьте правило туда.

Настройки Kafka для сервиса navi-async-matrix задаются отдельно в `values/api-platform/navi-async-matrix/{{ $.Environment.Name }}.yaml`

## Конфигурация Traefik

### Структура

- `installer/helmfile/values/infra/traefik.yaml.gotmpl` - глобальные настройки по умолчанию (ports, deployment, providers, logs, metrics, middleware definitions)
- `installer/helmfile/example/values/infra/traefik/<env>.yaml.gotmpl` - переопределения для конкретного окружения (dashboard, trustedIPs, TLS certificates)

**Пример:** `installer/helmfile/example/values/infra/traefik/staging.yaml.gotmpl`

### Порядок загрузки values

В `installer/helmfile/services/infra/traefik.yaml.gotmpl`:

```yaml
values:
  - {{ .Values.basePath }}/values/infra/traefik.yaml.gotmpl
  - {{ .Values.valuesPath }}/values/infra/traefik/{{ .Environment.Name }}.yaml.gotmpl
```

1. **Дефолты** (`traefik.yaml.gotmpl`) - базовая конфигурация, middleware определения
2. **Environment-specific** (`<env>.yaml.gotmpl`) - переопределения с более высоким приоритетом

**Важно:** Helmfile делает shallow merge. Если в `<env>.yaml.gotmpl` указать `extraObjects`, он **полностью заменит** дефолтный `extraObjects`. Поэтому:
- Либо не указывайте `extraObjects` в environment файле (используются дефолты)
- Либо скопируйте **ВСЕ** middleware definitions из дефолтов и измените нужные

**Важно:** Middleware имена в `extraObjects` становятся Kubernetes CRD с префиксом namespace:

```
<name> → <namespace>-<name>@kubernetescrd
```

Пример: middleware `cors-headers` в namespace `partner` становится `partner-cors-headers@kubernetescrd`.

### Выбор IngressController

Установите `ingressController: traefik` или `ingressController: nginx` в файле окружения:

```yaml
# HELMFILE_VALUES/environments/<env>.yaml.gotmpl
ingressController: traefik
```

## Ingress аннотации

Поддержаны два типа `Ingress Controller`: `nginx` и `traefik`.
Выбор осуществляется через переопределение переменной `ingressController`.

Для управления аннотациями создан шаблон `installer/helmfile/values/ingressAnnotations.yaml.gotmpl`, который содержит:

- `cors` - настройки политик кросс-доменных запросов (Cross-Origin Resource Sharing)
- `proxy` - настройки проксирования (таймауты, лимиты тела запроса)
- `corsGet` - настройка, выделенная под s3 (где разрешён только `GET`)
- `vpn` - настройка, разрешающая доступ только из указанных IP-диапазонов

Группа `vpn` (whitelist / middleware) включается флагом окружения `ingressVpnEnabled`
(по умолчанию `true`). Чтобы не ограничивать источники запросов, задайте в файле
окружения `- ingressVpnEnabled: false` - тогда `whitelist-source-range` / middleware
`*-allow-vpn-office` не навешиваются ни на один сервис.

Для изменения состава навешиваемых аннотаций переопределите в шаблоне сервиса:

```yaml
{{- $annotations := pick .Values.ingressAnnotations.nginx "cors" "vpn" "proxy" -}}
```

Для `nginx` получим список аннотаций:
```
  annotations:
    nginx.ingress.kubernetes.io/cors-allow-credentials: "true"
    nginx.ingress.kubernetes.io/cors-allow-headers: DNT,Keep-Alive,User-Agent,X-Requested-With,If-Modified-Since,Cache-Control,Content-Type,Range,Authorization,x-share-token,X-Company-Id,X-Session-ID
    nginx.ingress.kubernetes.io/cors-allow-methods: GET, PUT, POST, DELETE, PATCH, OPTIONS
    nginx.ingress.kubernetes.io/cors-allow-origin: '*'
    nginx.ingress.kubernetes.io/enable-cors: "true"
    nginx.ingress.kubernetes.io/proxy-body-size: 100m
    nginx.ingress.kubernetes.io/proxy-connect-timeout: "120"
    nginx.ingress.kubernetes.io/proxy-read-timeout: "120"
    nginx.ingress.kubernetes.io/proxy-send-timeout: "120"
    nginx.ingress.kubernetes.io/whitelist-source-range: 10.0.0.0/8
```

Для `traefik` получаем помержанную строку со списком необходимых `middlewares`, в том порядке, который указан для `pick`:

```yaml
  annotations:
    traefik.ingress.kubernetes.io/router.middlewares: partner-cors-headers@kubernetescrd,partner-buffering-limit@kubernetescrd,partner-allow-vpn-office@kubernetescrd
```

**Важно:**
- Имена middleware должны совпадать с теми, что определены в `extraObjects` вашего `infra/traefik/<env>.yaml.gotmpl`
- Middleware становится доступен как `<namespace>-<name>@kubernetescrd`

Для каждого сервиса можно выбрать нужный набор middleware через `pick`:

| Сервис | Middleware (traefik) | Назначение |
|---|---|---|
| `keys-admin` | `cors + proxy + vpn` | Полный доступ с VPN-ограничением |
| `platform` | `vpn` | Только VPN (публичный доступ не нужен) |
| `catalog` | `cors + proxy + vpn` | Полный доступ |
| `styles` | `cors + proxy` | CORS + proxy, без VPN |
| `tiles` | `cors` | Только CORS (минимальные настройки) |
| `pro-ui`, `pro-api` | `cors + proxy` | CORS + proxy, без VPN |
| `haproxy` | `corsGet` | Только GET для S3 |
