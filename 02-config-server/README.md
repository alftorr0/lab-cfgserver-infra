# 02-config-server

El Config Server de un escenario (módulo `ecs-service`, puerto 8888) y los parámetros PS-01 a PS-04. En `priv`, el secreto `cfgserver/priv/git-token` sin valor.

**Depende de:** 01-platform y de la imagen `cfgserver/config-server` en ECR. **Se aplica:** por escenario, con `pub.tfvars` o `priv.tfvars`. Versión nueva: cambiar `config_server_image_tag`.
