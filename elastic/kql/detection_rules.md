# Règles de détection Elastic

Les quatre requêtes KQL ciblent les journaux Nginx dans `superset-mitre-car-*`. Le [catalogue](rules_catalog.json) est chargé par le [script d’import Kibana](../../scripts/import_kibana_rules.ps1). Le [README](../../README.md) décrit le lancement du laboratoire et l’import.

## Échecs d’authentification

Cette requête sélectionne les réponses 4xx à la route de connexion. Un échec isolé peut correspondre à une erreur de saisie.

```kql
event.dataset : "superset.nginx_access" and
url.path : "/api/v1/security/login" and
http.request.method : "POST" and
http.response.status_code >= 400 and http.response.status_code < 500
```

Pour étudier la répétition des échecs (ATT&CK `T1110`), il est possible de créer une règle à seuil qui regroupe les événements par `source.ip` et se déclenche à partir de dix échecs en une minute.

## Accès refusé à un tableau de bord

Cette requête isole les réponses 401 et 403 sur la route du tableau de bord utilisée dans le laboratoire.

```kql
event.dataset : "superset.nginx_access" and
url.path : "/api/v1/dashboard/1" and
(http.response.status_code : 401 or http.response.status_code : 403)
```

## Trafic API annoté dans le laboratoire

Cette requête dépend de l’annotation `labels.traffic_type` sur la route de liste des tableaux de bord. Pour mesurer la fréquence d’accès, utiliser une règle à seuil sur le volume de requêtes par source.

```kql
event.dataset : "superset.nginx_access" and
url.path : "/api/v1/dashboard/" and
labels.traffic_type : "malicious"
```

## Indice heuristique dans les paramètres d’URL

Le champ booléen `security.suspicious_query` est renseigné par le pipeline Logstash. Il peut aussi apparaître sur une requête légitime, par exemple si un paramètre contient une apostrophe encodée.

```kql
event.dataset : "superset.nginx_access" and
security.suspicious_query : true
```

## Évaluer les résultats sur des événements annotés

Dans Discover, utiliser cette requête pour retrouver les événements annotés comme des attaques.

```kql
labels.ground_truth : "attack"
```

Filtrer par `mitre_car.test_run_id` pour isoler une session de test. Comparer les événements retenus par la règle aux étiquettes `attack` et `normal` pour compter les vrais et faux positifs, ainsi que les événements `attack` manqués. Les événements `unknown` restent hors de ce calcul.
