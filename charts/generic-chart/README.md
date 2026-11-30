# generic-chart

Library Chart with common templates.

## Getting started

Add dependency to a subject chart:

```yml
dependencies:
  - name: generic-chart
    version: "*"
    repository: file://../generic-chart
```

Include templates as-is, e.g. VPA:

```go
{{- template "generic-chart.vpa.tpl" . }}
```

For other templates re-use named definitions as follows:

* wherever common things expected use named definitions from this library:

     ```go
     {{ include "generic-chart.fullname" . }}
     ```

  * release fullname: `generic-chart.fullname`
  * list of labels: `generic-chart.labels`
  * selectors: `generic-chart.selectorLabels`
  * service account: `generic-chart.serviceAccountName`
* common "functions":
  * pass text through template renderer: `tplvalues.render`

## Configuration

Below are supported parameters.

### Pod metadata and ServiceAccount

Root `podLabels` and `podAnnotations` apply to the base Deployment and StatefulSet
Pod templates, not Job/CronJob Pods. Selector labels always take precedence over custom
Pod labels; selectors and resource names are unchanged.

`serviceAccount.create: false` with `serviceAccount.name` selects an existing
account. Creating an account requires an explicit call to
`generic-chart.serviceaccount.tpl`; importing the library does not create it.

Job helpers accept `(dict "ctx" $ "job" .Values.job)`; CronJob helpers additionally
accept `"cronJob" .Values.cronJob`. The supplied `job` defines independent
`podLabels` and `podAnnotations`: root Pod metadata is never inherited, including
when the local fields are absent or empty. Standard selector labels are still added.
The local `serviceAccount` map is merged with the root ServiceAccount settings,
without mutating the root context. A local ServiceAccount name does not
create an account automatically; use an existing account or render its
ServiceAccount separately with the same effective values.

For component-level settings, pass a context whose `Values` contains that
component's effective configuration. Library defaults are not automatically
imported into the caller's root values.

### Service protocol selection

Existing single-port defaults remain HTTP: `service.port: 80`,
`service.targetPort: http`, `service.name: http`, `service.protocol: TCP` and
`service.appProtocol: http`. To expose gRPC explicitly:

```yaml
service:
  port: 50051
  targetPort: grpc
  name: grpc-api
  appProtocol: grpc
```

Set `service.appProtocol: ""` to omit the field and let Istio use the port name.
Changing `name` alone does not override the default `appProtocol: http`.
For HTTPS/TLS or opaque TCP, explicitly use the matching application protocol.
TLS protocol selection does not terminate TLS.

For multiple ports, supply complete `service.ports` maps:

```yaml
service:
  ports:
    - name: http-api
      port: 80
      targetPort: http
      appProtocol: http
    - name: grpc-api
      port: 50051
      targetPort: grpc
      appProtocol: grpc
```

A non-empty `service.ports` replaces all single-port settings, including
`service.nodePort`. Include `nodePort` in each map when needed. The port name,
number and targetPort are required; omitted `appProtocol` stays omitted.
Transport `protocol` defaults to TCP in Kubernetes.

Existing `generic-chart.merge` overrides retain their precedence. Lists such as
`ports` and `containers` are replaced rather than merged by element name.
Adding the dependency alone does not migrate application templates, names,
selectors, RBAC or Gateway routes.

## Test chart

Test chart based on generic-chart is located in resources.

Chart is tested using [pipeline](https://gitlab.2gis.ru/traffic/cicd-pipelines/-/blob/master/pipelines/single-chart.yml). See `.gitlab-ci.yml`.

## Values

### Common settings

| Name                    | Description                                                                           | Value |
| ----------------------- | ------------------------------------------------------------------------------------- | ----- |
| `nameOverride`          | Base name to use in all the Kubernetes entities deployed by this chart.               | `""`  |
| `fullnameOverride`      | Base fullname to use in all the Kubernetes entities deployed by this chart.           | `""`  |
| `containerNameOverride` | Override the default container name used in pod specifications and VPA configurations | `""`  |

### [Deployment](https://kubernetes.io/docs/tasks/run-application/run-stateless-application-deployment/) settings

| Name                                                | Description                                                                                                                                  | Value            |
| --------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------- | ---------------- |
| `labels`                                            | Custom labels to set to Deployment resource                                                                                                  | `{}`             |
| `annotations`                                       | Custom annotations to set to Deployment resource                                                                                             | `{}`             |
| `replicaCount`                                      | A replica count for the pod                                                                                                                  | `1`              |
| `revisionHistoryLimit`                              | Number of replica sets to keep for deployment rollbacks                                                                                      | `1`              |
| `strategy`                                          | Deployment [strategy](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#strategy). Undergoes template rendering          | `{}`             |
| `podAnnotations`                                    | Kubernetes [pod annotations](https://kubernetes.io/docs/concepts/overview/working-with-objects/annotations/)                                 | `{}`             |
| `podLabels`                                         | Additional Pod labels. Selector labels take precedence and cannot be overridden.                                                             | `{}`             |
| `imagePullSecrets`                                  | Kubernetes image pull secrets                                                                                                                | `[]`             |
| `podSecurityContext.runAsNonRoot`                   | Indicates that the container must run as a non-root user                                                                                     | `true`           |
| `podSecurityContext.runAsUser`                      | The User ID (UID) to run the entrypoint of the container process                                                                             | `10001`          |
| `podSecurityContext.runAsGroup`                     | The primary Group ID (GID) for all processes in the container                                                                                | `10002`          |
| `podSecurityContext.fsGroup`                        | A special supplemental group ID applied to all volumes mounted by the pod                                                                    | `10001`          |
| `containerSecurityContext.privileged`               | Runs the container in privileged mode (processes are essentially equivalent to root on the host)                                             | `false`          |
| `containerSecurityContext.runAsNonRoot`             | Forces the container to run as a non-root user                                                                                               | `true`           |
| `containerSecurityContext.runAsUser`                | The User ID (UID) to run the container process                                                                                               | `10001`          |
| `containerSecurityContext.runAsGroup`               | The primary Group ID (GID) for the container process                                                                                         | `10002`          |
| `containerSecurityContext.allowPrivilegeEscalation` | Controls whether a process can gain more privileges than its parent process                                                                  | `false`          |
| `containerSecurityContext.readOnlyRootFilesystem`   | Whether this container has a read-only root filesystem                                                                                       | `true`           |
| `containerSecurityContext.capabilities.drop`        | The Linux capabilities to drop from the container                                                                                            | `["ALL"]`        |
| `containerSecurityContext.seccompProfile.type`      | The type of seccomp profile to apply (e.g., RuntimeDefault)                                                                                  | `RuntimeDefault` |
| `priorityClassName`                                 | Kubernetes [Pod Priority](https://kubernetes.io/docs/concepts/scheduling-eviction/pod-priority-preemption/#priorityclass) class name         | `""`             |
| `terminationGracePeriodSeconds`                     | Maximum time allowed for graceful shutdown                                                                                                   | `60`             |
| `hostAliases`                                       | Kubernetes [host aliases](https://kubernetes.io/docs/tasks/network/customize-hosts-file-for-pods/)                                           | `[]`             |
| `nodeSelector`                                      | Kubernetes [node selectors](https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/#nodeselector)                           | `{}`             |
| `affinity`                                          | Kubernetes pod [affinity settings](https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/#node-affinity)                   | `{}`             |
| `tolerations`                                       | Kubernetes [tolerations](https://kubernetes.io/docs/concepts/scheduling-eviction/taint-and-toleration/) settings                             | `[]`             |
| `enableServiceLinks`                                | Services injection into containers environment                                                                                               | `false`          |
| `restartPolicy`                                     | Kubernetes pod [restart policy](https://kubernetes.io/docs/concepts/workloads/pods/pod-lifecycle/#restart-policy)                            | `""`             |
| `updateStrategy`                                    | Kubernetes StatefulSet [update strategy](https://kubernetes.io/docs/concepts/workloads/controllers/statefulset/#update-strategies)           | `{}`             |
| `volumeClaimTemplates`                              | Kubernetes StatefulSet [volue claim template](https://kubernetes.io/docs/concepts/workloads/controllers/statefulset/#volume-claim-templates) | `[]`             |
| `progressDeadlineSeconds`                           | dployment [progress deadline seconds](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#progress-deadline-seconds)       | `nil`            |

### Kubernetes [Horizontal Pod Autoscaling](https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale/) settings

| Name                                    | Description                                                                                                                                                         | Value   |
| --------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------- |
| `hpa.enabled`                           | If HPA is enabled for the service                                                                                                                                   | `false` |
| `hpa.minReplicas`                       | Lower limit for the number of replicas to which the autoscaler can scale down                                                                                       | `1`     |
| `hpa.maxReplicas`                       | Upper limit for the number of replicas to which the autoscaler can scale up                                                                                         | `2`     |
| `hpa.scaleDown`                         | Scale-down settings structure                                                                                                                                       | `{}`    |
| `hpa.scaleUp`                           | Scale-up settings structure                                                                                                                                         | `{}`    |
| `hpa.targetCPUUtilizationPercentage`    | Target average CPU utilization (represented as a percentage of requested CPU) over all the pods; if not specified the default autoscaling policy will be used       | `80`    |
| `hpa.targetMemoryUtilizationPercentage` | Target average memory utilization (represented as a percentage of requested memory) over all the pods; if not specified the default autoscaling policy will be used | `""`    |

### Kubernetes [Vertical Pod Autoscaling](https://github.com/kubernetes/autoscaler/blob/master/vertical-pod-autoscaler/README.md) settings

| Name                        | Description                                                                                                 | Value          |
| --------------------------- | ----------------------------------------------------------------------------------------------------------- | -------------- |
| `vpa.enabled`               | If VPA is enabled for the service                                                                           | `false`        |
| `vpa.updateMode`            | VPA [update mode](https://github.com/kubernetes/autoscaler/tree/master/vertical-pod-autoscaler#quick-start) | `Auto`         |
| `vpa.containerName`         | Name of a container to measure utilization for (deprecated, use vpa.containerNameOverride instead)          | `""`           |
| `vpa.containerNameOverride` | Override the container name specifically for VPA configuration (takes precedence over vpa.containerName)    | `""`           |
| `vpa.controlledValues`      | Controlled values, one of: RequestsOnly or RequestsAndLimits                                                | `RequestsOnly` |
| `vpa.minAllowed.cpu`        | Lower limit for the number of CPUs to which the autoscaler can scale down                                   |                |
| `vpa.minAllowed.memory`     | Lower limit for the RAM size to which the autoscaler can scale down                                         |                |
| `vpa.maxAllowed.cpu`        | Upper limit for the number of CPUs to which the autoscaler can scale up                                     |                |
| `vpa.maxAllowed.memory`     | Upper limit for the RAM size to which the autoscaler can scale up                                           |                |

### Kubernetes [Pod Disruption Budget](https://kubernetes.io/docs/concepts/workloads/pods/disruptions/#pod-disruption-budgets) settings

| Name                 | Description                                          | Value   |
| -------------------- | ---------------------------------------------------- | ------- |
| `pdb.enabled`        | If PDB is enabled for the service.                   | `false` |
| `pdb.minAvailable`   | How many pods must be available after the eviction.  | `""`    |
| `pdb.maxUnavailable` | How many pods can be unavailable after the eviction. | `1`     |

### [Service](https://kubernetes.io/docs/concepts/services-networking/service/) settings

| Name                  | Description                                                                                                                                                                                         | Value       |
| --------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------- |
| `service.labels`      | Kubernetes [service labels](https://kubernetes.io/docs/concepts/overview/working-with-objects/labels/). Undergoes template rendering                                                                | `{}`        |
| `service.annotations` | Kubernetes [service annotations](https://kubernetes.io/docs/concepts/overview/working-with-objects/annotations/). Undergoes template rendering                                                      | `{}`        |
| `service.type`        | Kubernetes [service type](https://kubernetes.io/docs/concepts/services-networking/service/#publishing-services-service-types).                                                                      | `ClusterIP` |
| `service.clusterIP`   | Controls Service cluster IP allocation. Cannot be changed after resource creation.                                                                                                                  | `""`        |
| `service.port`        | Service port.                                                                                                                                                                                       | `80`        |
| `service.nodePort`    | Node port if type NodePort.                                                                                                                                                                         | `nil`       |
| `service.name`        | Name of the single Service port, including its protocol prefix.                                                                                                                                     | `http`      |
| `service.targetPort`  | Named or numeric backend port for the single Service port.                                                                                                                                          | `http`      |
| `service.protocol`    | Transport protocol for the single Service port: TCP, UDP, SCTP.                                                                                                                                     | `TCP`       |
| `service.appProtocol` | Application protocol for the single Service port. Set to an empty string to omit it and use the port name for protocol selection.                                                                   | `http`      |
| `service.ports`       | Complete Service port maps (name, port, targetPort, optional protocol, appProtocol, nodePort). A non-empty list replaces the single-port settings. Setting nodePort requires service.type NodePort. | `[]`        |

### Kubernetes [Ingress](https://kubernetes.io/docs/concepts/services-networking/ingress/) settings

| Name                                 | Description                               | Value                       |
| ------------------------------------ | ----------------------------------------- | --------------------------- |
| `ingress.enabled`                    | If Ingress is enabled for the service.    | `false`                     |
| `ingress.className`                  | Name of the Ingress controller class.     | `nginx`                     |
| `ingress.hosts[0].host`              | Hostname for the Ingress service.         | `generic-chart.example.com` |
| `ingress.hosts[0].paths[0].path`     | Path of the host for the Ingress service. | `/`                         |
| `ingress.hosts[0].paths[0].pathType` | Type of the path for the Ingress service. | `Prefix`                    |
| `ingress.tls`                        | TLS configuration                         | `[]`                        |

### [Service account](https://kubernetes.io/docs/concepts/security/service-accounts/) settings

| Name                                          | Description                                                                                                             | Value   |
| --------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------- | ------- |
| `serviceAccount.create`                       | Specifies whether a service account should be created.                                                                  | `true`  |
| `serviceAccount.annotations`                  | Annotations to add to the service account.                                                                              | `{}`    |
| `serviceAccount.name`                         | The name of the service account to use. If not set and create is true, a name is generated using the fullname template. | `""`    |
| `serviceAccount.automountServiceAccountToken` | Automount service account token.                                                                                        | `false` |

### [CronJob](https://kubernetes.io/docs/concepts/workloads/controllers/cron-jobs/) settings

| Name                                 | Description                                                     | Value   |
| ------------------------------------ | --------------------------------------------------------------- | ------- |
| `cronJob.suspend`                    | Suspend execution of Jobs.                                      | `false` |
| `cronJob.schedule`                   | Schedule follows the Cron syntax.                               | `""`    |
| `cronJob.startingDeadlineSeconds`    | Defines a deadline (in whole seconds) for starting the Job.     | `""`    |
| `cronJob.concurrencyPolicy`          | Concurrent executions of a Job that is created by this CronJob. | `""`    |
| `cronJob.successfulJobsHistoryLimit` | How many completed Jobs should be kept.                         | `""`    |
| `cronJob.failedJobsHistoryLimit`     | How many failed Jobs should be kept.                            | `""`    |

### [Job](https://kubernetes.io/docs/concepts/workloads/controllers/job/) settings

| Name                          | Description                                                                                                                                                        | Value |
| ----------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ----- |
| `job.activeDeadlineSeconds`   | Number of seconds active deadline.                                                                                                                                 | `""`  |
| `job.ttlSecondsAfterFinished` | A time-to-live mechanism to clean up old Jobs that have finished execution.                                                                                        | `""`  |
| `job.backoffLimit`            | Number of retries before considering a Job as failed.                                                                                                              | `""`  |
| `job.backoffLimitPerIndex`    | Maximal number of pod failures per index.                                                                                                                          | `""`  |
| `job.podFailurePolicy`        | Pod failure policy.                                                                                                                                                | `""`  |
| `job.completions`             | Number of successful pods for completion Job.                                                                                                                      | `""`  |
| `job.completionMode`          | Completion mode (NonIndexed or Indexed).                                                                                                                           | `""`  |
| `job.parallelism`             | Number of pods running at any instant.                                                                                                                             | `""`  |
| `job.restartPolicy`           | Kubernetes pod [restart policy](https://kubernetes.io/docs/concepts/workloads/pods/pod-lifecycle/#restart-policy)                                                  | `""`  |
| `job.podLabels`               | Labels for this Job's Pod. Falls back to root podLabels when empty. Selector labels take precedence.                                                               | `{}`  |
| `job.podAnnotations`          | Annotations for this Job's Pod. Falls back to root podAnnotations when empty.                                                                                      | `{}`  |
| `job.serviceAccount`          | ServiceAccount settings merged with the root settings for this Job's Pod. Account creation requires a separate serviceaccount template call with the same context. | `{}`  |

### Network Policy configuration

| Name                                               | Description                                                                                                                                                                                           | Value   |
| -------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------- |
| `networkPolicy.ingress.enabled`                    | Add ingress allow rules for authorized clients. When false, the rendered policy has no ingress allow rules.                                                                                           | `false` |
| `networkPolicy.ingress.ports`                      | NetworkPolicy ingress port maps (`port`, optional `protocol` and `endPort`). Use Pod port names or numbers. If absent or empty, falls back to `service.port`.                                         | `[]`    |
| `networkPolicy.ingress.explicitNamespacesSelector` | Namespace selector combined with the default `<fullname>-client` Pod selector. If empty, clients must be in the release namespace.                                                                    | `{}`    |
| `networkPolicy.ingress.additionalRules`            | Additional peers in the ingress `from` list (`podSelector`, `namespaceSelector`, or `ipBlock`). All peers can access the configured ingress ports. Selecting hostNetwork Pods depends on CNI support. | `[]`    |
| `networkPolicy.egress.enabled`                     | Restrict outgoing traffic. An empty config denies all outgoing traffic, including DNS. Ingress isolation also applies because the template omits policyTypes.                                         | `false` |
| `networkPolicy.egress.config`                      | Complete NetworkPolicy egress rules.                                                                                                                                                                  | `[]`    |

### [HTTPRoute](https://gateway-api.sigs.k8s.io/reference/api-types/httproute/) configuration

| Name                                | Description                                                                                                             | Value            |
| ----------------------------------- | ----------------------------------------------------------------------------------------------------------------------- | ---------------- |
| `httpRoute.enabled`                 | If HTTPRoute is enabled for the service                                                                                 | `false`          |
| `httpRoute.annotations`             | Kubernetes [annotations](https://kubernetes.io/docs/concepts/overview/working-with-objects/annotations/) for HTTPRoute. | `{}`             |
| `httpRoute.labels`                  | Kubernetes [labels](https://kubernetes.io/docs/concepts/overview/working-with-objects/labels/) for HTTPRoute.           | `{}`             |
| `httpRoute.hostnames`               | List of hostnames served by route                                                                                       | `[]`             |
| `httpRoute.parentRefs`              | List of parent references (gateways) for HTTPRoute                                                                      |                  |
| `httpRoute.parentRefs[0].name`      | Name for the first parentRef                                                                                            | `canary`         |
| `httpRoute.parentRefs[0].namespace` | Namespace for the first parentRef                                                                                       | `istio-gateways` |
| `httpRoute.parentRefs[1].name`      | Name for the second parentRef                                                                                           | `stable`         |
| `httpRoute.parentRefs[1].namespace` | Namespace for the second parentRef                                                                                      | `istio-gateways` |

### [GRPCRoute](https://gateway-api.sigs.k8s.io/reference/api-types/grpcroute/) configuration

| Name                                | Description                                                                                                             | Value            |
| ----------------------------------- | ----------------------------------------------------------------------------------------------------------------------- | ---------------- |
| `grpcRoute.enabled`                 | If GRPCRoute is enabled for the service.                                                                                | `false`          |
| `grpcRoute.annotations`             | Kubernetes [annotations](https://kubernetes.io/docs/concepts/overview/working-with-objects/annotations/) for GRPCRoute. | `{}`             |
| `grpcRoute.labels`                  | Kubernetes [labels](https://kubernetes.io/docs/concepts/overview/working-with-objects/labels/) for GRPCRoute.           | `{}`             |
| `grpcRoute.hostnames`               | List of hostnames served by route                                                                                       | `[]`             |
| `grpcRoute.port`                    | Destination grpcroute.spec.rules.backendRefs.port number, must be set if grpcRoute.enabled is true                      | `nil`            |
| `grpcRoute.parentRefs`              | List of parent references (gateways) for GRPCRoute.                                                                     |                  |
| `grpcRoute.parentRefs[0].name`      | Name for the first parentRef                                                                                            | `canary`         |
| `grpcRoute.parentRefs[0].namespace` | Namespace for the first parentRef                                                                                       | `istio-gateways` |
| `grpcRoute.parentRefs[1].name`      | Name for the second parentRef                                                                                           | `stable`         |
| `grpcRoute.parentRefs[1].namespace` | Namespace for the second parentRef                                                                                      | `istio-gateways` |

## Maintainers

| Name | Email | Url |
| ---- | ------ | --- |
| 2gis | <on-premise@2gis.com> | <https://github.com/2gis> |
