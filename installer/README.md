# Развёртывание 2GIS On-Premise через helmfile

Установщик для развёртывания продуктов 2GIS On-Premise.

Официальная документация 2GIS: [docs.2gis.com](https://docs.2gis.com)


## Требования

- Kubernetes - поддерживаемые версии см. [System Requirements](https://docs.2gis.com/on-premise-api-platform/requirements)
- Helm 4.3
- Helmfile 1.8.6
- kubectl - в пределах ±1 минорной версии от версии кластера
  ([version skew policy](https://kubernetes.io/releases/version-skew-policy/#kubectl))
- (опционально) [sops](https://github.com/getsops/sops) 3.13.3 и [helm-secrets](https://github.com/jkroepke/helm-secrets) 4.7.9 - шифрование секретов (см. [Секреты](docs/secrets.md))
- [dgctl](https://hub.docker.com/r/2gis/dgctl) - загрузка данных, образов и лицензий (версия - [System Requirements](https://docs.2gis.com/on-premise-api-platform/requirements))
- S3-совместимое хранилище (MinIO, Ceph и др.)
- Docker registry с образами 2GIS
- Лицензионный ключ 2GIS (оформляется через [форму на dev.2gis.ru](https://dev.2gis.ru/onpremise#form))

Для sandbox-примера дополнительно: Docker 29.10, [kind](https://kind.sigs.k8s.io/) 0.33.

Подробнее о требованиях к ПО и хранилищам данных: [System Requirements](https://docs.2gis.com/on-premise-api-platform/requirements).


## Внешние зависимости

Для работы сервисов требуются внешние зависимости: PostgreSQL, Kafka, Redis, S3, Platform ID (OIDC),
Elasticsearch, ClickHouse, Cassandra.

Способы размещения внешних зависимостей:
- **Вынесенные** - на отдельных ВМ (рекомендуется для production-окружений)
- **Развёрнутые через helmfile** - встроенные чарты в `services/infra/` (для тестовых окружений)

Подробнее о требованиях и версиях: [System Requirements](https://docs.2gis.com/on-premise-api-platform/requirements).
Подготовка: [Preparation](https://docs.2gis.com/on-premise-api-platform/installation#preparation).


## Компоненты и версии

Версии компонентов задаются в `installer/helmfile/common.yaml.gotmpl`:

| Компонент | Переменная | Версия |
|-----------|-----------|--------|
| Core | `versionCore` | 2.14.0 |
| API Platform | `versionPlatform` | 2.62.0 |
| Pro | `versionPro` | 2.6.1 |
| Citylens | `versionCitylens` | 2.3.0 |

**Обязательные компоненты:** Core + API Platform

## Документация

| Раздел | Содержание |
|---|---|
| [Подготовка конфигурации](docs/configuration.md) | окружения и values, dgctl и манифесты, префиксы, navi-back, Traefik, ingress-аннотации |
| [Секреты](docs/secrets.md) | sops/helm-secrets, age, staging-бэкенды, Vault (vals) |
| [Развёртывание](docs/deployment.md) | фильтрация, слои и треки, Core/API-платформа/Pro/Citylens, обновление, хуки |
| [Sandbox-пример (kind)](docs/sandbox.md) | быстрый локальный запуск, включение дополнительных сервисов |
| [Переход с ручной установки](docs/migration.md) | миграция с посервисного helm на installer без потери данных |

## Быстрый старт

- Локальный кластер kind: [Sandbox-пример](docs/sandbox.md) (развёртывание - `installer/scripts/sandbox-up.sh`).
- Рабочее окружение: [Подготовка конфигурации](docs/configuration.md) → [Развёртывание](docs/deployment.md).
