# Секреты

Для секретов выделен отдельный тип файлов - `*.secrets.yaml`. Открытые values-файлы
(`*.yaml.gotmpl`) содержат только конфигурацию. Файлы комбинируются под требования:

- **комбинация** (базовый вариант, так устроен `example/`) - конфигурация в
  `*.yaml.gotmpl`, секретные блоки целиком в `*.secrets.yaml`;
- **только открытые** - значения из secrets-файла переносятся в открытый values-файл,
  secrets-файл удаляется (шифрование не требуется);
- **только зашифрованные** - всё содержимое переносится в secrets-файл, открытый
  файл удаляется.

Чтобы добавить секреты сервису, создайте файл
`<HELMFILE_VALUES>/values/<группа>/<сервис>/<env>.secrets.yaml`:

```yaml
# пример: <HELMFILE_VALUES>/values/<группа>/<сервис>/<env>.secrets.yaml
postgres:
  host: postgresql
  port: 5432
  username: styles
  password: styles_password
```

Подтипы файлов с секретами:

| Тип | Файл | Что содержит |
|---|---|---|
| Окружение | `<HELMFILE_VALUES>/environments/<env>.secrets.yaml` | секреты вне отдельных релизов (state-уровень, хуки): `dgctlStorage` - учётные данные S3, общие для всех сервисов; партнёрский `key`; `license.key` |
| Общий слой окружений | `<HELMFILE_VALUES>/environments/_common.secrets.yaml` | значения, одинаковые у всех окружений values-каталога (S3-креды `dgctlStorage`, лицензия); ниже приоритетом `<env>.secrets.yaml` |
| Сервис | `<HELMFILE_VALUES>/values/**/<env>.secrets.yaml` | блоки с учётными данными сервисов: PostgreSQL, Kafka, Redis, Cassandra, ClickHouse; сервисные токены keys |
| dgctl | `<HELMFILE_VALUES>/dgctl/dgctl-config-<env>.yaml` | лицензионный ключ, учётные данные S3 и registry |

### Шифрование

Расшифровка выполняется на лету плагином [helm-secrets](https://github.com/jkroepke/helm-secrets). Вариант без шифрования -
[Vault (vals)](#vault-vals).

### Sandbox (age)

1. Сгенерируйте age-ключ (публичный ключ выведется на экран):
   ```bash
   age-keygen -o ~/.config/sops/age/keys.txt
   ```
2. Укажите публичный ключ (`age1...`) в `.sops.yaml` (только в `example/` - конфиги вне
   `example/` не шифруются).
3. Зашифруйте все секретные файлы (правила `.sops.yaml` применятся автоматически):
   ```bash
   find $HELMFILE_VALUES -path '*sandbox*' -name '*.yaml' -exec sops --config $HELMFILE_VALUES/.sops.yaml -e -i {} \;
   ```
   > `sops -e -i` принимает один файл за раз - `-exec ... \;`, не `{} +`.
   > `--config` указывает путь к `.sops.yaml` явно - без него sops ищет конфиг
   > от текущей директории (это же правило использует create_sandbox_key.sh).
   > Шифруются только файлы под правилами `.sops.yaml`: sandbox-secrets
   > (`.*sandbox.*secrets\.yaml`), temp-файлы хука ключа (`.*sandbox-key-work.*`)
   > и dgctl-конфиги (`.*dgctl-config-.*`). Staging и остальные файлы sops
   > отклонит - добавьте правило, когда появится staging-бэкенд.
4. Деплой - helmfile расшифровывает на лету:
   ```bash
   helmfile -e sandbox -f $HELMFILE_VALUES/deploy/sandbox.yaml.gotmpl sync --selector group=infra
   ```

Повседневные операции: `sops <файл>` (редактирование с расшифровкой/зашифровкой), `sops -d <файл>` (просмотр).

Обратная расшифровка:

```bash
find $HELMFILE_VALUES -path '*sandbox*' -name '*.yaml' -exec sops --config $HELMFILE_VALUES/.sops.yaml -d -i {} \;
```

### Staging (любой бэкенд)

sops поддерживает [несколько бэкендов](https://github.com/getsops/sops#usage): age, GPG,
Vault Transit и др. Выбор - в правилах `.sops.yaml` (`age:`/`pgp:`/`hc_vault:`; о Vault
подробнее в разделе [Vault](#vault-vals) ниже).
Для миграции на другой бэкенд: `sops updatekeys -y <файл>` (приводит recipients к текущим правилам).

### Vault (vals)

Секреты можно брать из удалённых хранилищ (HashiCorp Vault, AWS Secrets Manager, Azure Key
Vault и др.) через [vals](https://github.com/helmfile/vals) - двумя способами; оба не требуют
ни шифрования sops, ни файлов `*.secrets.yaml`.

**Способ 1 - ссылки в обычных values-файлах (без плагина helm-secrets).** helmfile сам
разворачивает `ref+...`-ссылки при рендере values - пишите их прямо в `*.yaml.gotmpl`:

```yaml
# values/core/styles/<env>.yaml.gotmpl
postgres:
  host: postgresql
  password: ref+vault://secret/2gis/styles#/db-password
```

```bash
export VAULT_ADDR=... VAULT_TOKEN=...   # должны быть заданы на момент деплоя
helmfile -e <env> -f $HELMFILE_VALUES/deploy/<env>.yaml.gotmpl apply --selector group=core
```

Файлы `*.secrets.yaml` (опциональные) в этом режиме просто удаляются.

**Способ 2 - ссылки в secrets-файлах (через helm-secrets).** Держите `ref+...` в
`*.secrets.yaml` (подключаются полем `secrets:`) и включите vals-бэкенд плагина:

```bash
export HELM_SECRETS_BACKEND=vals   # vals >= 0.22.0 в PATH; для Vault - VAULT_ADDR/VAULT_TOKEN
```

Файлы остаются открытыми и коммитятся как есть - значения подставляются в момент
`template`/`sync`/`apply`. Этап шифрования (sops, `.sops.yaml`, шаги 1-3 выше) не нужен.
