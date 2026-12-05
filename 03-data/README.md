# 03-data

Tabla de productos (los dos escenarios); en `pub`, además, tabla de cotizaciones con TTL, bucket de datos de referencia, cola `quotation-issued` y PS-05.

**Depende de:** 01-platform. **Se aplica:** por escenario. Después del `apply`, el job `seed` de `terraform-deploy` carga los datos con `scripts/sembrar-datos.ps1` y el rol `ghseed`.
