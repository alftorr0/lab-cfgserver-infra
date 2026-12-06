# 04-services

Los cuatro microservicios del escenario `pub`, con el módulo `ecs-service`. Cada uno tiene su task role de mínimo privilegio, con el boundary obligatorio.

**Depende de:** 02-config-server y 03-data del mismo escenario. **Se aplica:** por escenario. Versión nueva de un servicio: cambiar su `image_tag` en el `.tfvars` (D6).
