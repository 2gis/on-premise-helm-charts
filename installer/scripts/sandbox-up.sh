#!/usr/bin/env bash
# Полное развёртывание sandbox-примера (README, "Sandbox-пример (kind)").
#
# Порядок шагов важен: ключ партнёра создаёт postsync-хук релиза keys, а helmfile
# рендерит значения всех релизов до начала применения. Поэтому core ставится двумя
# фазами: сначала license/platform-id/keys (хук записывает ключ в secrets), затем
# platform - иначе Platform Manager получит плейсхолдер вместо ключа.
#
# Использование:
#   installer/scripts/sandbox-up.sh [--skip-kind] [--skip-pull]
#
#   --skip-kind   кластер, registry и namespace уже созданы (пропустить kind-up.sh)
#   --skip-pull   артефакты и образы уже загружены (пропустить dgctl pull)
#
# Переменные окружения: CHART_LOCATION переопределяет источник чартов (по умолчанию -
# oci://ghcr.io/2gis/charts из example/environments/sandbox.yaml.gotmpl).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
DEPLOY="installer/helmfile/example/deploy/sandbox.yaml.gotmpl"

SKIP_KIND=0
SKIP_PULL=0
for arg in "$@"; do
  case "${arg}" in
    --skip-kind) SKIP_KIND=1 ;;
    --skip-pull) SKIP_PULL=1 ;;
    -h|--help) sed -n '2,20p' "${BASH_SOURCE[0]}"; exit 0 ;;
    *) echo "неизвестный аргумент: ${arg}" >&2; exit 1 ;;
  esac
done

cd "${REPO_ROOT}"

if [ "${SKIP_KIND}" -eq 0 ]; then
  echo "==> 1/6 Kind-кластер, namespace, registry и доверие к нему"
  installer/scripts/kind-up.sh
else
  echo "==> 1/6 Kind-кластер: пропущен (--skip-kind)"
fi

echo "==> 2/6 /etc/hosts"
echo "    Блок *.sandbox-хостов (если ещё не добавлен): installer/scripts/sandbox-hosts.sh"
echo "    Без записи s3.<domain> dgctl pull не сможет загрузить данные в MinIO."

echo "==> 3/6 infra (traefik, postgresql, cassandra, minio)"
helmfile -e sandbox -f "${DEPLOY}" sync --selector group=infra

if [ "${SKIP_PULL}" -eq 0 ]; then
  echo "==> 4/6 артефакты и образы 2GIS (dgctl pull, первый раз ~15 минут)"
  ./installer/dgctl/pull.sh dgctl-config-sandbox.yaml
else
  echo "==> 4/6 артефакты: пропущен (--skip-pull)"
fi

echo "==> 5/6 core: license, platform-id, keys (хук keys пишет ключ партнёра в secrets)"
helmfile -e sandbox -f "${DEPLOY}" sync --selector 'group=core,service!=platform'

echo "==> 6/6 platform (отдельная фаза - чтобы взять уже созданный ключ партнёра)"
helmfile -e sandbox -f "${DEPLOY}" sync --selector service=platform

echo "==> api-platform (search, tiles, catalog, navi, mapgl, ...)"
helmfile -e sandbox -f "${DEPLOY}" apply --selector group=api-platform \
  --diff-args --skip-schema-validation --sync-args --skip-schema-validation

echo
echo "Готово. Проверка:"
echo "  kubectl --context kind-2gis-on-premise -n sandbox get pods"
echo "  curl http://license.sandbox/status"
echo "  Platform Manager: http://platform.sandbox (пользователь из values/core/platform-id)"
