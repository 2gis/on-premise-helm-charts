# 2GIS Traffic Proxy API service

This Helm chart deploys the **Traffic Proxy API service**, a component of the 2GIS [On-Premise](https://docs.2gis.com/en/on-premise-api-platform/overview/summary#traffic-proxy).

To learn more about configuration, architecture, and requirements, see the official documentation:
* [On-Premise API Platform Overview](https://docs.2gis.com/en/on-premise-api-platform/overview/summary)
* [Traffic API Proxy Documentation](https://docs.2gis.com/en/on-premise-api-platform/architecture/trafficproxy)

## Values

### Docker Registry settings

| Name                  | Description                                                                             | Value |
| --------------------- | --------------------------------------------------------------------------------------- | ----- |
| `dgctlDockerRegistry` | Docker Registry endpoint where On-Premise services' images reside. Format: `host:port`. | `""`  |

### Common settings

| Name                            | Description                                                                                                                                                               | Value   |
| ------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------- |
| `enableServiceLinks`            | Services injection into containers environment [Accessing the Service](https://kubernetes.io/docs/tutorials/services/connect-applications-service/#accessing-the-service) | `false` |
| `replicaCount`                  | A replica count for the pod.                                                                                                                                              | `1`     |
| `revisionHistoryLimit`          | Revision history limit (used for [rolling back](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#rolling-back-to-a-previous-revision) a deployment). | `3`     |
| `terminationGracePeriodSeconds` | Kubernetes [termination grace period](https://kubernetes.io/docs/concepts/containers/container-lifecycle-hooks/)                                                          | `30`    |
| `imagePullSecrets`              | Kubernetes image pull secrets.                                                                                                                                            | `[]`    |
| `nameOverride`                  | Base name to use in all the Kubernetes entities deployed by this chart.                                                                                                   | `""`    |
| `fullnameOverride`              | Base fullname to use in all the Kubernetes entities deployed by this chart.                                                                                               | `""`    |
| `podAnnotations`                | Kubernetes [pod annotations](https://kubernetes.io/docs/concepts/overview/working-with-objects/annotations/).                                                             | `{}`    |
| `podLabels`                     | Kubernetes [pod labels](https://kubernetes.io/docs/concepts/overview/working-with-objects/labels/).                                                                       | `{}`    |
| `hostAliases`                   | Kubernetes [host aliases](https://kubernetes.io/docs/tasks/network/customize-hosts-file-for-pods/).                                                                       | `[]`    |
| `labels`                        | Custom labels to set to the Deployment resource.                                                                                                                          | `{}`    |
| `annotations`                   | Custom annotations to set to the Deployment resource.                                                                                                                     | `{}`    |
| `podSecurityContext`            | Kubernetes [pod security context](https://kubernetes.io/docs/tasks/configure-pod-container/security-context/).                                                            | `{}`    |
| `securityContext`               | Kubernetes [container security context](https://kubernetes.io/docs/tasks/configure-pod-container/security-context/).                                                      | `{}`    |
| `priorityClassName`             | Kubernetes [Pod Priority](https://kubernetes.io/docs/concepts/scheduling-eviction/pod-priority-preemption/#priorityclass) class name.                                     | `""`    |
| `initContainers`                | Additional init containers.                                                                                                                                               | `[]`    |
| `sidecars`                      | Additional sidecar containers.                                                                                                                                            | `[]`    |
| `nodeSelector`                  | Kubernetes [node selectors](https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/#nodeselector).                                                       | `{}`    |
| `affinity`                      | Kubernetes pod [affinity settings](https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/#node-affinity).                                               | `{}`    |
| `tolerations`                   | Kubernetes [tolerations](https://kubernetes.io/docs/concepts/scheduling-eviction/taint-and-toleration/) settings.                                                         | `[]`    |

### Proxy server settings

| Name                       | Description                                                                                                    | Value              |
| -------------------------- | -------------------------------------------------------------------------------------------------------------- | ------------------ |
| `proxy.host`               | URL for the proxy server to serve maps (jam.api.2gis.com), navigation (datagateway.api.2gis.com). **Required** | `jam.api.2gis.com` |
| `proxy.listen`             | Port for the proxy server to listen.                                                                           | `8080`             |
| `proxy.locationDG`         | Enable location for datagateway.api.2gis.com.                                                                  | `false`            |
| `proxy.licenseKey`         | Datagateway access key (DGCTL key)                                                                             | `""`               |
| `proxy.cache.enabled`      | If caching should be enabled for the proxy server.                                                             | `true`             |
| `proxy.cache.age`          | Cache validity period.                                                                                         | `1m`               |
| `proxy.cache.size`         | Maximum cache size.                                                                                            | `32m`              |
| `proxy.worker.processes`   | Number of worker processes.                                                                                    | `2`                |
| `proxy.worker.connections` | Number of worker connections.                                                                                  | `1024`             |
| `proxy.log.errorLog.level` | Error log level. Allowed values: `debug`, `info`, `notice`, `warn`, `error`, `crit`, `alert`, `emerg`.         | `error`            |
| `proxy.log.accessLog`      | Access log definition.                                                                                         | `/dev/null`        |
| `proxy.keepaliveTimeout`   | Keepalive timeout.                                                                                             | `65`               |
| `proxy.log.customFormats`  | List of custom log formats to be used in NGINX configuration                                                   | `[]`               |
| `proxy.locations`          | List of additional location blocks to be included in the NGINX configuration                                   | `[]`               |
| `proxy.httpServers`        | List of additional server blocks to be included in the NGINX configuration                                     | `{}`               |

### Deployment settings

| Name               | Description | Value                        |
| ------------------ | ----------- | ---------------------------- |
| `image.repository` | Repository  | `2gis-on-premise/navi-front` |
| `image.pullPolicy` | Pull Policy | `IfNotPresent`               |
| `image.tag`        | Tag         | `1.31.3`                     |

### Strategy settings

| Name                                    | Description                                                                                                                                                                                              | Value           |
| --------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------- |
| `strategy.type`                         | Type of Kubernetes deployment. Can be `Recreate` or `RollingUpdate`.                                                                                                                                     | `RollingUpdate` |
| `strategy.rollingUpdate.maxUnavailable` | Maximum number of pods that can be created over the desired number of pods when doing [rolling update](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#rolling-update-deployment). | `0`             |
| `strategy.rollingUpdate.maxSurge`       | Maximum number of pods that can be unavailable during the [rolling update](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#rolling-update-deployment) process.                     | `1`             |

### Service account settings

| Name                                          | Description                                                                                                             | Value   |
| --------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------- | ------- |
| `serviceAccount.create`                       | Specifies whether a service account should be created.                                                                  | `false` |
| `serviceAccount.annotations`                  | Annotations to add to the service account.                                                                              | `{}`    |
| `serviceAccount.name`                         | The name of the service account to use. If not set and create is true, a name is generated using the fullname template. | `""`    |
| `serviceAccount.automountServiceAccountToken` | Automount service account token.                                                                                        | `false` |

### Service settings

| Name                  | Description                                                                                                                    | Value       |
| --------------------- | ------------------------------------------------------------------------------------------------------------------------------ | ----------- |
| `service.annotations` | Kubernetes [service annotations](https://kubernetes.io/docs/concepts/overview/working-with-objects/annotations/).              | `{}`        |
| `service.labels`      | Kubernetes [service labels](https://kubernetes.io/docs/concepts/overview/working-with-objects/labels/).                        | `{}`        |
| `service.type`        | Kubernetes [service type](https://kubernetes.io/docs/concepts/services-networking/service/#publishing-services-service-types). | `ClusterIP` |
| `service.port`        | Service port.                                                                                                                  | `80`        |

### Kubernetes [Ingress](https://kubernetes.io/docs/concepts/services-networking/ingress/) settings

| Name                                 | Description                                                                                                                                                                                                                                                                                                          | Value                           |
| ------------------------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------- |
| `ingress.enabled`                    | If Ingress is enabled for the service.                                                                                                                                                                                                                                                                               | `false`                         |
| `ingress.className`                  | Name of the Ingress controller class.                                                                                                                                                                                                                                                                                | `nginx`                         |
| `ingress.networkPolicyPeer`          | Controller peer appended when both Ingress and ingress NetworkPolicy are enabled. Defaults to ingress-nginx controller Pods in the release namespace. For a controller in another namespace, set namespaceSelector and podSelector in this same peer; both must match. Must not be null when both flags are enabled. | `{}`                            |
| `ingress.hosts[0].host`              | Hostname for the Ingress service.                                                                                                                                                                                                                                                                                    | `traffic-proxy-api.example.com` |
| `ingress.hosts[0].paths[0].path`     | Path of the host for the Ingress service.                                                                                                                                                                                                                                                                            | `/`                             |
| `ingress.hosts[0].paths[0].pathType` | Type of the path for the Ingress service.                                                                                                                                                                                                                                                                            | `Prefix`                        |
| `ingress.tls`                        | TLS configuration                                                                                                                                                                                                                                                                                                    | `[]`                            |

### Limits

| Name                        | Description       | Value   |
| --------------------------- | ----------------- | ------- |
| `resources.requests.cpu`    | A CPU request.    | `10m`   |
| `resources.requests.memory` | A memory request. | `32Mi`  |
| `resources.limits.cpu`      | A CPU limit.      | `500m`  |
| `resources.limits.memory`   | A memory limit.   | `256Mi` |

### Kubernetes [Pod Disruption Budget](https://kubernetes.io/docs/concepts/workloads/pods/disruptions/#pod-disruption-budgets) settings

| Name                 | Description                                          | Value  |
| -------------------- | ---------------------------------------------------- | ------ |
| `pdb.enabled`        | If PDB is enabled for the service.                   | `true` |
| `pdb.minAvailable`   | How many pods must be available after the eviction.  | `""`   |
| `pdb.maxUnavailable` | How many pods can be unavailable after the eviction. | `1`    |

### Kubernetes [NetworkPolicy](https://kubernetes.io/docs/concepts/services-networking/network-policies/) settings

| Name                                               | Description                                                                                                                                                                                                                                                                          | Value   |
| -------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ------- |
| `networkPolicy.ingress.enabled`                    | Restrict incoming traffic to the configured Pod ports from authorized clients. Allows client Pods labeled `<fullname>-client: "true"` and configured additional peers. No policy is created when both directions are disabled.                                                       | `false` |
| `networkPolicy.ingress.ports`                      | NetworkPolicy ingress port maps (`port`, optional `protocol` and `endPort`). The default named `http` port matches the container port. If the list is empty, the library falls back to `service.port`, which does not match the traffic-proxy container port and should not be used. |         |
| `networkPolicy.ingress.ports[0].port`              | Pod port name or number used by the first ingress rule. The default `http` port matches the container port.                                                                                                                                                                          | `http`  |
| `networkPolicy.ingress.explicitNamespacesSelector` | Namespace selector combined with the default client Pod selector. If empty, only clients in the release namespace are allowed.                                                                                                                                                       | `{}`    |
| `networkPolicy.ingress.additionalRules`            | Additional peers allowed to access the policy ports. These are entries in `from`, not complete ingress rules. User peers are preserved; `ingress.networkPolicyPeer` is appended only when both Ingress and ingress NetworkPolicy are enabled, unless already present.                | `[]`    |
| `networkPolicy.egress.enabled`                     | Restrict outgoing traffic using `networkPolicy.egress.config`. An empty list denies all outgoing traffic, including DNS. With only egress enabled, this policy does not restrict incoming traffic.                                                                                   | `false` |
| `networkPolicy.egress.config`                      | Complete NetworkPolicy egress rules. Include DNS and any required destinations when egress restrictions are enabled.                                                                                                                                                                 | `[]`    |


## Maintainers

| Name | Email | Url |
| ---- | ------ | --- |
| 2gis | <on-premise@2gis.com> | <https://github.com/2gis> |
