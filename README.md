# CrediYa 💳

Plataforma para digitalizar las solicitudes de préstamos personales. Está hecha con **microservicios reactivos** (Spring WebFlux) y **arquitectura hexagonal**.

| Carpeta | Qué es | Puerto local |
|---------|--------|--------------|
| `crediya-autenticacion/` | Microservicio AUTENTICACION: HU-1 registro de usuarios y HU-3 login con JWT | 8090 |
| `crediya-solicitudes/` | Microservicio SOLICITUDES: HU-2 registrar solicitud y HU-4 listado para revisión | 8091 |
| `docker-compose.yml` | HU-5: levanta todo (2 microservicios + 2 PostgreSQL) con **un solo comando** | — |
| `scripts/probar-todo.sh` | Prueba automática de punta a punta (27 casos) | — |

Cada microservicio es un **repositorio aparte**, como pide el reto.

## Diagrama
```
                 ┌──────────────────────── red Docker: crediya-red ────────────────────────┐
  Cliente /      │                                                                          │
  Asesor /  ───► │  autenticacion:8080 ──► db-autenticacion (PostgreSQL: roles, usuarios)  │
  Admin          │        ▲                                                                 │
  (JWT)     ───► │  solicitudes:8080 ──► db-solicitudes (PostgreSQL: estados, tipo_prestamo,│
                 │        │ WebClient http://autenticacion:8080 (nombre + salario)         │
                 └──────────────────────────────────────────────────────────────────────────┘
```

## Levantar todo (HU-5)
```bash
docker compose up -d --build     # un solo comando
./scripts/probar-todo.sh         # 27 pruebas de punta a punta
docker compose down              # apagar (los datos se conservan en volúmenes)
```
- Swagger AUTENTICACION: http://localhost:8090/swagger-ui.html
- Swagger SOLICITUDES:   http://localhost:8091/swagger-ui.html
- Usuario inicial: `admin@crediya.com` / `Admin123*`

## Roles y permisos
| Acción | ADMIN | ASESOR | CLIENTE |
|--------|:-----:|:------:|:-------:|
| Registrar usuarios | ✅ (cualquier rol) | ✅ (solo clientes) | ❌ |
| Crear solicitud | ❌ | ❌ | ✅ (solo para sí mismo) |
| Ver listado de revisión | ❌ | ✅ | ❌ |

## Códigos HTTP usados
`200 OK` consulta · `201 Created` creación · `400 Bad Request` datos inválidos · `401 Unauthorized` sin token o credenciales malas · `403 Forbidden` rol sin permiso · `409 Conflict` correo o documento repetido · `500` error interno (sin detalles técnicos) · `502 Bad Gateway` el otro microservicio no respondió.

## GitFlow
`main` (producción) ← `release/x.y.z` ← `develop` (integración) ← `feature/HU-n-...` (una rama por HU) · `hotfix/...` sale de `main`.
El script `CREAR-REPOS-GITFLOW.command` arma los repositorios con esta estructura.

## Scrum: Definition of Ready (DoR) y Definition of Done (DoD)
**Una HU está LISTA (DoR) cuando** tiene descripción de negocio y técnica, criterios de aceptación claros y medibles, endpoint y roles definidos, está estimada y no tiene bloqueos.

**Una HU está TERMINADA (DoD) cuando**:
1. El código está en su rama `feature/HU-n` y se hizo merge a `develop` mediante PR.
2. Tiene pruebas unitarias en verde y la cobertura es ≥ 80 % (hoy ≈ 99 %).
3. No hay alertas de SonarLint.
4. Swagger está actualizado.
5. Tiene logs de traza y manejo de excepciones.
6. La CI pasa.
7. Funciona dentro de Docker.
