# 2GIS MapsAPI 2.0 (Raster Map) service

This Helm chart deploys the **MapsAPI 2.0 (Raster Map) service**, a component of the 2GIS [On-Premise](https://docs.2gis.com/en/on-premise-api-platform/overview/summary#maps).

To learn more about configuration, architecture, and requirements, see the official documentation:
* [On-Premise API Platform Overview](https://docs.2gis.com/en/on-premise-api-platform/overview/summary)
* [Maps API Documentation](https://docs.2gis.com/en/on-premise-api-platform/architecture/maps#rasterjs-api)

## NetworkPolicy

The policy is created only when `networkPolicy.ingress.enabled` or `networkPolicy.egress.enabled` is true. When both `ingress.enabled` and `networkPolicy.ingress.enabled` are true, `ingress.networkPolicyPeer` is appended to the user-provided `additionalRules` without duplicating an identical peer. The default selects ingress-nginx controller Pods in the release namespace, matching the scoped controller in the deployment configuration. Existing values files do not need the new parameter.

For a controller in another namespace, configure both selectors in the same peer so that both must match:

```yaml
ingress:
  networkPolicyPeer:
    namespaceSelector:
      matchLabels:
        kubernetes.io/metadata.name: ingress-nginx
      podSelector:
        matchLabels:
          app.kubernetes.io/name: ingress-nginx
          app.kubernetes.io/component: controller
```

Compatibility: this chart previously did not render a NetworkPolicy. Upgrading a release with either policy direction enabled now activates that restriction; review the configured clients and egress destinations before upgrading. With both flags disabled, manifests are unchanged. The library always includes an authorized-client `from` selector, even when `additionalRules` is absent or empty; adding the controller peer expands access and does not replace an unrestricted rule. Egress settings are preserved. The current library uses `service.port` and ignores `networkPolicy.ingress.ports`; support for explicit ports is handled in a separate PR. Controller access depends on correct labels and CNI support for hostNetwork Pods.

## Values

### Docker Registry settings

| Name                  | Description                                                                             | Value |
| --------------------- | --------------------------------------------------------------------------------------- | ----- |
| `dgctlDockerRegistry` | Docker Registry endpoint where On-Premise services' images reside. Format: `host:port`. | `""`  |

### Common settings

| Name                            | Description                                                                                                                                                               | Value  |
| ------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------ |
| `enableServiceLinks`            | Services injection into containers environment [Accessing the Service](https://kubernetes.io/docs/tutorials/services/connect-applications-service/#accessing-the-service) | `true` |
| `replicaCount`                  | A replica count for the pod.                                                                                                                                              | `1`    |
| `revisionHistoryLimit`          | Revision history limit (used for [rolling back](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#rolling-back-to-a-previous-revision) a deployment). | `3`    |
| `terminationGracePeriodSeconds` | Kubernetes [termination grace period](https://kubernetes.io/docs/concepts/containers/container-lifecycle-hooks/)                                                          | `30`   |
| `imagePullSecrets`              | Kubernetes image pull secrets.                                                                                                                                            | `[]`   |
| `nameOverride`                  | Base name to use in all the Kubernetes entities deployed by this chart.                                                                                                   | `""`   |
| `fullnameOverride`              | Base fullname to use in all the Kubernetes entities deployed by this chart.                                                                                               | `""`   |
| `nodeSelector`                  | Kubernetes [node selectors](https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/#nodeselector).                                                       | `{}`   |
| `affinity`                      | Kubernetes pod [affinity settings](https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/#node-affinity).                                               | `{}`   |
| `tolerations`                   | Kubernetes [tolerations](https://kubernetes.io/docs/concepts/scheduling-eviction/taint-and-toleration/) settings.                                                         | `[]`   |
| `hostAliases`                   | Kubernetes [host aliases](https://kubernetes.io/docs/tasks/network/customize-hosts-file-for-pods/).                                                                       | `[]`   |
| `podAnnotations`                | Kubernetes [pod annotations](https://kubernetes.io/docs/concepts/overview/working-with-objects/annotations/).                                                             | `{}`   |
| `podLabels`                     | Kubernetes [pod labels](https://kubernetes.io/docs/concepts/overview/working-with-objects/labels/).                                                                       | `{}`   |
| `podSecurityContext`            | Kubernetes [pod security context](https://kubernetes.io/docs/tasks/configure-pod-container/security-context/).                                                            | `{}`   |
| `containerSecurityContext`      | Kubernetes [container security context](https://kubernetes.io/docs/tasks/configure-pod-container/security-context/).                                                      | `{}`   |
| `labels`                        | Custom labels to set to Deployment resource.                                                                                                                              | `{}`   |
| `annotations`                   | Custom annotations to set to Deployment resource.                                                                                                                         | `{}`   |
| `priorityClassName`             | Kubernetes [Pod Priority](https://kubernetes.io/docs/concepts/scheduling-eviction/pod-priority-preemption/#priorityclass) class name.                                     | `""`   |
| `initContainers`                | Add additional init containers.                                                                                                                                           | `[]`   |
| `sidecars`                      | Add additional sidecar containers.                                                                                                                                        | `[]`   |

### Probes settings

| Name                                 | Description                               | Value  |
| ------------------------------------ | ----------------------------------------- | ------ |
| `livenessProbe.enabled`              | Enable livenessProbe.                     | `true` |
| `livenessProbe.initialDelaySeconds`  | Initial delay seconds for livenessProbe.  | `5`    |
| `livenessProbe.periodSeconds`        | Period seconds for livenessProbe.         | `15`   |
| `livenessProbe.timeoutSeconds`       | Timeout seconds for livenessProbe.        | `5`    |
| `livenessProbe.failureThreshold`     | Failure threshold for livenessProbe.      | `5`    |
| `livenessProbe.successThreshold`     | Success threshold for livenessProbe.      | `1`    |
| `readinessProbe.enabled`             | Enable readinessProbe.                    | `true` |
| `readinessProbe.initialDelaySeconds` | Initial delay seconds for readinessProbe. | `5`    |
| `readinessProbe.periodSeconds`       | Period seconds for readinessProbe.        | `5`    |
| `readinessProbe.timeoutSeconds`      | Timeout seconds for readinessProbe.       | `5`    |
| `readinessProbe.failureThreshold`    | Failure threshold for readinessProbe.     | `3`    |
| `readinessProbe.successThreshold`    | Success threshold for readinessProbe.     | `1`    |
| `customLivenessProbe`                | Override default liveness probe.          | `{}`   |
| `customReadinessProbe`               | Override default readiness probe.         | `{}`   |

### Deployment settings

| Name               | Description | Value                           |
| ------------------ | ----------- | ------------------------------- |
| `image.repository` | Repository  | `2gis-on-premise/raster-js-api` |
| `image.tag`        | Tag         | `4.2.2`                         |
| `image.pullPolicy` | Pull Policy | `IfNotPresent`                  |

### API settings

| Name                      | Description                                                                                                                               | Value    |
| ------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| `api.publicHost`          | **required** Host on which the service will be available, e.g. 'maps-raster.ingress.host'.                                                | `""`     |
| `api.protocol`            | Protocol to use: `http`, `https`.                                                                                                         | `https`  |
| `api.tileServerUrl`       | URL of the tile server, e.g. 'https://tiles-api.ingress.host'. The tile server must have a tileset with `kind: raster` configured.        | `""`     |
| `api.tileSet`             | Tileset of the Tiles API service to use, e.g. 'raster'.                                                                                   | `raster` |
| `api.catalogApiServerUrl` | URL of the Catalog API service, e.g. 'https://catalog-api.ingress.host'.                                                                  | `""`     |
| `api.catalogApiKey`       | API key for the Catalog API service. Stored in a Kubernetes Secret and mounted into the container via `secretKeyRef`.                     | `""`     |
| `api.key`                 | Optional API key that will be included in tile requests. Stored in a Kubernetes Secret and mounted into the container via `secretKeyRef`. | `""`     |
| `api.keyServerUrl`        | Keys-api service URL, e.g. 'https://keys-api.ingress.host/public/v1/keys/'                                                                | `""`     |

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
| `service.clusterIP`   | Controls Service cluster IP allocation. Cannot be changed after resource creation.                                             | `""`        |

### Kubernetes [Ingress](https://kubernetes.io/docs/concepts/services-networking/ingress/) settings

| Name                                 | Description                                                                                                                                                                                                                                                                                                                                                              | Value                       |
| ------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | --------------------------- |
| `ingress.enabled`                    | If Ingress is enabled for the service.                                                                                                                                                                                                                                                                                                                                   | `false`                     |
| `ingress.className`                  | Name of the Ingress controller class.                                                                                                                                                                                                                                                                                                                                    | `nginx`                     |
| `ingress.networkPolicyPeer`          | Controller peer appended when both Ingress and ingress NetworkPolicy are enabled. Defaults to ingress-nginx controller Pods in the release namespace. For a controller in another namespace, set namespaceSelector and podSelector in this same peer; both must match. Selecting hostNetwork Pods depends on CNI support. Must not be empty when both flags are enabled. | `{}`                        |
| `ingress.hosts[0].host`              | Hostname for the Ingress service.                                                                                                                                                                                                                                                                                                                                        | `raster-js-api.example.com` |
| `ingress.hosts[0].paths[0].path`     | Path of the host for the Ingress service.                                                                                                                                                                                                                                                                                                                                | `/`                         |
| `ingress.hosts[0].paths[0].pathType` | Type of the path for the Ingress service.                                                                                                                                                                                                                                                                                                                                | `Prefix`                    |
| `ingress.tls`                        | TLS configuration                                                                                                                                                                                                                                                                                                                                                        | `[]`                        |

### [HTTPRoute](https://gateway-api.sigs.k8s.io/reference/api-types/httproute/) configuration

| Name                   | Description                                         | Value   |
| ---------------------- | --------------------------------------------------- | ------- |
| `httpRoute.enabled`    | If HTTPRoute is enabled for the service.            | `false` |
| `httpRoute.hostnames`  | List of hostnames served by route.                  | `[]`    |
| `httpRoute.parentRefs` | List of parent references (gateways) for HTTPRoute. |         |

### Limits

| Name                        | Description       | Value   |
| --------------------------- | ----------------- | ------- |
| `resources.requests.cpu`    | A CPU request.    | `50m`   |
| `resources.requests.memory` | A memory request. | `64Mi`  |
| `resources.limits.cpu`      | A CPU limit.      | `200m`  |
| `resources.limits.memory`   | A memory limit.   | `192Mi` |

### Kubernetes [Horizontal Pod Autoscaling](https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale/) settings

| Name                                    | Description                                                                                                                                                          | Value   |
| --------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------- |
| `hpa.enabled`                           | If HPA is enabled for the service.                                                                                                                                   | `false` |
| `hpa.minReplicas`                       | Lower limit for the number of replicas to which the autoscaler can scale down.                                                                                       | `1`     |
| `hpa.maxReplicas`                       | Upper limit for the number of replicas to which the autoscaler can scale up.                                                                                         | `2`     |
| `hpa.scaleDown`                         | Scale-down settings structure.                                                                                                                                       | `{}`    |
| `hpa.scaleUp`                           | Scale-up settings structure.                                                                                                                                         | `{}`    |
| `hpa.targetCPUUtilizationPercentage`    | Target average CPU utilization (represented as a percentage of requested CPU) over all the pods; if not specified the default autoscaling policy will be used.       | `80`    |
| `hpa.targetMemoryUtilizationPercentage` | Target average memory utilization (represented as a percentage of requested memory) over all the pods; if not specified the default autoscaling policy will be used. | `""`    |

### Kubernetes [Vertical Pod Autoscaling](https://github.com/kubernetes/autoscaler/blob/master/vertical-pod-autoscaler/README.md) settings

| Name                    | Description                                                                                                  | Value          |
| ----------------------- | ------------------------------------------------------------------------------------------------------------ | -------------- |
| `vpa.enabled`           | If VPA is enabled for the service.                                                                           | `false`        |
| `vpa.updateMode`        | VPA [update mode](https://github.com/kubernetes/autoscaler/tree/master/vertical-pod-autoscaler#quick-start). | `Auto`         |
| `vpa.controlledValues`  | Controlled values, one of: RequestsOnly or RequestsAndLimits.                                                | `RequestsOnly` |
| `vpa.minAllowed.cpu`    | Lower limit for the number of CPUs to which the autoscaler can scale down.                                   |                |
| `vpa.minAllowed.memory` | Lower limit for the RAM size to which the autoscaler can scale down.                                         |                |
| `vpa.maxAllowed.cpu`    | Upper limit for the number of CPUs to which the autoscaler can scale up.                                     |                |
| `vpa.maxAllowed.memory` | Upper limit for the RAM size to which the autoscaler can scale up.                                           |                |

### Kubernetes [Pod Disruption Budget](https://kubernetes.io/docs/concepts/workloads/pods/disruptions/#pod-disruption-budgets) settings

| Name                 | Description                                          | Value   |
| -------------------- | ---------------------------------------------------- | ------- |
| `pdb.enabled`        | If PDB is enabled for the service.                   | `false` |
| `pdb.minAvailable`   | How many pods must be available after the eviction.  | `""`    |
| `pdb.maxUnavailable` | How many pods can be unavailable after the eviction. | `1`     |

### Kubernetes [NetworkPolicy](https://kubernetes.io/docs/concepts/services-networking/network-policies/) settings

| Name                                               | Description                                                                                                                                                                                                                                                         | Value   |
| -------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------- |
| `networkPolicy.ingress.enabled`                    | Restrict incoming traffic to Service target ports. Allows client Pods labeled `<fullname>-client: "true"` and configured additional peers. No policy is created when both directions are disabled.                                                                  | `false` |
| `networkPolicy.ingress.explicitNamespacesSelector` | Namespace selector combined with the default client Pod selector. If empty, only clients in the release namespace are allowed.                                                                                                                                      | `{}`    |
| `networkPolicy.ingress.additionalRules`            | Additional peers allowed to access the policy ports. These are entries in `from`, not complete ingress rules. User peers are preserved; ingress.networkPolicyPeer is appended only when both Ingress and ingress NetworkPolicy are enabled, unless already present. | `[]`    |
| `networkPolicy.egress.enabled`                     | Restrict outgoing traffic using `networkPolicy.egress.config`. An empty list denies all outgoing traffic, including DNS. With only egress enabled, this policy does not restrict incoming traffic.                                                                  | `false` |
| `networkPolicy.egress.config`                      | Complete NetworkPolicy egress rules. Include DNS and any required destinations when egress restrictions are enabled.                                                                                                                                                | `[]`    |

### customCAs **Custom Certificate Authority**

| Name                  | Description                                                                                                                 | Value |
| --------------------- | --------------------------------------------------------------------------------------------------------------------------- | ----- |
| `customCAs.bundle`    | Custom CA [text representation of the X.509 PEM public-key certificate](https://www.rfc-editor.org/rfc/rfc7468#section-5.1) | `""`  |
| `customCAs.certsPath` | Custom CA bundle mount directory in the container. If empty, the default value: "/usr/local/share/ca-certificates"          | `""`  |


## Maintainers

| Name | Email | Url |
| ---- | ------ | --- |
| 2gis | <on-premise@2gis.com> | <https://github.com/2gis> |
