# Supervision de sécurité d’Apache Superset

Projet individuel de cybersécurité réalisé par [Me-K](https://github.com/Me-K). Ce laboratoire suit une requête HTTP adressée à Apache Superset, du journal Nginx à l’événement indexé dans Elasticsearch. Kibana sert à explorer les signaux et Jaeger à consulter les traces OpenTelemetry.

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

Prérequis de la procédure ci-dessous sous Windows : Docker Compose v2, le moteur Docker en mode conteneurs Linux et PowerShell.

```powershell
git clone https://github.com/Me-K/superset-security-monitoring.git
cd superset-security-monitoring
.\scripts\start-lab.ps1
.\scripts\verify-lab.ps1
```

Le démarrage génère les identifiants dans le fichier local `.env` et initialise le compte de service de Kibana. Les interfaces sont accessibles sur la boucle locale.

| Interface locale | Accès |
|---|---|
| [Superset](http://127.0.0.1:8088) | Compte `admin`, mot de passe `SUPERSET_ADMIN_PASSWORD` |
| [Kibana](http://127.0.0.1:5601) | Compte `elastic`, mot de passe `ELASTIC_PASSWORD` |
| [Jaeger](http://127.0.0.1:16686) | Service de traces `superset` |

Le script de vérification envoie trois requêtes à la route de santé et contrôle leur indexation, les étiquettes de référence et la disponibilité de Kibana. Une fois la vérification terminée, créer la vue de données `superset-mitre-car-*` dans Kibana avec `@timestamp` comme champ temporel, puis rechercher `event.dataset : "superset.nginx_access"` dans Discover.

## Importer les règles et exporter les observations

- [Catalogue KQL et correspondances MITRE](elastic/kql/rules_catalog.json)
- [Description des règles](elastic/kql/detection_rules.md)
- [Schéma Elasticsearch](pipelines/templates/superset_mitre_car_template.json)

Le catalogue importe quatre règles KQL. Le champ `labels.ground_truth` prend les valeurs `normal` ou `attack` selon les annotations du laboratoire et vaut `unknown` pour les événements sans annotation. Le signal heuristique `security.suspicious_query` reste indépendant de cette étiquette.

```powershell
$settings = ConvertFrom-StringData -StringData (Get-Content -Raw .env)
.\scripts\import_kibana_rules.ps1 -KibanaPassword $settings.ELASTIC_PASSWORD
.\scripts\collect_raw_logs.ps1
.\scripts\export_jaeger_traces.ps1
.\scripts\export_dataset.ps1 -ElasticPassword $settings.ELASTIC_PASSWORD
docker compose down
```

Les exports créés dans `dataset/` restent locaux. Les données collectées peuvent contenir des IP et des paramètres d’URL. Les traces Jaeger sont conservées en mémoire pendant la session. Le script interroge l’API v3 et écrit un fichier JSON OTLP sur la dernière heure par défaut. Utiliser `-LookbackMinutes` pour modifier la période.
