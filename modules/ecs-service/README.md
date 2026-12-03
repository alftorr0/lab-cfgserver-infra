# modules/ecs-service

Un servicio de ECS Fargate: task role (bajo `/cfgserver/`, con permissions boundary), task definition (raíz de solo lectura con `/tmp` efímero, health check, `stopTimeout` 35 s, logs `awslogs`) y service (circuit breaker con rollback, Service Connect como cliente y servidor, `propagate_tags`).

No configura providers ni busca recursos de otras capas: todo llega por variables (std-terraform-structure R14).
