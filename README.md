# Supervision de sécurité d’Apache Superset

Laboratoire de détection applicative. Nginx journalise les requêtes HTTP, Logstash normalise les événements, Elasticsearch les indexe et Kibana permet d’explorer les signaux. Les traces OpenTelemetry de Superset sont consultables dans Jaeger.

```mermaid
flowchart LR
    Client --> Nginx --> Superset
    Superset --> PostgreSQL
    Superset --> Redis
    Nginx --> Logstash
    Superset --> Logstash
    Superset -->|OTLP| Jaeger
    Logstash --> Elasticsearch --> Kibana
```

## Démarrer le laboratoire

Depuis la racine, avec Docker Compose v2, le moteur Docker en mode conteneurs Linux et PowerShell.

```powershell
.\scripts\start-lab.ps1
docker compose ps
Invoke-WebRequest http://127.0.0.1:8088/health
.\scripts\verify-lab.ps1
```

Le script génère les identifiants dans le fichier local `.env` et initialise le compte de service de Kibana. Ouvrir [Superset](http://127.0.0.1:8088) avec le compte `admin` et la valeur de `SUPERSET_ADMIN_PASSWORD`. Ouvrir [Kibana](http://127.0.0.1:5601) avec le compte `elastic` et la valeur de `ELASTIC_PASSWORD`. [Jaeger](http://127.0.0.1:16686) expose les traces du service `superset`.

Après quelques navigations dans Superset, créer une vue de données `superset-mitre-car-*` dans Kibana, utiliser `@timestamp` comme champ temporel et rechercher `event.dataset : "superset.nginx_access"` dans Discover. L’index apparaît après ingestion des premiers événements.

Le script de vérification envoie trois requêtes à la route de santé. Il contrôle leur indexation, les trois valeurs de référence, l’indépendance du signal heuristique et la disponibilité de Kibana.

## Comprendre les règles et exporter les observations

- [Catalogue KQL et correspondances MITRE](elastic/kql/rules_catalog.json)
- [Description des règles](elastic/kql/detection_rules.md)
- [Schéma Elasticsearch](pipelines/templates/superset_mitre_car_template.json)

Une série de réponses 4xx sur la route d’authentification mérite une corrélation par source et sur une fenêtre de temps. Un échec isolé peut venir d’une erreur de saisie ou d’un client mal configuré. Le champ `labels.ground_truth` prend les valeurs `normal` ou `attack` selon les annotations explicites du laboratoire et vaut `unknown` pour les requêtes ordinaires sans annotation. Le signal heuristique `security.suspicious_query` est enregistré indépendamment de cette étiquette.

```powershell
$settings = ConvertFrom-StringData -StringData (Get-Content -Raw .env)
.\scripts\import_kibana_rules.ps1 -KibanaPassword $settings.ELASTIC_PASSWORD
.\scripts\collect_raw_logs.ps1
.\scripts\export_jaeger_traces.ps1
.\scripts\export_dataset.ps1 -ElasticPassword $settings.ELASTIC_PASSWORD
docker compose down
```

Les exports créés dans `dataset/` restent locaux. Les données collectées peuvent contenir des IP et des paramètres d’URL. Les traces Jaeger sont conservées en mémoire pendant la session. Le script interroge l’API v3 et écrit un fichier JSON OTLP sur la dernière heure par défaut. Utiliser `-LookbackMinutes` pour modifier la période.
