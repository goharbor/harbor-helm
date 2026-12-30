{{/* Kubelet imports envFrom before processing env. An absent optional key
leaves this empty username in place, so $(REDIS_USERNAME) always expands.
A pre-upgrade Job cannot depend on the new release's regular ConfigMap. */}}
{{- define "harbor.redis.needsUsernameDefault" -}}
  {{- $redis := .Values.redis.external -}}
  {{- if and (eq .Values.redis.type "external") $redis.existingSecret (eq (include "harbor.redis.usernameKey" .) "REDIS_USERNAME") (not $redis.existingSecretEncodedUsernameKey) -}}
    true
  {{- end -}}
{{- end -}}

{{- define "harbor.redis.usernameDefaults" -}}
- configMapRef:
    name: {{ include "harbor.redis" . }}-defaults
{{- end -}}

{{/* URL consumers can use percent-encoded credentials. Registry reads
the raw keys directly. Only the legacy username key is optional. */}}
{{- define "harbor.redis.credentials" -}}
{{- $redis := .root.Values.redis.external -}}
{{- $usernameKey := include "harbor.redis.usernameKey" .root -}}
{{- $passwordKey := $redis.existingSecretPasswordKey | default "REDIS_PASSWORD" -}}
{{- $prefix := "" -}}
{{- if .registry -}}
  {{- $prefix = "REGISTRY_" -}}
{{- else -}}
  {{- if and $redis.existingSecretEncodedUsernameKey (not $usernameKey) -}}
    {{- fail "redis.external.existingSecretEncodedUsernameKey requires existingSecretUsernameKey" -}}
  {{- end -}}
  {{- $usernameKey = $redis.existingSecretEncodedUsernameKey | default $usernameKey -}}
  {{- $passwordKey = $redis.existingSecretEncodedPasswordKey | default $passwordKey -}}
{{- end -}}
{{- if $usernameKey }}
- name: {{ $prefix }}REDIS_USERNAME
  valueFrom:
    secretKeyRef:
      name: {{ $redis.existingSecret | quote }}
      key: {{ $usernameKey | quote }}
      {{- if include "harbor.redis.needsUsernameDefault" .root }}
      optional: true
      {{- end }}
{{- else if and .registry $redis.username }}
- name: REGISTRY_REDIS_USERNAME
  value: {{ $redis.username | quote }}
{{- end }}
- name: {{ $prefix }}REDIS_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ $redis.existingSecret | quote }}
      key: {{ $passwordKey | quote }}
{{- end -}}

{{/* Keep the migration Job and Core Deployment in sync. */}}
{{- define "harbor.redis.coreEnv" -}}
{{- include "harbor.redis.credentials" (dict "root" .) }}
- name: _REDIS_URL_CORE
  value: {{ include "harbor.redis.runtimeURLForCore" . | quote }}
- name: _REDIS_URL_REG
  value: {{ include "harbor.redis.runtimeURLForRegistry" . | quote }}
{{- if .Values.redis.external.harborDatabaseIndex }}
- name: _REDIS_URL_HARBOR
  value: {{ include "harbor.redis.runtimeURLForHarbor" . | quote }}
{{- end }}
{{- if .Values.redis.external.cacheLayerDatabaseIndex }}
- name: _REDIS_URL_CACHE_LAYER
  value: {{ include "harbor.redis.runtimeURLForCache" . | quote }}
{{- end }}
{{- end -}}
