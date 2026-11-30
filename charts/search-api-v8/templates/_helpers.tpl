{{/*
Expand the name of the chart.
*/}}
{{- define "search-api-v8.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "search-api-v8.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "search-api-v8.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "search-api-v8.selectorLabels" -}}
app.kubernetes.io/name: {{ include "search-api-v8.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
search/blue-green: {{ .Values.bluegreen | quote }}
app: {{ .Release.Name }}
{{- if .Values.owner  }}
owner: {{ .Values.owner | quote }}
{{- end }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "search-api-v8.labels" -}}
helm.sh/chart: {{ include "search-api-v8.chart" . }}
{{ include "search-api-v8.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "search-api-v8.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "search-api-v8.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}


{{/*
customCAs
*/}}
{{- define "search-api-v8.env.custom.ca.path" -}}
- name: SSL_CERT_FILE
  value: {{ include "search-api-v8.custom.ca.mountPath" . }}/custom-ca.crt
{{- end }}

{{- define "search-api-v8.custom.ca.mountPath" -}}
{{ .Values.customCAs.certsPath | default "/usr/local/share/ca-certificates" }}
{{- end -}}

{{- define "search-api-v8.custom.ca.volumeMounts" -}}
- name: custom-ca
  mountPath: {{ include "search-api-v8.custom.ca.mountPath" . }}/custom-ca.crt
  subPath: custom-ca.crt
  readOnly: true
{{- end -}}

{{- define "search-api-v8.custom.ca.deploys.volumes" -}}
- name: custom-ca
  configMap:
    name: {{ include "search-api-v8.fullname" . }}
{{- end -}}

{{/*
Renders a value that contains template perhaps with scope if the scope is present.
https://github.com/bitnami/charts/blob/main/bitnami/common/templates/_tplvalues.tpl
*/}}
{{- define "common.tplvalues.render" -}}
{{- $value := typeIs "string" .value | ternary .value (.value | toYaml) }}
{{- if contains "{{" (toJson .value) }}
  {{- if .scope }}
      {{- tpl (cat "{{- with $.RelativeScope -}}" $value "{{- end }}") (merge (dict "RelativeScope" .scope) .context) }}
  {{- else }}
    {{- tpl $value .context }}
  {{- end }}
{{- else }}
    {{- $value }}
{{- end -}}
{{- end -}}

{{/*
Manifest name
*/}}
{{- define "search-api-v8.manifestCode" -}}
{{- base .Values.dgctlStorage.manifest | trimSuffix ".json" }}
{{- end }}

{{/*
unisearcher pool fullname
*/}}
{{- define "search-api-v8.unisearcher.poolFullname" -}}
{{- $root := .root -}}
{{- $pool := .pool -}}
{{- if $pool.id -}}
{{- printf "%s-unisearcher-%s" (include "search-api-v8.fullname" $root) $pool.id | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- printf "%s-unisearcher" (include "search-api-v8.fullname" $root) | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end }}

{{/* Exclude unisearcher-only keys from checksums of the other components */}}
{{- define "search-api-v8.commonConfigChecksum" -}}
{{- $data := (include (print .Template.BasePath "/common/configmap.yaml") . | fromYaml).data -}}
{{- range $key, $_ := fromYaml (include "search-api-v8.unisearcher.configData" .) -}}
  {{- $_ := unset $data $key -}}
{{- end -}}
{{- $data | toYaml | sha256sum -}}
{{- end }}

{{/* ConfigMap key for pool-specific settings; preserve legacy keys. */}}
{{- define "search-api-v8.unisearcher.configKey" -}}
{{- if .pool.id -}}
{{- printf "%s-%s.yaml" .name .pool.id -}}
{{- else -}}
{{- printf "%s.yaml" .name -}}
{{- end -}}
{{- end }}

{{/*
unisearcher pool selector labels
*/}}
{{- define "search-api-v8.unisearcher.poolSelectorLabels" -}}
{{- $root := .root -}}
{{- $pool := .pool -}}
{{ include "search-api-v8.selectorLabels" $root }}
search/part: unisearcher
{{- if $pool.id }}
search/unisearcher-pool: {{ $pool.id | quote }}
{{- end }}
{{- end }}

{{/*
unisearcher pool common labels
*/}}
{{- define "search-api-v8.unisearcher.poolLabels" -}}
{{- $root := .root -}}
{{- $pool := .pool -}}
{{ include "search-api-v8.labels" $root }}
search/part: unisearcher
{{- if $pool.id }}
search/unisearcher-pool: {{ $pool.id | quote }}
{{- end }}
{{- end }}

{{/*
Build unisearcher instances
*/}}
{{- define "search-api-v8.unisearcher.instances" -}}
{{- $instances := dict -}}
{{- if .Values.unisearcherPools.enabled -}}
  {{- if eq (.Values.unisearcherPools.defaultPoolId | toString) "" -}}
    {{- fail "unisearcherPools.defaultPoolId must not be empty when unisearcherPools.enabled=true" -}}
  {{- end -}}
  {{- if eq (len .Values.unisearcherPools.pools) 0 -}}
    {{- fail "unisearcherPools.pools must not be empty when unisearcherPools.enabled=true" -}}
  {{- end -}}
  {{- if not (hasKey .Values.unisearcherPools.pools .Values.unisearcherPools.defaultPoolId) -}}
    {{- fail (printf "unisearcherPools.defaultPoolId '%s' must reference an existing pool" .Values.unisearcherPools.defaultPoolId) -}}
  {{- end -}}
  {{- $projectKeys := dict -}}
  {{- range $poolId, $overrides := .Values.unisearcherPools.pools -}}
    {{- if not (regexMatch "^[a-z0-9]([-a-z0-9]*[a-z0-9])?$" $poolId) -}}
      {{- fail (printf "unisearcherPools.pools key '%s' must be dns-safe (lowercase alnum and '-')" $poolId) -}}
    {{- end -}}
    {{- if or (not (hasKey $overrides "maxUniSearcherTasks")) (le (int $overrides.maxUniSearcherTasks) 0) -}}
      {{- fail (printf "unisearcherPools.pools[%s].maxUniSearcherTasks must be > 0" $poolId) -}}
    {{- end -}}
    {{- if and (ne $poolId $.Values.unisearcherPools.defaultPoolId) (or (not (hasKey $overrides "indexes")) (eq (len $overrides.indexes) 0)) -}}
      {{- fail (printf "non-default unisearcherPools.pools[%s].indexes must not be empty" $poolId) -}}
    {{- end -}}
    {{- range $projectKey := (default (list) $overrides.indexes) -}}
      {{- if not (kindIs "string" $projectKey) -}}
        {{- fail (printf "unisearcherPools.pools[%s].indexes[] must be a project key string" $poolId) -}}
      {{- end -}}
      {{- if eq (trim $projectKey) "" -}}
        {{- fail (printf "unisearcherPools.pools[%s].indexes[] must not be empty" $poolId) -}}
      {{- end -}}
      {{- if hasKey $projectKeys $projectKey -}}
        {{- fail (printf "unisearcherPools has duplicate project key '%s'" $projectKey) -}}
      {{- end -}}
      {{- $_ := set $projectKeys $projectKey true -}}
    {{- end -}}
    {{- $instance := mergeOverwrite (deepCopy $.Values.unisearcher) (deepCopy $overrides) -}}
    {{- $_ := set $instance "id" $poolId -}}
    {{- $_ := set $instances $poolId $instance -}}
  {{- end -}}
{{- else if .Values.unisearcher.enabled -}}
  {{- $_ := set $instances "legacy" (deepCopy .Values.unisearcher) -}}
{{- end -}}
{{- $instances | toYaml -}}
{{- end }}
