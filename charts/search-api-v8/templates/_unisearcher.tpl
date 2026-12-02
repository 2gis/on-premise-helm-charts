{{/*
Render unisearcher vars for one pool
*/}}
{{- define "search-api-v8.unisearcher.poolUniSearcherVars" -}}
{{- $root := .root -}}
{{- $unisearcher := .unisearcher -}}
server-grpc-port: {{ $unisearcher.ports.grpc }}
unisearcher-grpc-threads: 2
server-port: {{ $unisearcher.ports.http }}
monitor-port: {{ $unisearcher.ports.monitor }}
unisearcher-main-threads: {{ $unisearcher.unisearcherMainThreads }}
unisearcher-fb-threads: {{ $unisearcher.unisearcherFbThreads }}
unisearcher-fs-threads: 2
unisearcher-bg-threads: 1
unisearcher-mon-threads: 1
logger-level: {{ $unisearcher.logLevel }}
logger-format: {{ $unisearcher.logFormat }}
data-update-frequency-sec: {{ $unisearcher.dataUpdateFrequencySec }}
sentry-dsn: {{ $root.Values.sentry.unisearcherDsn | quote }}
{{- include "search-api-v8.sentry.vars.common" $root | nindent 0 }}
{{- if $root.Values.onpremise }}
rtw-lifetime-sec: 0
dynamic-config-url: '127.0.0.1:1234'
dynamic-config-enabled: false
{{- else }}
rtw-lifetime-sec: {{ $unisearcher.rtw.lifeTime }}
dynamic-config-url: 'http://{{ include "search-api-v8.fullname" $root }}-config-distributor.search.svc.cluster.local:{{ $root.Values.service.configDistributor.port }}'
dynamic-config-enabled: {{ $root.Values.configDistributor.enabled }}
{{- end }}
queue-limit: {{ $unisearcher.queueLimit }}
graceful-shutdown-interval: {{ $unisearcher.gracefulShutdownInterval }}
{{- end }}

{{/*
Render syncer config for one pool
*/}}
{{- define "search-api-v8.unisearcher.poolSyncerVars" -}}
{{- $root := .root -}}
{{- $pool := .pool -}}
{{- $unisearcher := .unisearcher -}}
server:
  address: ":{{ $root.Values.syncer.ports.http }}"
app:
  log_level: {{ $root.Values.syncer.loglevel }}
{{- if empty $root.Values.indexerServices.externalControllerUrl }}
  controller_host: "{{ include "search-api-v8.fullname" $root }}-controller:{{ $root.Values.service.filesStorage.port }}"
{{- else }}
  controller_host: "{{ $root.Values.indexerServices.externalControllerUrl }}"
{{- end }}
{{- if empty $root.Values.indexerServices.externalFilesStorageUrl }}
  fstorage_host: "{{ include "search-api-v8.fullname" $root }}-files-storage:{{ $root.Values.service.filesStorage.port }}"
  ignore_version: false
{{- else }}
  fstorage_host: "{{ $root.Values.indexerServices.externalFilesStorageUrl }}"
  ignore_version: true
{{- end }}
  indices:
    enable: true
    include_project_key_regexp: '{{ $unisearcher.syncer.includeProjectKeyRegexp }}'
    exclude_project_key_regexp: '{{ $unisearcher.syncer.excludeProjectKeyRegexp }}'
{{- if $pool.id }}
    pool_id: '{{ $pool.id }}'
    assignment_path: '/app/unisearcher-pool-assignment.yaml'
{{- else }}
    pool_id: '{{ $unisearcher.syncer.poolId }}'
    assignment_path: '{{ $unisearcher.syncer.assignmentPath }}'
{{- end }}
    dst: /data/indexes
    dst_data: /data/indexes_data
  rtw:
{{- if not $root.Values.onpremise }}
    enable: true
    dst: /data/rtw
    download_url: {{ $root.Values.syncer.endpoints.rtw | quote }}
{{- else }}
    enable: false
{{- end }}
  ads:
    enable: false
{{- if not $root.Values.onpremise }}
    dst: /data/ads
    download_url: ""
    uploaded_url: ""
{{- end }}
  poll_interval:
    min: 10
    max: 120
{{- end }}

{{/*
Render per-pool assignment consumed by syncer
*/}}
{{- define "search-api-v8.unisearcher.poolAssignmentForSyncer" -}}
{{- $root := .root -}}
default_pool_id: "{{ $root.Values.unisearcherPools.defaultPoolId }}"
pools:
{{- range $poolId, $pool := $root.Values.unisearcherPools.pools }}
  - id: "{{ $poolId }}"
{{- $indexes := default (list) $pool.indexes }}
{{- if gt (len $indexes) 0 }}
    indexes:
{{- range $projectKey := $indexes }}
      - project_key: "{{ $projectKey }}"
{{- end }}
{{- else }}
    indexes: []
{{- end }}
{{- end }}
{{- end }}

{{/*
Render head assignment block for search-component
*/}}
{{- define "search-api-v8.unisearcher.headAssignment" -}}
{{- $root := . -}}
default_pool_id: "{{ $root.Values.unisearcherPools.defaultPoolId }}"
pools:
{{- range $poolId, $pool := $root.Values.unisearcherPools.pools }}
  - id: "{{ $poolId }}"
    max_unisearcher_tasks: {{ $pool.maxUniSearcherTasks }}
{{- $indexes := default (list) $pool.indexes }}
{{- if gt (len $indexes) 0 }}
    indexes:
{{- range $projectKey := $indexes }}
      - parent_index_id: "{{ $projectKey }}.idx"
{{- end }}
{{- else }}
    indexes: []
{{- end }}
{{- end }}
{{- end }}

{{/*
Render ConfigMap keys used by one unisearcher instance
*/}}
{{- define "search-api-v8.unisearcher.poolConfigData" -}}
{{- $root := .root -}}
{{- $pool := .pool -}}
{{- $unisearcher := .unisearcher -}}
{{ include "search-api-v8.unisearcher.configKey" (dict "pool" $pool "name" "unisearcher_vars") }}: |
{{ include "search-api-v8.unisearcher.poolUniSearcherVars" (dict "root" $root "unisearcher" $unisearcher) | nindent 2 }}
{{ include "search-api-v8.unisearcher.configKey" (dict "pool" $pool "name" "syncer-unisearcher") }}: |
{{ include "search-api-v8.unisearcher.poolSyncerVars" (dict "root" $root "pool" $pool "unisearcher" $unisearcher) | nindent 2 }}
{{- if $pool.id }}
unisearcher-pool-assignment.yaml: |
{{ include "search-api-v8.unisearcher.poolAssignmentForSyncer" (dict "root" $root) | nindent 2 }}
{{- end }}
{{- end }}

{{/* Merge instance keys */}}
{{- define "search-api-v8.unisearcher.configData" -}}
{{- $root := . -}}
{{- $data := dict -}}
{{- range $poolId, $unisearcher := fromYaml (include "search-api-v8.unisearcher.instances" .) -}}
  {{- $instanceData := include "search-api-v8.unisearcher.poolConfigData" (dict "root" $root "pool" $unisearcher "unisearcher" $unisearcher) | fromYaml -}}
  {{- $data = mergeOverwrite $data $instanceData -}}
{{- end -}}
{{- $data | toYaml -}}
{{- end }}
