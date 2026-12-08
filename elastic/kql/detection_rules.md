# Regles de detection Elastic (KQL)

Index cible: `superset-mitre-car-*`

## Regle 1 - Brute force login
- Scenario cible: `attack_bruteforce`
- ATT&CK: `T1110`

KQL:
```kql
event.dataset : "superset.nginx_access" and
url.path : "/api/v1/security/login" and
http.request.method : "POST" and
http.response.status_code >= 400 and http.response.status_code < 500
```

Version seuil conseillee (Elastic Security):
- Group by `source.ip`
- Trigger si `count >= 10` sur `1m`

## Regle 2 - Acces API non autorise
- Scenario cible: `attack_unauthorized_access`

KQL:
```kql
event.dataset : "superset.nginx_access" and
url.path : "/api/v1/dashboard/1" and
(http.response.status_code : 401 or http.response.status_code : 403)
```

## Regle 3 - Abus d'API / enumeration
- Scenario cible: `attack_api_abuse`
- ATT&CK: `T1499`

KQL:
```kql
event.dataset : "superset.nginx_access" and
url.path : "/api/v1/dashboard/" and
labels.traffic_type : "malicious"
```

Version seuil conseillee:
- Group by `source.ip`
- Trigger si `count >= 100` sur `2m`

## Regle 4 - Probe injection HTTP
- Scenario cible: `attack_injection_probe`
- ATT&CK: `T1190`

KQL:
```kql
event.dataset : "superset.nginx_access" and
security.suspicious_query : true
```

## Regle 5 - Correlation attack ground truth
Utilisee pour valider la couverture de detection sur dataset annote.

KQL:
```kql
labels.ground_truth : "attack"
```

## Validation recommandee

1. Filtrer par `mitre_car.test_run_id` pour isoler un run.
2. Comparer les detections par `mitre_car.attack_id`.
3. Mesurer:
- TP: detection sur `labels.ground_truth=attack`
- FP: detection sur `labels.ground_truth=normal`
- FN: attaques non detectees
